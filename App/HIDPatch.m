//
//  HIDPatch.m
//  libjvm 初始化时会去 IOKit / BackBoardServices 注册 HID 事件回调，
//  在普通 App 里这一步抛 NSInternalInconsistencyException 直接 abort。
//  探针不需要硬件输入，这里把那个注册函数 rebind 成 no-op。
//
//  关键（2026-12-11 修正）：rebind_symbols 只处理「调用时已加载」的 image。
//  libjvm 是 dlopen(libjli) 时才被连带加载的，所以必须在 dlopen 之后**再调一次**，
//  否则 libjvm 的符号表根本不在扫描范围内。
//  另外日志必须走 stderr：NSLog 走 os_log，freopen 抓不到。
//

#import "HIDPatch.h"
#import "fishhook.h"
#import <dlfcn.h>
#import <stdio.h>

static void (*orig_BKSHIDEventRegisterEventCallbackOnQueue)(id, id) = NULL;

static void fcl_noop_HID(id queue, id block) {
    fprintf(stderr, "[HIDPatch] BKSHIDEventRegisterEventCallbackOnQueue blocked\n");
    fflush(stderr);
}

BOOL FCLPatchHIDRegistration(void) {
    // 先确保框架已加载，否则符号不在本进程的符号表里
    void *h = dlopen("/System/Library/PrivateFrameworks/BackBoardServices.framework/BackBoardServices",
                     RTLD_LAZY);
    if (!h) {
        fprintf(stderr, "[HIDPatch] dlopen BackBoardServices failed: %s\n", dlerror());
        fflush(stderr);
        return NO;
    }

    struct rebinding rb;
    rb.name = "BKSHIDEventRegisterEventCallbackOnQueue";
    rb.replacement = (void *)fcl_noop_HID;
    rb.replaced = (void **)&orig_BKSHIDEventRegisterEventCallbackOnQueue;

    int r = rebind_symbols(&rb, 1);
    fprintf(stderr, "[HIDPatch] rebind ret=%d replaced=%s\n",
            r, orig_BKSHIDEventRegisterEventCallbackOnQueue ? "yes" : "no");
    fflush(stderr);
    return r == 0;
}
