package com.tungsten.fcl;

import java.io.File;

/**
 * 最小化的应用上下文替代品。
 *
 * <p>Android 版里 FCLApp 是 Application 子类，fclcore 只用到
 * {@code getAppContext().getString(resId)} 取本地化字符串、
 * 以及少量目录/包名信息。iOS 侧在启动时调用
 * {@link #setAppContext(Context)} 注入自己的实现即可。</p>
 */
public final class FCLApp {

    public interface Context {
        String getString(int resId);

        /** Android 资源支持 getString(id, args...)，这里用 String.format 等价实现。 */
        default String getString(int resId, Object... args) {
            String template = getString(resId);
            try {
                return String.format(template, args);
            } catch (RuntimeException e) {
                return template;
            }
        }

        String getPackageName();

        File getFilesDir();

        File getCacheDir();
    }

    private static final Context DEFAULT = new Context() {
        @Override
        public String getString(int resId) {
            return R.stringName(resId);
        }

        @Override
        public String getPackageName() {
            return "com.tungsten.fcl";
        }

        @Override
        public File getFilesDir() {
            return new File(com.tungsten.fclauncher.utils.FCLPath.FILES_DIR);
        }

        @Override
        public File getCacheDir() {
            return new File(com.tungsten.fclauncher.utils.FCLPath.CACHE_DIR);
        }
    };

    private static volatile Context context = DEFAULT;

    private FCLApp() {
    }

    public static Context getAppContext() {
        return context;
    }

    public static void setAppContext(Context c) {
        context = (c == null) ? DEFAULT : c;
    }
}
