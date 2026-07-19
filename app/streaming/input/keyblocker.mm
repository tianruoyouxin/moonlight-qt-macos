#include "keyblocker.h"
#include <QtCore/QStringView>
#include <QtCore/QDebug>
#include <QtCore/QString>
#import <Carbon/Carbon.h>
#import <ApplicationServices/ApplicationServices.h>
#include <QPoint>
#include <QDebug>
#import <AppKit/AppKit.h>
#import <CoreFoundation/CoreFoundation.h>
#include <unistd.h>  // for usleep

// 构造函数
keyblocker::keyblocker() {}

/**
 * 将NSString转换为QString
 * @param nsstr 输入的NSString对象
 * @return 转换后的QString
 */
QString qt_mac_NSStringToQString(NSString *nsstr) {
    if (!nsstr) {
        return QString();
    }

    NSUInteger length = [nsstr length];
    unichar *chars = new unichar[length];
    [nsstr getCharacters:chars range:NSMakeRange(0, length)];

    QString result = QString::fromUtf16(reinterpret_cast<const char16_t*>(chars), static_cast<int>(length));
    delete[] chars;
    return result;
}

QString appname = "";

/**
 * 获取鼠标所在窗口信息
 */
static void GetWindowTitleItem() {
    @autoreleasepool {
        // 获取鼠标位置
        NSPoint mouseLoc = [NSEvent mouseLocation];

        // 获取窗口号
        NSInteger windowNumber = [NSWindow windowNumberAtPoint:mouseLoc belowWindowWithWindowNumber:0];
        if (windowNumber == 0) {
            return;
        }

        // 获取窗口信息
        CGWindowID windowID = (CGWindowID)windowNumber;
        CFArrayRef windowArray = CFArrayCreate(NULL, (const void **)&windowID, 1, NULL);
        NSArray *windowInfos = CFBridgingRelease(CGWindowListCreateDescriptionFromArray(windowArray));
        CFRelease(windowArray);

        if (windowInfos.count == 0) {
            return;
        }

        // 解析窗口信息
        NSDictionary *windowInfo = windowInfos.firstObject;

        // 获取窗口基础信息
        NSString *windowName = windowInfo[(NSString *)kCGWindowName];
        NSString *ownerName = windowInfo[(NSString *)kCGWindowOwnerName];
        pid_t processID = [windowInfo[(NSString *)kCGWindowOwnerPID] intValue];

        // 获取窗口尺寸
        CGRect windowBounds;
        CGRectMakeWithDictionaryRepresentation((CFDictionaryRef)windowInfo[(id)kCGWindowBounds], &windowBounds);

        // 获取应用详情
        NSRunningApplication *app = [NSRunningApplication runningApplicationWithProcessIdentifier:processID];
        if (!app) {
            return;
        }

        // 检查特殊应用
        if ([app.bundleIdentifier isEqualToString:@"com.apple.dock"] ||
            [app.bundleIdentifier isEqualToString:@"com.example.LinkedNotesUIService"]) {
            return;
        }

        // 检查菜单栏区域
        NSArray *allWindows = CFBridgingRelease(CGWindowListCopyWindowInfo(
            kCGWindowListOptionOnScreenOnly | kCGWindowListExcludeDesktopElements,
            kCGNullWindowID));

        for (NSDictionary *winInfo in allWindows) {
            if ([winInfo[(NSString *)kCGWindowName] isEqualToString:@"Menubar"]) {
                CGRect menuBounds;
                CGRectMakeWithDictionaryRepresentation((CFDictionaryRef)winInfo[(id)kCGWindowBounds], &menuBounds);

                if (CGRectContainsPoint(menuBounds, windowBounds.origin)) {
                    return;
                }
            }
        }

        // 准备最终结果
        QString finalAppName = qt_mac_NSStringToQString(app.localizedName);
        QString finalWindowTitle = windowName ? qt_mac_NSStringToQString(windowName) : finalAppName;
        appname = finalAppName;
    }
}

/**
 * 判断是否应该拦截快捷键
 * @return YES表示需要拦截，NO表示不需要
 */
// BOOL ShouldInterceptHotkey(void) {
//     GetWindowTitleItem();
//     if (appname == "Moonlight") {
//         return YES;
//     } else {
//         return NO;
//     }
// }

