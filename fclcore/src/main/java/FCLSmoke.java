/**
 * M3 探针主类：在 iOS 的 JVM 里跑，验证
 * ① JLI_Launch 成功 ② classpath 里的 fclcore 类能加载 ③ 资源能读到
 */
public final class FCLSmoke {

    public static void main(String[] args) {
        p("[FCL] ===== Java 已启动 =====");
        p("[FCL] java.version = " + System.getProperty("java.version"));
        p("[FCL] java.vm.name  = " + System.getProperty("java.vm.name"));
        p("[FCL] os.name      = " + System.getProperty("os.name"));
        p("[FCL] os.arch      = " + System.getProperty("os.arch"));
        p("[FCL] java.home    = " + System.getProperty("java.home"));

        // classpath 里的 fclcore 类
        try {
            Class<?> c = Class.forName("com.tungsten.fclcore.download.MojangDownloadProvider");
            p("[FCL] fclcore class = " + c.getName() + " OK");
        } catch (Throwable t) {
            p("[FCL] fclcore class = FAILED: " + t);
        }

        // 静态初始化版本号解析（会读 assets/game/versions.txt）
        try {
            Class<?> c = Class.forName("com.tungsten.fclcore.util.versioning.GameVersionNumber");
            Object v = c.getMethod("asGameVersion", String.class).invoke(null, "1.20.1");
            p("[FCL] GameVersionNumber(1.20.1) = " + v);
        } catch (Throwable t) {
            p("[FCL] GameVersionNumber = FAILED: " + t);
        }

        // 资源
        try (var in = FCLSmoke.class.getResourceAsStream("/assets/game/versions.txt")) {
            if (in == null) {
                p("[FCL] versions.txt = MISSING");
            } else {
                byte[] b = in.readAllBytes();
                p("[FCL] versions.txt = " + b.length + " bytes OK");
            }
        } catch (Exception e) {
            p("[FCL] versions.txt = ERROR " + e);
        }

        p("[FCL] ===== DONE =====");
    }

    private static void p(String s) {
        System.out.println(s);
        System.out.flush();
    }
}
