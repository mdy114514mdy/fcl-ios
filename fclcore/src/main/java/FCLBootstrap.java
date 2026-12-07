import com.tungsten.fclcore.download.DefaultCacheRepository;
import com.tungsten.fclcore.download.DefaultDependencyManager;
import com.tungsten.fclcore.download.MojangDownloadProvider;
import com.tungsten.fclcore.download.game.GameAssetIndexDownloadTask;
import com.tungsten.fclcore.download.game.GameDownloadTask;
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
import java.io.IOException;
import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.nio.file.Path;
import java.util.ArrayList;
import java.util.List;

/**
 * iOS 侧的 Java 引导入口。
 *
 * iOS 只能用 JLI_Launch 起一个 main 类，不能调 JNI 方法，
 * 所以这里把「安装 / 生成启动命令 / 自检」都做成命令行子命令，
 * 结果统一写成 JSON 文件，Swift 侧只读 JSON。
 *
 * 用法：
 *   FCLBootstrap install  <root> <versionId> <out.json>
 *   FCLBootstrap command  <root> <versionId> <out.json> <javaExe> <username> <uuid>
 *   FCLBootstrap selfcheck <root> <out.json>
 */
public final class FCLBootstrap {

    public static void main(String[] args) {
        String cmd = args.length > 0 ? args[0] : "selfcheck";
        try {
            switch (cmd) {
                case "install" -> install(args);
                case "command" -> command(args);
                default -> selfcheck(args);
            }
        } catch (Throwable t) {
            StringBuilder sb = new StringBuilder();
            sb.append("{\"ok\":false,\"error\":\"").append(esc(String.valueOf(t))).append("\"");
            StackTraceElement[] st = t.getStackTrace();
            sb.append(",\"trace\":[");
            for (int i = 0; i < Math.min(8, st.length); i++) {
                if (i > 0) sb.append(',');
                sb.append('"').append(esc(st[i].toString())).append('"');
            }
            sb.append("]}");
            writeOut(args.length > 0 ? outPath(args) : "fcl-error.json", sb.toString());
            System.exit(1);
        }
    }

    // ---- install ----------------------------------------------------------

    private static void install(String[] a) throws Exception {
        Path root = Path.of(a[1]);
        String versionId = a[2];
        Path out = Path.of(a[3]);

        DefaultGameRepository repo = new DefaultGameRepository(root.resolve("game").toFile());
        var provider = new MojangDownloadProvider();
        var cache = new DefaultCacheRepository(root.resolve("cache"));
        CacheRepository.setInstance(cache);
        DefaultDependencyManager dm = new DefaultDependencyManager(repo, provider, cache);

        List<String> steps = new ArrayList<>();

        GameVersionList list = new GameVersionList(provider);
        list.refreshAsync().run();
        GameRemoteVersion remote = null;
        for (GameRemoteVersion v : list.getVersions(versionId))
            if (versionId.equals(v.getGameVersion())) { remote = v; break; }
        if (remote == null) throw new IOException("清单里没有 " + versionId);
        steps.add("清单已加载");

        String json = new VersionJsonDownloadTask(versionId, dm).run();
        Version version = JsonUtils.fromNonNullJson(json, Version.class);
        steps.add("version json " + json.length() + " 字符");

        int libTotal = 0, libOk = 0;
        List<Task<?>> tasks = new ArrayList<>();
        List<File> targets = new ArrayList<>();
        for (Library lib : version.getLibraries()) {
            if (lib.getDownload() == null || lib.getDownload().getUrl() == null) continue;
            File dest = repo.getLibraryFile(version, lib);
            dest.getParentFile().mkdirs();
            String sha1 = lib.getDownload().getSha1();
            var ic = sha1 == null ? null
                    : new FileDownloadTask.IntegrityCheck("SHA-1", sha1);
            tasks.add(new FileDownloadTask(new java.net.URL(lib.getDownload().getUrl()), dest, ic));
            targets.add(dest);
            libTotal++;
        }
        Task.allOf(tasks).run();
        for (File f : targets) if (f.isFile() && f.length() > 0) libOk++;
        steps.add("library " + libOk + "/" + libTotal);

        new GameDownloadTask(dm, versionId, version).run();
        File jar = repo.getVersionJar(version);
        steps.add("client.jar " + jar.length() + " 字节");

        new GameAssetIndexDownloadTask(dm, version, true).run();
        steps.add("assets 索引完成");

        writeOut(out.toString(), "{\"ok\":true,\"steps\":[" + quoteList(steps)
                + "],\"mainClass\":\"" + esc(version.getMainClass())
                + "\",\"libraries\":" + version.getLibraries().size() + "}");
    }