/**
 * 获取当前前台应用信息
 */
static void GetForegroundAppInfo() {
    @autoreleasepool {
        NSRunningApplication *frontApp = [[NSWorkspace sharedWorkspace] frontmostApplication];
        if (frontApp) {
            appname = qt_mac_NSStringToQString(frontApp.localizedName);
        }
    }
}

/**
 * 判断是否应该拦截当前快捷键
 */
static BOOL ShouldInterceptHotkey() {
    GetForegroundAppInfo();
    return [appname.toNSString() containsString:@"Moonlight"];
}


/**
 * 转换快捷键（Command → Control）
 * @param keyCode 键码
 * @param modifiers 修饰键标志
 */
static void ConvertHotkey(CGKeyCode keyCode, CGEventFlags modifiers) {
    CGEventSourceRef source = CGEventSourceCreate(kCGEventSourceStatePrivate);
    if (!source) {
        NSLog(@"[Error] Failed to create event source");
        return;
    }

    // 转换修饰键：Command → Control
    CGEventFlags newModifiers = 0;
    if (modifiers & kCGEventFlagMaskCommand) {
        newModifiers |= kCGEventFlagMaskControl;
    }

    // 保留其他修饰键
    if (modifiers & kCGEventFlagMaskShift) {
        newModifiers |= kCGEventFlagMaskShift;
    }
    if (modifiers & kCGEventFlagMaskAlternate) {
        newModifiers |= kCGEventFlagMaskAlternate;
    }

    // 发送Control按下事件
    if (newModifiers & kCGEventFlagMaskControl) {
        CGEventRef ctrlDown = CGEventCreateKeyboardEvent(source, kVK_Control, true);
        if (ctrlDown) {
            CGEventPost(kCGHIDEventTap, ctrlDown);
            usleep(10000);  // 10ms延迟
            CFRelease(ctrlDown);
        }
    }

    // 发送目标键按下事件
    CGEventRef keyDown = CGEventCreateKeyboardEvent(source, keyCode, true);
    if (keyDown) {
        CGEventSetFlags(keyDown, newModifiers);
        CGEventPost(kCGHIDEventTap, keyDown);
        usleep(20000);  // 20ms按住时间
        CFRelease(keyDown);
    }

    // 发送目标键释放事件
    CGEventRef keyUp = CGEventCreateKeyboardEvent(source, keyCode, false);
    if (keyUp) {
        CGEventPost(kCGHIDEventTap, keyUp);
        usleep(10000);  // 10ms延迟
        CFRelease(keyUp);
    }

    // 发送Control释放事件
    if (newModifiers & kCGEventFlagMaskControl) {
        CGEventRef ctrlUp = CGEventCreateKeyboardEvent(source, kVK_Control, false);
        if (ctrlUp) {
            CGEventPost(kCGHIDEventTap, ctrlUp);
            usleep(10000);  // 10ms延迟
            CFRelease(ctrlUp);
        }
    }

    CFRelease(source);
}

/**
 * 处理特殊组合键（如Alt+F4）
 * @param mainKey 主键码
 * @param modifiers 修饰键标志
 * @param winKey Windows键码
 */
static void ConvertSpecialCombo(CGKeyCode mainKey, CGEventFlags modifiers, CGKeyCode winKey) {
    CGEventSourceRef source = CGEventSourceCreate(kCGEventSourceStatePrivate);
    if (!source) return;

    // 按下Alt（Option）
    CGEventRef altDown = CGEventCreateKeyboardEvent(source, kVK_RightCommand, true);
    CGEventPost(kCGHIDEventTap, altDown);
    usleep(10000);  // 10ms延迟
    CFRelease(altDown);

    // 按下目标键
    CGEventRef keyDown = CGEventCreateKeyboardEvent(source, winKey, true);
    CGEventSetFlags(keyDown, kCGEventFlagMaskAlternate);
    CGEventPost(kCGHIDEventTap, keyDown);
    usleep(20000);  // 20ms延迟
    CFRelease(keyDown);

    // 释放目标键
    CGEventRef keyUp = CGEventCreateKeyboardEvent(source, winKey, false);
    CGEventPost(kCGHIDEventTap, keyUp);
    usleep(10000);  // 10ms延迟
    CFRelease(keyUp);

    // 释放Alt
    CGEventRef altUp = CGEventCreateKeyboardEvent(source, kVK_RightCommand, false);
    CGEventPost(kCGHIDEventTap, altUp);
    usleep(10000);  // 10ms延迟
    CFRelease(altUp);

    CFRelease(source);
}

