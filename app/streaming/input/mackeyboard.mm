#include "mackeyboard.h"
#include <ApplicationServices/ApplicationServices.h>
#include <unistd.h>  // for usleep

#import <Carbon/Carbon.h>
#import <ApplicationServices/ApplicationServices.h>


mackeyboard::mackeyboard() {}
void sendKey(CGKeyCode keyCode, bool keyDown)
{
    CGEventRef event = CGEventCreateKeyboardEvent(NULL, keyCode, keyDown);
    CGEventPost(kCGHIDEventTap, event);
    CFRelease(event);
}

void mackeyboard::sendCtrlLeft()
{
// 模拟按下和释放
    sendKey(kVK_LeftArrow, true);  // 按下左箭头
    sendKey(kVK_LeftArrow, false); // 松开左箭头
}

void mackeyboard::sendCtrlRight()
{
// 模拟按下和释放
   sendKey(kVK_RightArrow, true);  // 按下左箭头
   sendKey(kVK_RightArrow, false); // 松开左箭头
}
void mackeyboard::sendShiftAltV()
{
    CGKeyCode vKeyCode = kVK_ANSI_V;
    sendKey(vKeyCode, true);
    sendKey(vKeyCode, false);
}
void mackeyboard::sendShiftAltC()
{
     CGKeyCode vKeyCode = kVK_ANSI_C;
     sendKey(vKeyCode, true);
     sendKey(vKeyCode, false);
}
void mackeyboard::sendCtrlC()
{
        // 按下 Ctrl
    CGEventRef ctrlDown = CGEventCreateKeyboardEvent(nullptr, kVK_Control, true);
    CGEventPost(kCGHIDEventTap, ctrlDown);
    CFRelease(ctrlDown);

        // 按下 C
        CGEventRef cDown = CGEventCreateKeyboardEvent(nullptr, kVK_ANSI_C, true);
        CGEventPost(kCGHIDEventTap, cDown);
        CFRelease(cDown);

        // 松开 C
        CGEventRef cUp = CGEventCreateKeyboardEvent(nullptr, kVK_ANSI_C, false);
        CGEventPost(kCGHIDEventTap, cUp);
        CFRelease(cUp);

        // 松开 Ctrl
        CGEventRef ctrlUp = CGEventCreateKeyboardEvent(nullptr, kVK_Control, false);
        CGEventPost(kCGHIDEventTap, ctrlUp);
        CFRelease(ctrlUp);
}

  // void sendCtrlC() {

  //   }

    // 模拟 Ctrl + 左/右箭头
    // leftArrow: true 表示左箭头，false 表示右箭头
void mackeyboard::sendCtrlArrow(bool leftArrow)
{
    CGEventSourceRef source = CGEventSourceCreate(kCGEventSourceStateHIDSystemState);
    if (!source) return;

    CGKeyCode ctrlKeyCode = 59;  // 左 Control
    CGKeyCode arrowKeyCode = leftArrow ? 0x7B : 0x7C;  // 左/右箭头键

    // // 按下 Control
    // CGEventRef ctrlDown = CGEventCreateKeyboardEvent(source, ctrlKeyCode, true);
    // CGEventSetFlags(ctrlDown, kCGEventFlagMaskControl);
    // CGEventPost(kCGHIDEventTap, ctrlDown);
    // usleep(10000);  // 10 ms 延迟

    // 按下箭头键
    CGEventRef arrowDown = CGEventCreateKeyboardEvent(source, arrowKeyCode, true);
    CGEventSetFlags(arrowDown, kCGEventFlagMaskControl);
    CGEventPost(kCGHIDEventTap, arrowDown);
    usleep(50000);  // 50 ms 延迟

    // 抬起箭头键
    CGEventRef arrowUp = CGEventCreateKeyboardEvent(source, arrowKeyCode, false);
    CGEventSetFlags(arrowUp, kCGEventFlagMaskControl);
    CGEventPost(kCGHIDEventTap, arrowUp);
    usleep(10000);  // 10 ms 延迟

    // // 抬起 Control
    // CGEventRef ctrlUp = CGEventCreateKeyboardEvent(source, ctrlKeyCode, false);
    // CGEventPost(kCGHIDEventTap, ctrlUp);
    // usleep(10000);  // 10 ms 延迟

    // 释放资源
    // CFRelease(ctrlDown);
    CFRelease(arrowDown);
    CFRelease(arrowUp);
    // CFRelease(ctrlUp);
    CFRelease(source);
}

