//
//  EntitlementProbe.m
//  SecTask 系列是 Security.framework 里未公开给 Swift 的 C API。
//  在 Objective-C 里显式声明原型后即可调用，结果通过桥接头暴露给 Swift。
//

#import <Foundation/Foundation.h>
#import <Security/Security.h>

typedef struct __SecTask *SecTaskRef;
extern SecTaskRef SecTaskCreateFromSelf(CFAllocatorRef allocator);
extern CFTypeRef SecTaskCopyValueForEntitlement(SecTaskRef task, CFStringRef entitlement, CFErrorRef *error);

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
