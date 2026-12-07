import com.tungsten.fclcore.game.Argument;
import com.tungsten.fclcore.game.Arguments;
import com.tungsten.fclcore.game.GameRepository;
import com.tungsten.fclcore.game.Version;
import com.tungsten.fclcore.util.gson.UUIDTypeAdapter;

import java.io.File;
import java.util.ArrayList;
import java.util.LinkedHashSet;
import java.util.List;
import java.util.Map;

/**
 * 纯 JVM 的启动命令构造器（iOS 侧只需要它输出的一条命令）。
 * 不依赖 Android，也不依赖 com.tungsten.fclauncher 的 JNI 桥。
 *
 * 参数替换用 fclcore 自带的 {@link Argument#toString(Map, Map)}——上游已实现好 ${...} 展开与 rules 过滤。
 */
public final class LaunchCommandBuilder {

    /** 离线账户的最小信息 */
    public static final class OfflineAuth {
        public final String username;
        public final String uuid;
        public final String accessToken = "0";

        public OfflineAuth(String username, String uuid) {
            this.username = username;
            this.uuid = uuid;
        }
    }

    public static final class Options {
        public int width = 1280;
        public int height = 720;
        public String versionType = "release";
    }

    /** 生成完整命令行：java 可执行 + jvm 参数 + -cp + 主类 + game 参数 */
    public static List<String> build(String javaExecutable,
                                     Version version,
                                     GameRepository repo,
                                     OfflineAuth auth,
                                     Options opts,
                                     File assetsRoot) {
        List<String> cmd = new ArrayList<>();
        cmd.add(javaExecutable);

        // classpath 要先算好，因为 1.20.1 的 arguments.jvm 里自带 "-cp ${classpath}"
        LinkedHashSet<String> cpEntries = new LinkedHashSet<>(repo.getClasspath(version));
        cpEntries.add(repo.getVersionJar(version).getAbsolutePath());
        String cpString = String.join(File.pathSeparator, cpEntries);

        java.util.HashMap<String, String> keys = new java.util.HashMap<>(configurations(version, repo, auth, opts));
        keys.put("${classpath}", cpString);
        keys.put("${assets_root}", assetsRoot.getAbsolutePath());

        Map<String, Boolean> features = Map.of("is_demo_user", false, "has_custom_resolution", true);

        Arguments args = version.getArguments().orElse(null);
        List<String> jvmArgs = new ArrayList<>();
        if (args != null) {
            for (Argument a : args.getJvm())
                jvmArgs.addAll(a.toString(keys, features));
        }
        cmd.addAll(jvmArgs);

        // 只在 jvm 参数里没有 -cp/-classpath 时才自己补，避免出现两个 -cp
        boolean hasCp = jvmArgs.contains("-cp") || jvmArgs.contains("-classpath");
        if (!hasCp) {
            cmd.add("-cp");
            cmd.add(cpString);
        }

        cmd.add(version.getMainClass());

        if (args != null) {
            for (Argument a : args.getGame())
                cmd.addAll(a.toString(keys, features));
        }
        return cmd;
    }

    public static Map<String, String> configurations(Version version,
                                                     GameRepository repo,
                                                     OfflineAuth auth,
                                                     Options opts) {
        File jar = repo.getVersionJar(version);
        return Map.ofEntries(
                Map.entry("${auth_player_name}", auth.username),
                Map.entry("${auth_session}", auth.accessToken),
                Map.entry("${auth_access_token}", auth.accessToken),
                Map.entry("${auth_uuid}", auth.uuid),
                Map.entry("${version_name}", version.getId()),
                Map.entry("${profile_name}", "Minecraft"),
                Map.entry("${version_type}", opts.versionType),
                Map.entry("${game_directory}", repo.getRunDirectory(version.getId()).getAbsolutePath()),
                Map.entry("${user_type}", "legacy"),
                Map.entry("${assets_index_name}",
                        version.getAssetIndex() == null ? "legacy" : version.getAssetIndex().getId()),
                Map.entry("${user_properties}", "{}"),
                Map.entry("${resolution_width}", String.valueOf(opts.width)),
                Map.entry("${resolution_height}", String.valueOf(opts.height)),
                Map.entry("${library_directory}", repo.getLibrariesDirectory(version).getAbsolutePath()),
                Map.entry("${classpath_separator}", File.pathSeparator),
                Map.entry("${primary_jar}", jar.getAbsolutePath()),
                Map.entry("${file_separator}", File.pathSeparator),
                Map.entry("${primary_jar_name}", jar.getName()),
                // 有些版本会引用，给个空串避免残留 ${...}
                Map.entry("${clientid}", ""),
                Map.entry("${auth_xuid}", ""),
                Map.entry("${launcher_name}", "FCL"),
                Map.entry("${launcher_version}", "0.2.0"),
                Map.entry("${natives_directory}", repo.getLibrariesDirectory(version).getAbsolutePath())
        );
    }

    private LaunchCommandBuilder() {}
}
