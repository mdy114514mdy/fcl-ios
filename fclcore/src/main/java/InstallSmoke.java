import com.tungsten.fclcore.download.DefaultCacheRepository;
import com.tungsten.fclcore.download.DefaultDependencyManager;
import com.tungsten.fclcore.download.DownloadProvider;
import com.tungsten.fclcore.download.MojangDownloadProvider;
import com.tungsten.fclcore.download.game.GameVersionList;
import com.tungsten.fclcore.download.game.GameRemoteVersion;
import com.tungsten.fclcore.download.game.VersionJsonDownloadTask;
import com.tungsten.fclcore.game.DefaultGameRepository;
import com.tungsten.fclcore.game.Library;
import com.tungsten.fclcore.game.Version;
import com.tungsten.fclcore.task.FileDownloadTask;
import com.tungsten.fclcore.task.Task;
import com.tungsten.fclcore.util.CacheRepository;
import com.tungsten.fclcore.util.gson.JsonUtils;

import java.io.File;
import java.nio.file.Files;
import java.nio.file.Path;
import java.util.ArrayList;
import java.util.List;

/**
 * M1.5 桌面安装链路验证：
 * 拉清单 → 下载 version json → 解析成 Version 模型 → 真实下载若干个 library 并校验 SHA-1。
 * 全程纯 JVM，不碰 Android。
 */
public final class InstallSmoke {

    static final String GAME_VERSION = "1.20.1";

    private static long dirBytes(File dir) {
        if (!dir.isDirectory()) return 0;
        long n = 0;
        java.util.ArrayDeque<File> q = new java.util.ArrayDeque<>();
        File[] fs = dir.listFiles();
        if (fs != null) for (File f : fs) q.add(f);
        while (!q.isEmpty()) {
            File f = q.poll();
            if (f.isDirectory()) {
                File[] sub = f.listFiles();
                if (sub != null) for (File s : sub) q.add(s);
            } else n += f.length();
        }
        return n;
    }

    private static int countFiles(File dir) {
        if (!dir.isDirectory()) return 0;
        int n = 0;
        File[] fs = dir.listFiles();
        if (fs == null) return 0;
        java.util.ArrayDeque<File> q = new java.util.ArrayDeque<>();
        for (File f : fs) q.add(f);
        while (!q.isEmpty()) {
            File f = q.poll();
            if (f.isDirectory()) {
                File[] sub = f.listFiles();
                if (sub != null) for (File s : sub) q.add(s);
            } else n++;
        }
        return n;
    }

