//
//  HIDPatch.h
//  运行时把 BKSHIDEventRegisterEventCallbackOnQueue 换成空实现。
//

#import <Foundation/Foundation.h>

/// 返回 YES 表示 rebind 成功
BOOL FCLPatchHIDRegistration(void);