void mackeyboard::simulateCtrlShiftEsc()
 {

    CGEventSourceRef source = CGEventSourceCreate(kCGEventSourceStateHIDSystemState);

    // 按下 Control
    CGEventRef ctrlDown = CGEventCreateKeyboardEvent(source, (CGKeyCode)59, true); // Control
    CGEventSetFlags(ctrlDown, kCGEventFlagMaskControl);
    CGEventPost(kCGHIDEventTap, ctrlDown);
    usleep(10000); // 10 ms

    // 按下 Shift
    CGEventRef shiftDown = CGEventCreateKeyboardEvent(source, (CGKeyCode)56, true); // Shift
    CGEventSetFlags(shiftDown, kCGEventFlagMaskControl | kCGEventFlagMaskShift);
    CGEventPost(kCGHIDEventTap, shiftDown);
    usleep(10000); // 10 ms

    // 按下 Escape
    CGEventRef escDown = CGEventCreateKeyboardEvent(source, (CGKeyCode)53, true); // Escape
    CGEventSetFlags(escDown, kCGEventFlagMaskControl | kCGEventFlagMaskShift);
    CGEventPost(kCGHIDEventTap, escDown);
    usleep(50000); // 50 ms

    // 抬起 Escape
    CGEventRef escUp = CGEventCreateKeyboardEvent(source, (CGKeyCode)53, false);
    CGEventSetFlags(escUp, kCGEventFlagMaskControl | kCGEventFlagMaskShift);
    CGEventPost(kCGHIDEventTap, escUp);
    usleep(10000); // 10 ms

    // 抬起 Shift
    CGEventRef shiftUp = CGEventCreateKeyboardEvent(source, (CGKeyCode)56, false);
    CGEventSetFlags(shiftUp, kCGEventFlagMaskControl);
    CGEventPost(kCGHIDEventTap, shiftUp);
    usleep(10000); // 10 ms

    // 抬起 Control
    CGEventRef ctrlUp = CGEventCreateKeyboardEvent(source, (CGKeyCode)59, false);
    CGEventPost(kCGHIDEventTap, ctrlUp);
    usleep(10000); // 10 ms

    // 清理
    CFRelease(ctrlDown);
    CFRelease(shiftDown);
    CFRelease(escDown);
    CFRelease(escUp);
    CFRelease(shiftUp);
    CFRelease(ctrlUp);
    CFRelease(source);
}


// 快捷键转换核心函数（Command → Control）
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

    // 发送 Control 按下（如果需要）
    if (newModifiers & kCGEventFlagMaskControl) {
        CGEventRef ctrlDown = CGEventCreateKeyboardEvent(source, kVK_Control, true);
        if (ctrlDown) {
            CGEventPost(kCGHIDEventTap, ctrlDown);
            usleep(10000);  // 10ms 延迟
            CFRelease(ctrlDown);
        }
    }

    // 发送目标键按下
    CGEventRef keyDown = CGEventCreateKeyboardEvent(source, keyCode, true);
    if (keyDown) {
        CGEventSetFlags(keyDown, newModifiers);
        CGEventPost(kCGHIDEventTap, keyDown);
        usleep(20000);  // 20ms 按住时间
        CFRelease(keyDown);
    }

    // 发送目标键释放
    CGEventRef keyUp = CGEventCreateKeyboardEvent(source, keyCode, false);
    if (keyUp) {
        CGEventPost(kCGHIDEventTap, keyUp);
        usleep(10000);  // 10ms 延迟
        CFRelease(keyUp);
    }

    // 发送 Control 释放（如果需要）
    if (newModifiers & kCGEventFlagMaskControl) {
        CGEventRef ctrlUp = CGEventCreateKeyboardEvent(source, kVK_Control, false);
        if (ctrlUp) {
            CGEventPost(kCGHIDEventTap, ctrlUp);
            usleep(10000);  // 10ms 延迟
            CFRelease(ctrlUp);
        }
    }

    CFRelease(source);
}