/**
 * 模拟Ctrl+Shift+Desktop组合键
 */
void simulateCtrlShiftdesktop() {
    CGEventSourceRef source = CGEventSourceCreate(kCGEventSourceStateHIDSystemState);

    // 按下Control
    CGEventRef ctrlDown = CGEventCreateKeyboardEvent(source, (CGKeyCode)59, true);
    CGEventSetFlags(ctrlDown, kCGEventFlagMaskControl);
    CGEventPost(kCGHIDEventTap, ctrlDown);
    usleep(10000); // 10ms延迟

    // 按下Shift
    CGEventRef shiftDown = CGEventCreateKeyboardEvent(source, (CGKeyCode)56, true);
    CGEventSetFlags(shiftDown, kCGEventFlagMaskControl | kCGEventFlagMaskShift);
    CGEventPost(kCGHIDEventTap, shiftDown);
    usleep(10000); // 10ms延迟

    // 按下Escape
    CGEventRef escDown = CGEventCreateKeyboardEvent(source, (CGKeyCode)kVK_ANSI_M, true);
    CGEventSetFlags(escDown, kCGEventFlagMaskControl | kCGEventFlagMaskShift);
    CGEventPost(kCGHIDEventTap, escDown);
    usleep(50000); // 50ms延迟

    // 释放Escape
    CGEventRef escUp = CGEventCreateKeyboardEvent(source, (CGKeyCode)kVK_ANSI_M, false);
    CGEventSetFlags(escUp, kCGEventFlagMaskControl | kCGEventFlagMaskShift);
    CGEventPost(kCGHIDEventTap, escUp);
    usleep(10000); // 10ms延迟

    // 释放Shift
    CGEventRef shiftUp = CGEventCreateKeyboardEvent(source, (CGKeyCode)56, false);
    CGEventSetFlags(shiftUp, kCGEventFlagMaskControl);
    CGEventPost(kCGHIDEventTap, shiftUp);
    usleep(10000); // 10ms延迟

    // 释放Control
    CGEventRef ctrlUp = CGEventCreateKeyboardEvent(source, (CGKeyCode)59, false);
    CGEventPost(kCGHIDEventTap, ctrlUp);
    usleep(10000); // 10ms延迟

    // 清理资源
    CFRelease(ctrlDown);
    CFRelease(shiftDown);
    CFRelease(escDown);
    CFRelease(escUp);
    CFRelease(shiftUp);
    CFRelease(ctrlUp);
    CFRelease(source);
}

/**
 * 模拟Ctrl+Shift+Esc组合键
 */
void simulateCtrlShiftEsc() {
    CGEventSourceRef source = CGEventSourceCreate(kCGEventSourceStateHIDSystemState);

    // 按下Control
    CGEventRef ctrlDown = CGEventCreateKeyboardEvent(source, (CGKeyCode)59, true);
    CGEventSetFlags(ctrlDown, kCGEventFlagMaskControl);
    CGEventPost(kCGHIDEventTap, ctrlDown);
    usleep(10000); // 10ms延迟

    // 按下Shift
    CGEventRef shiftDown = CGEventCreateKeyboardEvent(source, (CGKeyCode)56, true);
    CGEventSetFlags(shiftDown, kCGEventFlagMaskControl | kCGEventFlagMaskShift);
    CGEventPost(kCGHIDEventTap, shiftDown);
    usleep(10000); // 10ms延迟

    // 按下Escape
    CGEventRef escDown = CGEventCreateKeyboardEvent(source, (CGKeyCode)53, true);
    CGEventSetFlags(escDown, kCGEventFlagMaskControl | kCGEventFlagMaskShift);
    CGEventPost(kCGHIDEventTap, escDown);
    usleep(50000); // 50ms延迟

    // 释放Escape
    CGEventRef escUp = CGEventCreateKeyboardEvent(source, (CGKeyCode)53, false);
    CGEventSetFlags(escUp, kCGEventFlagMaskControl | kCGEventFlagMaskShift);
    CGEventPost(kCGHIDEventTap, escUp);
    usleep(10000); // 10ms延迟

    // 释放Shift
    CGEventRef shiftUp = CGEventCreateKeyboardEvent(source, (CGKeyCode)56, false);
    CGEventSetFlags(shiftUp, kCGEventFlagMaskControl);
    CGEventPost(kCGHIDEventTap, shiftUp);
    usleep(10000); // 10ms延迟

    // 释放Control
    CGEventRef ctrlUp = CGEventCreateKeyboardEvent(source, (CGKeyCode)59, false);
    CGEventPost(kCGHIDEventTap, ctrlUp);
    usleep(10000); // 10ms延迟

    // 清理资源
    CFRelease(ctrlDown);
    CFRelease(shiftDown);
    CFRelease(escDown);
    CFRelease(escUp);
    CFRelease(shiftUp);
    CFRelease(ctrlUp);
    CFRelease(source);
}

