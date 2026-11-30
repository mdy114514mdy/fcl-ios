//
//  Bridging-Header.h
//  Objective-C / C 桥接头。
//

#import <Foundation/Foundation.h>

/// App/EntitlementProbe.m 提供：读自身 entitlements 里的 get-task-allow
BOOL FCLHasGetTaskAllow(void);