    // ---- command ----------------------------------------------------------

    private static void command(String[] a) throws Exception {
        Path root = Path.of(a[1]);
        String versionId = a[2];
        Path out = Path.of(a[3]);
        String javaExe = a.length > 4 ? a[4] : "java";
        String username = a.length > 5 ? a[5] : "Player";
        String uuid = a.length > 6 ? a[6] : "00000000-0000-0000-0000-000000000000";

        DefaultGameRepository repo = new DefaultGameRepository(root.resolve("game").toFile());
        var provider = new MojangDownloadProvider();
        var cache = new DefaultCacheRepository(root.resolve("cache"));
        CacheRepository.setInstance(cache);
        DefaultDependencyManager dm = new DefaultDependencyManager(repo, provider, cache);

        String json = new VersionJsonDownloadTask(versionId, dm).run();
        Version version = JsonUtils.fromNonNullJson(json, Version.class);

        var auth = new LaunchCommandBuilder.OfflineAuth(username, uuid);
        var opts = new LaunchCommandBuilder.Options();
        File assetsRoot = root.resolve("game/assets").toFile();
        List<String> cmd = LaunchCommandBuilder.build(javaExe, version, repo, auth, opts, assetsRoot);

        StringBuilder sb = new StringBuilder();
        sb.append("{\"ok\":true,\"java\":\"").append(esc(cmd.get(0))).append("\",\"args\":[");
        for (int i = 1; i < cmd.size(); i++) {
            if (i > 1) sb.append(',');
            sb.append('"').append(esc(cmd.get(i))).append('"');
        }
        sb.append("],\"mainClass\":\"").append(esc(version.getMainClass())).append("\"}");
        writeOut(out.toString(), sb.toString());
    }

    // ---- selfcheck --------------------------------------------------------

    private static void selfcheck(String[] a) throws Exception {
        Path out = a.length > 1 ? Path.of(a[1]) : Path.of("fcl-selfcheck.json");
        writeOut(out.toString(), "{\"ok\":true,\"javaVersion\":\"" + esc(System.getProperty("java.version"))
                + "\",\"os\":\"" + esc(System.getProperty("os.name"))
                + "\",\"arch\":\"" + esc(System.getProperty("os.arch")) + "\"}");
    }

    // ---- utils ------------------------------------------------------------

    private static String outPath(String[] a) {
        return a.length > 3 ? a[3] : "fcl-result.json";
    }

    private static String quoteList(List<String> xs) {
        StringBuilder sb = new StringBuilder();
        for (int i = 0; i < xs.size(); i++) {
            if (i > 0) sb.append(',');
            sb.append('"').append(esc(xs.get(i))).append('"');
        }
        return sb.toString();
    }

    private static String esc(String s) {
        StringBuilder sb = new StringBuilder(s.length() + 16);
        for (char c : s.toCharArray()) {
            switch (c) {
                case '"' -> sb.append("\\\"");
                case '\\' -> sb.append("\\\\");
                case '\n' -> sb.append("\\n");
                case '\r' -> sb.append("\\r");
                case '\t' -> sb.append("\\t");
                default -> {
                    if (c < 0x20) sb.append(String.format("\\u%04x", (int) c));
                    else sb.append(c);
                }
            }
        }
        return sb.toString();
    }

    private static void writeOut(String path, String content) {
        try {
            File f = new File(path);
            f.getParentFile().mkdirs();
            Files.writeString(f.toPath(), content, StandardCharsets.UTF_8);
            System.out.println("[FCLBootstrap] -> " + path);
            System.out.println("[FCLBootstrap] " + content.substring(0, Math.min(400, content.length())));
        } catch (IOException e) {
            System.out.println("[FCLBootstrap] 写文件失败: " + e);
        }
    }

    private FCLBootstrap() {}
}