/**
 * 事件回调函数
 * @param proxy 事件代理
 * @param type 事件类型
 * @param event 事件对象
 * @param refcon 用户数据
 * @return 处理后的时间对象
 */
#include "staticvalue.h"


#include "Input.h"

// static CGEventRef eventCallback(CGEventTapProxy proxy,
//                                 CGEventType type,
//                                 CGEventRef event,
//                                 void *refcon)
// {
//     if (type == kCGEventKeyDown) {
//         CGKeyCode keyCode = (CGKeyCode)CGEventGetIntegerValueField(event, kCGKeyboardEventKeycode);
//         CGEventFlags modifiers = CGEventGetFlags(event);
//         CGEventFlags flags     = CGEventGetFlags(event);

//         // 只想要 Command 独占
//         bool onlyCommand = (flags & kCGEventFlagMaskCommand) &&        // 有 Command
//                            !(flags & (kCGEventFlagMaskShift   |       // 没有 Shift
//                                       kCGEventFlagMaskAlternate |     // 没有 Option
//                                       kCGEventFlagMaskControl));      // 没有 Control

//         bool onlyCommandShift = (flags & kCGEventFlagMaskCommand) &&   // 有 Command
//                                 (flags & kCGEventFlagMaskShift)   &&  // 有 Shift
//                                 !(flags & (kCGEventFlagMaskAlternate |// 没有 Option
//                                            kCGEventFlagMaskControl)); // 没有 Control

//         bool onlyCommandShiftOpt = (flags & kCGEventFlagMaskCommand) &&   // 有 Command
//                                    (flags & kCGEventFlagMaskShift)   &&   // 有 Shift
//                                    (flags & kCGEventFlagMaskAlternate) && // 有 Option
//                                    !(flags & kCGEventFlagMaskControl);    // 没有 Control

//         // 严格检测：仅当 Control 和 Command 同时按下，且无其他修饰键（Shift/Option）
//         // bool isCtrlCommandOnly = (flags & kCGEventFlagMaskCommand) &&  // 有 Command
//         //                         (flags & kCGEventFlagMaskControl) &&   // 有 Control
//         //                         !(flags & (kCGEventFlagMaskShift |     // 无 Shift
//         //                                   kCGEventFlagMaskAlternate)) && // 无 Option
//         //                         (CGEventGetType(event) == kCGEventFlagsChanged); // 只是修饰键变化事件

//         // 仅拦截纯粹的 Control + Command 组合（没有其他键）
//         // if (isCtrlCommandOnly)
//         // {
//         //     handler->SendRemoteKeyCombo("Ctrl+A");
//         //     return NULL; // 拦截
//         // }

//         // 只处理Command组合键
//         if (modifiers & kCGEventFlagMaskCommand) {
//             // 检查是否是Shift+Command+C/V
//             if ((modifiers & kCGEventFlagMaskShift) &&
//                 (keyCode == kVK_ANSI_C || keyCode == kVK_ANSI_V)) {
//                 return event;
//             }

//             // 检查是否应该拦截
//             if (!ShouldInterceptHotkey()) {
//                 return event;
//             }

