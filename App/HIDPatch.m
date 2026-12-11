//
//  HIDPatch.m
//  libjvm 初始化时会去 IOKit / BackBoardServices 注册 HID 事件回调，
//  在普通 App 里这一步抛 NSInternalInconsistencyException 直接 abort。
//
//  2026-12-11 实测结论：
//  - rebind BKSHIDEventRegisterEventCallbackOnQueue -> ret=0 但 replaced=no，
//    说明该符号不是本进程任何 image 直接引用的（BackBoardServices 内部自己调自己），
//    fishhook / dyld_dynamic_interpose 都拦不到。
//  - 改从「异常抛出点」下手：hook objc_exception_throw（libobjc 的导出函数，
//    本进程必然引用），打印 name/reason，命中 HID/UIApplication 相关就吞掉。
//

#import "HIDPatch.h"
#import "fishhook.h"
#import <dlfcn.h>
#import <stdio.h>

static void (*orig_BKSHID)(id, id) = NULL;
static void (*orig_objc_exception_throw)(id) = NULL;

static void fcl_noop_HID(id queue, id block) {
    fprintf(stderr, "[HIDPatch] BKSHIDEventRegisterEventCallbackOnQueue blocked\n");
    fflush(stderr);
}

static void logp(const char *fmt, ...) {
    va_list ap;
    va_start(ap, fmt);
    vfprintf(stderr, fmt, ap);
    va_end(ap);
    fprintf(stderr, "\n");
    fflush(stderr);
}

/// 命中就吞掉：返回后调用方继续执行（状态可能不完整，但比 abort 好排查）
static void fcl_exception_throw(id exception) {
    @autoreleasepool {
        NSString *name = nil;
        NSString *reason = nil;
        @try {
            name = [exception name];
            reason = [exception reason];
        } @catch (__unused NSException *e) {
        }
        logp("[HIDPatch] ObjC exception: name=%s reason=%s",
             name ? name.UTF8String : "(nil)",
             reason ? reason.UTF8String : "(nil)");

        BOOL hidRelated = NO;
        if (reason) {
            NSString *lower = [reason lowercaseString];
            hidRelated = [lower containsString:@"hid"]
                      || [lower containsString:@"uiapplication"]
                      || [lower containsString:@"main thread"];
        }
        if (hidRelated) {
            logp("[HIDPatch] swallowed (HID-related), returning to caller");
            return;
        }
    }
    if (orig_objc_exception_throw) {
        orig_objc_exception_throw(exception);
    }
}

BOOL FCLPatchHIDRegistration(void) {
    void *h = dlopen("/System/Library/PrivateFrameworks/BackBoardServices.framework/BackBoardServices",
                     RTLD_LAZY);
    if (!h) {
        logp("[HIDPatch] dlopen BackBoardServices failed: %s", dlerror());
    }

    struct rebinding rbs[2];
    int n = 0;

    rbs[n].name = "BKSHIDEventRegisterEventCallbackOnQueue";
    rbs[n].replacement = (void *)fcl_noop_HID;
    rbs[n].replaced = (void **)&orig_BKSHID;
    n++;

    rbs[n].name = "objc_exception_throw";
    rbs[n].replacement = (void *)fcl_exception_throw;
    rbs[n].replaced = (void **)&orig_objc_exception_throw;
    n++;

    int r = rebind_symbols(rbs, n);
    logp("[HIDPatch] rebind ret=%d | BKSHID replaced=%s | objc_exception_throw replaced=%s",
         r,
         orig_BKSHID ? "yes" : "no",
         orig_objc_exception_throw ? "yes" : "no");
    return r == 0;
}
