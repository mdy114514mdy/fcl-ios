import com.tungsten.fclcore.download.DefaultCacheRepository;
import com.tungsten.fclcore.download.DefaultDependencyManager;
import com.tungsten.fclcore.download.MojangDownloadProvider;
import com.tungsten.fclcore.download.game.GameVersionList;
import com.tungsten.fclcore.download.game.GameRemoteVersion;
import com.tungsten.fclcore.download.game.VersionJsonDownloadTask;
import com.tungsten.fclcore.game.DefaultGameRepository;
import com.tungsten.fclcore.game.Version;
import com.tungsten.fclcore.util.CacheRepository;
import com.tungsten.fclcore.util.gson.JsonUtils;

import java.io.File;
import java.nio.file.Files;
import java.nio.file.Path;
import java.util.List;

/**
 * M1.6 启动命令验证：用已下载好的 1.20.1 组装完整 java 命令行并打印。
 * 不真的启动游戏（那需要图形栈），只验证「命令行是否合理、占位符是否全部展开」。
 */
public final class LaunchSmoke {

    public static void main(String[] args) throws Exception {
        Path root = Path.of("E:/deepseek/_smoke/install");
        Path repoDir = root.resolve("game");
        Path cacheDir = root.resolve("cache");
        Files.createDirectories(repoDir);
        Files.createDirectories(cacheDir);

        DefaultGameRepository repo = new DefaultGameRepository(repoDir.toFile());
        var provider = new MojangDownloadProvider();
        var cache = new DefaultCacheRepository(cacheDir);
        CacheRepository.setInstance(cache);
        var dm = new DefaultDependencyManager(repo, provider, cache);

        System.out.println("[1] 取 version json 并解析");
        String json = new VersionJsonDownloadTask("1.20.1", dm).run();
        Version version = JsonUtils.fromNonNullJson(json, Version.class);
        System.out.println("    libraries = " + version.getLibraries().size());

        System.out.println("[2] 组装命令行");
        var auth = new LaunchCommandBuilder.OfflineAuth("Steve",
                "5627dd98-e6be-3c21-b8a8-e92344183641");
        var opts = new LaunchCommandBuilder.Options();
        File assetsRoot = repoDir.resolve("assets").toFile();
        List<String> cmd = LaunchCommandBuilder.build(
                "E:/deepseek/jdk/jdk-21.0.13.1+2/bin/java", version, repo, auth, opts, assetsRoot);

        System.out.println("[3] 命令行共 " + cmd.size() + " 段");
        for (int i = 0; i < cmd.size(); i++) {
            String s = cmd.get(i);
            String shown = s.length() > 110 ? s.substring(0, 110) + "…" : s;
            System.out.printf("    [%02d] %s%n", i, shown);
        }

        System.out.println("[4] 自检");
        long unresolved = cmd.stream().filter(s -> s.contains("${")).count();
        System.out.println("    未展开占位符: " + unresolved);
        boolean hasMain = cmd.contains(version.getMainClass());
        System.out.println("    主类 " + version.getMainClass() + " : " + (hasMain ? "在" : "缺失"));
        int cpIdx = cmd.indexOf("-cp");
        if (cpIdx < 0) cpIdx = cmd.indexOf("-classpath");
        long cpEntries = 0;
        if (cpIdx >= 0 && cpIdx + 1 < cmd.size()) {
            String cp = cmd.get(cpIdx + 1);
            cpEntries = cp.split(java.util.regex.Pattern.quote(File.pathSeparator)).length;
            System.out.println("    classpath 总长 " + cp.length() + " 字符");
        }
        System.out.println("    classpath 里的 jar 数: " + cpEntries);

        if (unresolved > 0 || !hasMain) {
            System.out.println("[5] 结论：FAIL");
            System.exit(4);
        }
        System.out.println("[5] 结论：PASS  命令行可交给 JLI_Launch");
    }
}
