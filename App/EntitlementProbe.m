//
//  EntitlementProbe.m
//  SecTask 系列是 Security.framework 里未公开给 Swift 的 C API。
//  在 Objective-C 里显式声明原型后即可调用，结果通过桥接头暴露给 Swift。
//

#import <Foundation/Foundation.h>
#import <Security/Security.h>
#include <TargetConditionals.h>
#include <stdio.h>
#include <sys/types.h>
#include <unistd.h>

typedef struct __SecTask *SecTaskRef;
extern SecTaskRef SecTaskCreateFromSelf(CFAllocatorRef allocator);
extern CFTypeRef SecTaskCopyValueForEntitlement(SecTaskRef task, CFStringRef entitlement, CFErrorRef *error);

// csops 在 libsystem_kernel 里，未公开头文件，这里显式声明。
extern int csops(pid_t pid, unsigned int ops, void *useraddr, size_t usersize);

#ifndef CS_OPS_STATUS
#define CS_OPS_STATUS 0
#endif
#ifndef CS_DEBUGGED
#define CS_DEBUGGED 0x10000000
#endif

/// 1 = 进程带 CS_DEBUGGED（被 debugger attach 过，JIT 的前提）
/// 0 = 没有
/// -1 = 查询失败
int FCLJITDebugFlag(void) {
    int flags = 0;
    if (csops(getpid(), CS_OPS_STATUS, &flags, sizeof(flags)) != 0) {
        return -1;
    }
    return (flags & CS_DEBUGGED) ? 1 : 0;
}

BOOL FCLHasGetTaskAllow(void) {
    SecTaskRef task = SecTaskCreateFromSelf(NULL);
    if (task == NULL) {
        return NO;
    }
    CFTypeRef value = SecTaskCopyValueForEntitlement(task, CFSTR("get-task-allow"), NULL);
    BOOL allowed = NO;
    if (value != NULL) {
        if (CFGetTypeID(value) == CFBooleanGetTypeID()) {
            allowed = CFBooleanGetValue((CFBooleanRef) value);
        } else if (CFGetTypeID(value) == CFNumberGetTypeID()) {
            int n = 0;
            CFNumberGetValue((CFNumberRef) value, kCFNumberIntType, &n);
            allowed = (n != 0);
        }
        CFRelease(value);
    }
    // SecTaskRef 是 CF 对象；这里的生命周期跟随进程，不释放也不会有问题。
    return allowed;
}

#if TARGET_OS_SIMULATOR
/// Simulator-only pre-main trace: tells us whether dyld reached Objective-C
/// constructors. It writes to the simulator app container's Documents/boot-trace.log
/// (and stderr for `simctl launch --console-pty`). No effect on device builds.
__attribute__((constructor))
static void FCLSimulatorPreMainTrace(void) {
    @autoreleasepool {
        NSString *line = [NSString stringWithFormat:@"[FCLPreMain] constructor pid=%d\n", getpid()];
        fputs(line.UTF8String, stderr);
        fflush(stderr);
        NSString *docs = [NSHomeDirectory() stringByAppendingPathComponent:@"Documents"];
        [[NSFileManager defaultManager] createDirectoryAtPath:docs withIntermediateDirectories:YES attributes:nil error:nil];
        NSString *path = [docs stringByAppendingPathComponent:@"boot-trace.log"];
        NSFileHandle *fh = [NSFileHandle fileHandleForWritingAtPath:path];
        if (fh == nil) {
            [[NSFileManager defaultManager] createFileAtPath:path contents:nil attributes:nil];
            fh = [NSFileHandle fileHandleForWritingAtPath:path];
        }
        [fh seekToEndOfFile];
        [fh writeData:[line dataUsingEncoding:NSUTF8StringEncoding]];
        [fh closeFile];
    }
}
#endif