//             // 处理各种快捷键
//             switch (keyCode) {
//                 case kVK_ANSI_A:  // 全选
//                     if (onlyCommand)
//                     {
//                       handler->SendRemoteKeyCombo("Ctrl+A");
//                     // ConvertHotkey(kVK_ANSI_A, modifiers);
//                     }
//                     else
//                     {
//                           return event;
//                     }
//                     return NULL;
//                 case kVK_ANSI_C:  // 复制
//                     if (onlyCommand)
//                         handler->SendRemoteKeyCombo("Ctrl+C");
//                     // ConvertHotkey(kVK_ANSI_C, modifiers);
//                     return NULL;

//                 case kVK_ANSI_V:  // 粘贴
//                     if (onlyCommand)
//                         handler->SendRemoteKeyCombo("Ctrl+V");
//                     // ConvertHotkey(kVK_ANSI_V, modifiers);
//                     return NULL;

//                 case kVK_ANSI_X:  // 剪切
//                     if (onlyCommand)
//                         handler->SendRemoteKeyCombo("Ctrl+X");
//                     // ConvertHotkey(kVK_ANSI_X, modifiers);
//                     return NULL;

//                 case kVK_ANSI_I:  // 格式化
//                     if (onlyCommand)
//                         handler->SendRemoteKeyCombo("Ctrl+I");
//                     // ConvertHotkey(kVK_ANSI_I, modifiers);
//                     return NULL;

//                 case kVK_ANSI_Y:  // 历史记录
//                     if (onlyCommand)
//                         handler->SendRemoteKeyCombo("Ctrl+H");
//                     // ConvertHotkey(kVK_ANSI_H, modifiers);
//                     return NULL;

//                 case kVK_ANSI_Slash:      // /
//                 case kVK_ANSI_KeypadDivide:// 小键盘/
//                     if (onlyCommand)
//                         handler->SendRemoteKeyCombo("Ctrl+Slash");
//                     // ConvertHotkey(kVK_ANSI_Slash, modifiers);
//                     return NULL;

//                 case kVK_ANSI_Z:  // 撤销/重做
//                     if (onlyCommandShift) {
//                         handler->SendRemoteKeyCombo("Ctrl+Y");
//                         // ConvertHotkey(kVK_ANSI_Y, modifiers);
//                     } else {
//                         if (onlyCommand)
//                             handler->SendRemoteKeyCombo("Ctrl+Z");
//                         // ConvertHotkey(kVK_ANSI_Z, modifiers);
//                     }
//                     return NULL;



//                 case kVK_ANSI_N:  // 新建
//                     if (onlyCommand)
//                         handler->SendRemoteKeyCombo("Ctrl+N");
//                     // ConvertHotkey(kVK_ANSI_N, modifiers);
//                     return NULL;

//                 case kVK_ANSI_O:  // 打开
//                     if (onlyCommand)
//                         handler->SendRemoteKeyCombo("Ctrl+O");
//                     // ConvertHotkey(kVK_ANSI_O, modifiers);
//                     return NULL;

//                 case kVK_ANSI_S:  // 保存
//                     if (onlyCommand)
//                         handler->SendRemoteKeyCombo("Ctrl+S");
//                     // ConvertHotkey(kVK_ANSI_S, modifiers);
//                     return NULL;

//                 case kVK_ANSI_P:  // 打印
//                     if (onlyCommand)
//                         handler->SendRemoteKeyCombo("Ctrl+P");
//                     // ConvertHotkey(kVK_ANSI_P, modifiers);
//                     return NULL;

//                 case kVK_ANSI_W:  // 关闭窗口
//                     if (onlyCommand)
//                         handler->SendRemoteKeyCombo("Ctrl+W");
//                     // ConvertHotkey(kVK_ANSI_W, modifiers);
//                     return NULL;

//                 case kVK_ANSI_F:  // 查找
//                     if (onlyCommand)
//                         handler->SendRemoteKeyCombo("Ctrl+F");
//                     // ConvertHotkey(kVK_ANSI_F, modifiers);
//                     return NULL;

//                 case kVK_ANSI_Q:  // 关闭应用
//                     if (onlyCommand)
//                         handler->SendRemoteKeyCombo("Alt+F4");
//                     // ConvertSpecialCombo(kVK_ANSI_Q, modifiers, kVK_F4);
//                     return NULL;

