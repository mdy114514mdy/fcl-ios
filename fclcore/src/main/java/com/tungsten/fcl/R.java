package com.tungsten.fcl;

/**
 * 资源 ID 常量替代品。
 *
 * <p>fclcore 只用到 5 个字符串资源，Android 版的 R 由 aapt 生成；
 * 纯 JVM 环境用固定 ID + 名称表还原，iOS 侧可通过
 * {@link FCLApp.Context#getString(int)} 换成自己的本地化文案。</p>
 */
public final class R {

    public static final class string {
        public static final int app_version = 0x7f0a0001;
        public static final int curse_api_key = 0x7f0a0002;
        public static final int installer_running_processor = 0x7f0a0003;
        public static final int installer_running_processor_step = 0x7f0a0004;
        public static final int version_list_refreshing = 0x7f0a0005;

        private string() {
        }
    }

    private R() {
    }

    /** 默认文案表：iOS/桌面端没注入 Context 时也能拿到可读字符串。 */
    public static String stringName(int resId) {
        switch (resId) {
            case string.app_version:
                return "0.1.0";
            case string.curse_api_key:
                return "";
            case string.installer_running_processor:
                return "正在运行安装处理器";
            case string.installer_running_processor_step:
                return "正在运行安装处理器：%s";
            case string.version_list_refreshing:
                return "正在刷新版本列表";
            default:
                return "res:" + Integer.toHexString(resId);
        }
    }
}
