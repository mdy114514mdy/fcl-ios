//
//  HIDPatch.m
//  libjvm 初始化时会去 IOKit / BackBoardServices 注册 HID 事件回调，
//  在普通 App 里这一步抛 NSInternalInconsistencyException 直接 abort。
//  探针不需要硬件输入，这里把那个注册函数 rebind 成 no-op。
//
//  注意：rebind_symbols 只影响「之后」的符号绑定，所以必须在起 JVM 之前调用。
//

#import "HIDPatch.h"
#import "fishhook.h"
#import <dlfcn.h>

static void (*orig_BKSHIDEventRegisterEventCallbackOnQueue)(id, id) = NULL;

static void fcl_noop_HID(id queue, id block) {
    NSLog(@"[HIDPatch] BKSHIDEventRegisterEventCallbackOnQueue blocked (queue=%p)", queue);
}

BOOL FCLPatchHIDRegistration(void) {
    // 先确保框架已加载，否则符号不在本进程的符号表里
    void *h = dlopen("/System/Library/PrivateFrameworks/BackBoardServices.framework/BackBoardServices",
                     RTLD_LAZY);
    if (!h) {
        NSLog(@"[HIDPatch] dlopen BackBoardServices failed: %s", dlerror());
        return NO;
    }

    struct rebinding rb;
    rb.name = "BKSHIDEventRegisterEventCallbackOnQueue";
    rb.replacement = (void *)fcl_noop_HID;
    rb.replaced = (void **)&orig_BKSHIDEventRegisterEventCallbackOnQueue;

    int r = rebind_symbols(&rb, 1);
    NSLog(@"[HIDPatch] rebind BKSHIDEventRegisterEventCallbackOnQueue -> %@ (ret=%d)",
          r == 0 ? @"ok" : @"failed", r);
    return r == 0;
}