//                 case kVK_ANSI_R:  // 刷新
//                     if (onlyCommandShift) {
//                         // ConvertHotkey(kVK_F5, modifiers | kCGEventFlagMaskControl);
//                         handler->SendRemoteKeyCombo("Ctrl+F5");
//                     } else {
//                         // ConvertHotkey(kVK_F5, modifiers);
//                         if (onlyCommand)
//                             handler->SendRemoteKeyCombo("F5");
//                         else
//                         {
//                           return event;
//                         }
//                     }
//                     return NULL;

//                 // case kVK_Space:  // 切换输入法
//                 //     handler->SendRemoteKeyCombo("Ctrl+Space");
//                 //     // ConvertHotkey(kVK_Space, modifiers);
//                 //     return NULL;

//                 case kVK_Escape:  // 任务管理器
//                     if (true) {
//                         handler->SendRemoteKeyCombo("Ctrl+Shift+Esc");
//                         // simulateCtrlShiftEsc();
//                         return NULL;
//                     }
//                     break;

//                 default:
//                     break;
//             }
//         }
//     }
//     return event;
// }







// eventTap 必须在 eventCallback 之前声明，因为回调中需要重新启用被禁用的 tap
static CFMachPortRef eventTap = NULL;

static CGEventRef eventCallback(CGEventTapProxy proxy,
                                CGEventType type,
                                CGEventRef event,
                                void *refcon)
{
    // 系统休眠后 CGEventTap 会被标记为 DisabledByTimeout，需要重新启用
    if (type == kCGEventTapDisabledByTimeout) {
        CGEventTapEnable(eventTap, true);
        return event;
    }

    if (type != kCGEventKeyDown) {
        return event;
    }

    CGKeyCode    keyCode = (CGKeyCode)CGEventGetIntegerValueField(event, kCGKeyboardEventKeycode);
    CGEventFlags flags   = CGEventGetFlags(event);

    bool onlyCommand = (flags & kCGEventFlagMaskCommand) &&
                       !(flags & (kCGEventFlagMaskShift |
                                  kCGEventFlagMaskAlternate |
                                  kCGEventFlagMaskControl));

    bool onlyCommandShift = (flags & kCGEventFlagMaskCommand) &&
                            (flags & kCGEventFlagMaskShift) &&
                            !(flags & (kCGEventFlagMaskAlternate |
                                       kCGEventFlagMaskControl));


    // 新增：Command + Option (不含 Shift / Control)
    bool onlyCommandOption = (flags & kCGEventFlagMaskCommand) &&
                             (flags & kCGEventFlagMaskAlternate) &&
                             !(flags & (kCGEventFlagMaskShift |
                                        kCGEventFlagMaskControl));


    // 判断是否拦截
    if (!ShouldInterceptHotkey()) {
        return event;
    }

    // 安全取出 SdlInputHandler 指针，防止 session 已销毁但 eventTap 仍在。
    SdlInputHandler* handler = staticvalue::static_m_InputHandler;
    if (!handler) {
        return event;
    }

    if(keyCode==kVK_F11)
    {
      handler->SendRemoteKeyCombo("F11");
      return NULL;
    }




    // Command 未按下直接放行
    if (!(flags & kCGEventFlagMaskCommand)) {
        return event;
    }

    // Shift + Command + C/V 不拦截
    if ((flags & kCGEventFlagMaskShift) &&
        (keyCode == kVK_ANSI_C || keyCode == kVK_ANSI_V)) {
        return event;
    }



    switch (keyCode) {
        case kVK_ANSI_A:
            if (onlyCommand)
                handler->SendRemoteKeyCombo("Ctrl+A");
            else
                return event;
            return NULL;

        case kVK_ANSI_C:
            if (onlyCommand)
                handler->SendRemoteKeyCombo("Ctrl+C");
            else
                return event;
            return NULL;

        case kVK_ANSI_V:
            if (onlyCommand)
                handler->SendRemoteKeyCombo("Ctrl+V");
            else
                return event;
            return NULL;

        case kVK_ANSI_X:
            if (onlyCommand)
                handler->SendRemoteKeyCombo("Ctrl+X");
            else
                return event;
            return NULL;

        case kVK_ANSI_I:
            if (onlyCommand)
                handler->SendRemoteKeyCombo("Ctrl+I");
            else
                return event;
            return NULL;

        case kVK_ANSI_Y:
            if (onlyCommand)
                handler->SendRemoteKeyCombo("Ctrl+H");
            else
                return event;
            return NULL;

        case kVK_ANSI_Slash:
        case kVK_ANSI_KeypadDivide:
            if (onlyCommand)
                handler->SendRemoteKeyCombo("Ctrl+Slash");
            else
                return event;
            return NULL;

        case kVK_ANSI_Z:
            if (onlyCommandShift) {
                handler->SendRemoteKeyCombo("Ctrl+Y");
                return NULL;
            } else if (onlyCommand) {
                handler->SendRemoteKeyCombo("Ctrl+Z");
                return NULL;
            } else {
                return event;
            }

        case kVK_ANSI_N:
            if (onlyCommand)
                handler->SendRemoteKeyCombo("Ctrl+N");
            else
                return event;
            return NULL;

        case kVK_ANSI_O:
            if (onlyCommand)
                handler->SendRemoteKeyCombo("Ctrl+O");
            else
                return event;
            return NULL;

        case kVK_ANSI_S:
            if (onlyCommand)
                handler->SendRemoteKeyCombo("Ctrl+S");
            else
                return event;
            return NULL;

        case kVK_ANSI_P:
            if (onlyCommand)
                handler->SendRemoteKeyCombo("Ctrl+P");
            else
                return event;
            return NULL;

        case kVK_ANSI_W:
            if (onlyCommand)
                handler->SendRemoteKeyCombo("Ctrl+W");
            else
                return event;
            return NULL;

        case kVK_ANSI_F:
            if (onlyCommand)
                handler->SendRemoteKeyCombo("Ctrl+F");
            else
                return event;
            return NULL;

        case kVK_ANSI_Q:
            if (onlyCommand)
                handler->SendRemoteKeyCombo("Alt+F4");
            else
                return event;
            return NULL;

        case kVK_ANSI_R:
            if (onlyCommandShift) {
                handler->SendRemoteKeyCombo("Ctrl+F5");
                return NULL;
            } else if (onlyCommand) {
                handler->SendRemoteKeyCombo("F5");
                return NULL;
            } else {
                return event;
            }

        case kVK_Escape:   // 只在 Command + Shift + Esc 时拦截
            if (onlyCommandOption) {
                handler->SendRemoteKeyCombo("Ctrl+Shift+Esc");
                return NULL;
            } else {
                return event;
            }

        default:
            return event;
    }
}



