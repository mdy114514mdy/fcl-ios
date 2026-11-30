package com.tungsten.fclauncher.utils;

import java.io.File;

/**
 * 平台路径常量。
 *
 * <p>Android 版由 FCLPath.init(context) 填充真实私有目录；iOS/桌面版在启动时
 * 调用 {@link #init(String, String, String, String, String)} 指定根目录。
 * 这里给出的是可运行的默认值（临时目录下的 fcl-ios 沙盒），保证纯 JVM 环境可直接跑。</p>
 */
public final class FCLPath {

    private static final String DEFAULT_ROOT =
            new File(System.getProperty("java.io.tmpdir", "."), "fcl-ios").getAbsolutePath();

    public static String ROOT_DIR = DEFAULT_ROOT;
    public static String FILES_DIR = DEFAULT_ROOT + File.separator + "files";
    public static String CACHE_DIR = DEFAULT_ROOT + File.separator + "cache";
    public static String JAVA_PATH = DEFAULT_ROOT + File.separator + "java";
    public static String CACIOCAVALLO_8_DIR = DEFAULT_ROOT + File.separator + "caciocavallo8";
    public static String CACIOCAVALLO_17_DIR = DEFAULT_ROOT + File.separator + "caciocavallo17";
    public static String LOG_DIR = DEFAULT_ROOT + File.separator + "log";

    private FCLPath() {
    }

    /** iOS / 桌面平台在进程启动时调用一次。参数为空则保留默认值。 */
    public static void init(String root) {
        if (root == null || root.isEmpty()) return;
        ROOT_DIR = root;
        FILES_DIR = root + File.separator + "files";
        CACHE_DIR = root + File.separator + "cache";
        JAVA_PATH = root + File.separator + "java";
        CACIOCAVALLO_8_DIR = root + File.separator + "caciocavallo8";
        CACIOCAVALLO_17_DIR = root + File.separator + "caciocavallo17";
        LOG_DIR = root + File.separator + "log";
        ensureDirs();
    }

    public static void init(String filesDir, String cacheDir, String javaPath,
                            String cacio8Dir, String cacio17Dir) {
        if (filesDir != null) FILES_DIR = filesDir;
        if (cacheDir != null) CACHE_DIR = cacheDir;
        if (javaPath != null) JAVA_PATH = javaPath;
        if (cacio8Dir != null) CACIOCAVALLO_8_DIR = cacio8Dir;
        if (cacio17Dir != null) CACIOCAVALLO_17_DIR = cacio17Dir;
        ensureDirs();
    }

    private static void ensureDirs() {
        for (String d : new String[]{FILES_DIR, CACHE_DIR, JAVA_PATH, LOG_DIR}) {
            File f = new File(d);
            if (!f.exists()) //noinspection ResultOfMethodCallIgnored
                f.mkdirs();
        }
    }
}