    public static void main(String[] args) throws Exception {
        Path root = Path.of("E:/deepseek/_smoke/install");
        Path repoDir = root.resolve("game");
        Path cacheDir = root.resolve("cache");
        Files.createDirectories(repoDir);
        Files.createDirectories(cacheDir);

        System.out.println("[1] 仓储与依赖管理器");
        DefaultGameRepository repo = new DefaultGameRepository(repoDir.toFile());
        DownloadProvider provider = new MojangDownloadProvider();
        DefaultCacheRepository cache = new DefaultCacheRepository(cacheDir);
        CacheRepository.setInstance(cache);
        DefaultDependencyManager dm = new DefaultDependencyManager(repo, provider, cache);
        System.out.println("    repo = " + repoDir);

        System.out.println("[2] 拉清单并定位 " + GAME_VERSION);
        GameVersionList list = new GameVersionList(provider);
        list.refreshAsync().run();
        GameRemoteVersion remote = null;
        for (GameRemoteVersion v : list.getVersions(GAME_VERSION)) {
            if (GAME_VERSION.equals(v.getGameVersion())) { remote = v; break; }
        }
        if (remote == null) {
            System.out.println("    !! 清单里没有 " + GAME_VERSION);
            System.exit(2);
        }
        System.out.println("    self = " + remote.getSelfVersion() + "  type = " + remote.getVersionType());

        System.out.println("[3] 取 version json（VersionJsonDownloadTask 只返回文本，不落盘）");
        long t0 = System.currentTimeMillis();
        VersionJsonDownloadTask dl = new VersionJsonDownloadTask(GAME_VERSION, dm);
        String json = dl.run();
        System.out.println("    文本长度 " + json.length() + " 字符  ("
                + (System.currentTimeMillis() - t0) + " ms)");

        System.out.println("[4] 解析成 Version 模型");
        // 注意：addPatch() 只把 patch 存进 patches 列表，不会合并字段
        // （getMainClass/getLibraries 读的是自身字段）。全新安装直接用解析结果即可。
        Version version = JsonUtils.fromNonNullJson(json, Version.class);
        System.out.println("    id          = " + version.getId());
        System.out.println("    mainClass   = " + version.getMainClass());
        System.out.println("    libraries   = " + version.getLibraries().size());
        System.out.println("    assetIndex  = "
                + (version.getAssetIndex() == null ? "(无)" : version.getAssetIndex().getId()));
        System.out.println("    javaVersion = "
                + (version.getJavaVersion() == null ? "(无)" : version.getJavaVersion().getMajorVersion()));

        System.out.println("[5] 挑 3 个较小的 library 真下载 + SHA-1 校验");
        List<Library> picked = new ArrayList<>();
        for (Library lib : version.getLibraries()) {
            if (picked.size() >= 3) break;
            if (lib.getDownload() == null || lib.getDownload().getUrl() == null) continue;
            long size = lib.getDownload().getSize();
            if (size > 0 && size < 800_000) picked.add(lib);
        }
        if (picked.isEmpty()) {
            System.out.println("    !! 没挑到合适的 library");
            System.exit(3);
        }

        int ok = 0, fail = 0;
        for (Library lib : picked) {
            String name = lib.getName();
            String url = lib.getDownload().getUrl();
            String sha1 = lib.getDownload().getSha1();
            File dest = new File(root.toFile(), "libs/" + name.replace(':', '/') + ".jar");
            dest.getParentFile().mkdirs();

            long st = System.currentTimeMillis();
            try {
                Task<?> t = new FileDownloadTask(new java.net.URL(url), dest,
                        new FileDownloadTask.IntegrityCheck("SHA-1", sha1));
                t.run();
                long cost = System.currentTimeMillis() - st;
                System.out.printf("    OK   %-52s %,8d B  %5d ms  sha1=%s%n",
                        name, dest.length(), cost, sha1.substring(0, 8));
                ok++;
            } catch (Exception e) {
                System.out.printf("    FAIL %-52s %s%n", name, e);
                fail++;
            }
        }

        System.out.println("[6] 全量下载全部 library（并发 + SHA-1 校验）");
        long st2 = System.currentTimeMillis();
        java.util.List<com.tungsten.fclcore.task.Task<?>> all = new java.util.ArrayList<>();
        int skipped = 0;
        for (Library lib : version.getLibraries()) {
            if (lib.getDownload() == null || lib.getDownload().getUrl() == null) { skipped++; continue; }
            String url = lib.getDownload().getUrl();
            String sha1 = lib.getDownload().getSha1();
            // 必须用 repo.getLibraryFile —— classpath 构造依赖这个布局（否则 getClasspath 会漏掉全部库）
            File dest = repo.getLibraryFile(version, lib);
            dest.getParentFile().mkdirs();
            com.tungsten.fclcore.task.FileDownloadTask.IntegrityCheck ic =
                    sha1 == null ? null
                            : new com.tungsten.fclcore.task.FileDownloadTask.IntegrityCheck("SHA-1", sha1);
            all.add(new com.tungsten.fclcore.task.FileDownloadTask(new java.net.URL(url), dest, ic));
        }
        System.out.println("    任务数 " + all.size() + "（跳过 " + skipped + " 个无 URL 的）");
        int failCount = 0;
        try {
            com.tungsten.fclcore.task.Task.allOf(all).run();
        } catch (Exception e) {
            System.out.println("    !! 部分失败: " + e);
            failCount = 1;
        }
        long cost2 = System.currentTimeMillis() - st2;
        int after = countFiles(new File(root.toFile(), "libs"));
        long bytes = dirBytes(new File(root.toFile(), "libs"));
        System.out.printf("    耗时 %,d ms   文件 %d 个   合计 %,d 字节 (%.1f MB)%n",
                cost2, after, bytes, bytes / 1048576.0);

        System.out.println("[7] 下载 client.jar");
        long st3 = System.currentTimeMillis();
        try {
            new com.tungsten.fclcore.download.game.GameDownloadTask(dm, GAME_VERSION, version).run();
            File jar = repo.getVersionJar(version);
            System.out.printf("    %s  %,d 字节  (%,d ms)%n",
                    jar.getName(), jar.length(), System.currentTimeMillis() - st3);
        } catch (Exception e) {
            System.out.println("    !! 失败: " + e);
        }

        System.out.println("[8] 下载 assets 索引");
        long st4 = System.currentTimeMillis();
        try {
            new com.tungsten.fclcore.download.game.GameAssetIndexDownloadTask(dm, version, true).run();
            System.out.printf("    完成 (%,d ms)%n", System.currentTimeMillis() - st4);
        } catch (Exception e) {
            System.out.println("    !! 失败: " + e);
        }

        System.out.println("[9] 结论");
        System.out.println("    解析成功 / 下载 " + ok + " 成功 " + fail + " 失败");
        System.exit(fail == 0 ? 0 : 4);
    }
}