/**
 * 开始拦截快捷键
 */
void keyblocker::startBlocking() {
    if (eventTap) return;

    eventTap = CGEventTapCreate(
        kCGSessionEventTap,
        kCGHeadInsertEventTap,
        kCGEventTapOptionDefault,
        CGEventMaskBit(kCGEventKeyDown),
        eventCallback,
        NULL
    );

    if (!eventTap) {
        NSLog(@"Failed to create event tap! Check Accessibility permissions.");
        return;
    }

    CFRunLoopSourceRef runLoopSource = CFMachPortCreateRunLoopSource(NULL, eventTap, 0);
    CFRunLoopAddSource(CFRunLoopGetCurrent(), runLoopSource, kCFRunLoopCommonModes);
    CGEventTapEnable(eventTap, true);
    CFRelease(runLoopSource);

    // 注册系统唤醒通知，重新启用可能被休眠禁用的 eventTap
    [[[NSWorkspace sharedWorkspace] notificationCenter]
        addObserverForName:NSWorkspaceDidWakeNotification
        object:nil
        queue:[NSOperationQueue mainQueue]
        usingBlock:^(NSNotification *note) {
            if (eventTap) {
                CGEventTapEnable(eventTap, true);
            }

            // 唤醒后也通知 SdlInputHandler 恢复鼠标捕获和键盘 grab，
            // 不依赖窗口焦点事件（休眠后可能不触发 FOCUS_GAINED）。
            SdlInputHandler* inputHandler = staticvalue::static_m_InputHandler;
            if (inputHandler) {
                inputHandler->restoreCaptureAfterWake();
            }
        }];
}

/**
 * 停止拦截快捷键
 */
void keyblocker::stopBlocking() {
    if (eventTap) {
        CGEventTapEnable(eventTap, false);
        CFRelease(eventTap);
        eventTap = NULL;
    }
}
