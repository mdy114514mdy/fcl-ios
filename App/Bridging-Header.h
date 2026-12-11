//
//  Bridging-Header.h
//  Objective-C / C 桥接头。
//

#import <Foundation/Foundation.h>
#import <mach-o/dyld.h>   // _dyld_image_count / _dyld_get_image_name

/// App/EntitlementProbe.m 提供：读自身 entitlements 里的 get-task-allow
BOOL FCLHasGetTaskAllow(void);

/// 1 = 进程带 CS_DEBUGGED（JIT 的前提），0 = 没有，-1 = 查询失败
int FCLJITDebugFlag(void);

#import "HIDPatch.h"
