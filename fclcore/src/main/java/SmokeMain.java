import com.tungsten.fclcore.download.DownloadProvider;
import com.tungsten.fclcore.download.MojangDownloadProvider;
import com.tungsten.fclcore.download.game.GameVersionList;
import com.tungsten.fclcore.download.game.GameRemoteVersion;
import com.tungsten.fclcore.task.Task;

import java.net.HttpURLConnection;
import java.net.URL;
import java.util.Collection;

/**
 * M1 桌面 smoke test：验证 fclcore 在纯 JVM（无 Android）上能跑通
 * 「拉版本清单 → 解析 → 取远程版本 → 下载 version json」这条链。
 */
public final class SmokeMain {

    public static void main(String[] args) throws Exception {
        System.out.println("[1] 构造 DownloadProvider");
        DownloadProvider provider = new MojangDownloadProvider();
        System.out.println("    ok: " + provider.getClass().getName());

        System.out.println("[1.5] 设置缓存目录");
        java.nio.file.Path cacheDir = java.nio.file.Path.of("E:/deepseek/_smoke/cache");
        java.nio.file.Files.createDirectories(cacheDir);
        com.tungsten.fclcore.util.CacheRepository.setInstance(
                new com.tungsten.fclcore.download.DefaultCacheRepository(cacheDir));
        System.out.println("    ok: " + cacheDir);

        System.out.println("[2] 拉取 version_manifest（真实网络）");
        long t0 = System.currentTimeMillis();
        GameVersionList list = new GameVersionList(provider);
        Task<?> refresh = list.refreshAsync();
        refresh.run();
        long t1 = System.currentTimeMillis();
        System.out.println("    耗时 " + (t1 - t0) + " ms");

        System.out.println("[3] 取 1.20.1 的远程版本");
        Collection<? extends GameRemoteVersion> versions = list.getVersions("1.20.1");
        System.out.println("    候选数: " + versions.size());

        GameRemoteVersion target = null;
        for (GameRemoteVersion v : versions) {
            if ("1.20.1".equals(v.getGameVersion())) { target = v; break; }
        }
        if (target == null && !versions.isEmpty()) target = versions.iterator().next();
        if (target == null) {
            System.out.println("    !! 没有拿到任何版本");
            System.exit(2);
        }
        System.out.println("    版本 id: " + target.getGameVersion());
        String jsonUrl = target.getUrls().isEmpty() ? null : target.getUrls().get(0);
        System.out.println("    json url: " + jsonUrl);
        if (jsonUrl == null) { System.out.println("    !! 没有 URL"); System.exit(4); }

        System.out.println("[4] 下载 version json");
        HttpURLConnection conn = (HttpURLConnection) new URL(jsonUrl).openConnection();
        conn.setConnectTimeout(15000);
        conn.setReadTimeout(30000);
        conn.setRequestProperty("User-Agent", "FCL-Smoke/1.0");
        int code = conn.getResponseCode();
        System.out.println("    HTTP " + code);
        if (code != 200) {
            System.out.println("    !! 下载失败");
            System.exit(3);
        }
        byte[] body = conn.getInputStream().readAllBytes();
        System.out.println("    字节数: " + body.length);
        String head = new String(body, 0, Math.min(120, body.length), "UTF-8");
        System.out.println("    开头: " + head.replace('\n', ' '));

        System.out.println("[5] 结论");
        System.out.println("    PASS  清单可用、远程版本可解析、HTTP 下载通");
        System.exit(0);
    }
}
