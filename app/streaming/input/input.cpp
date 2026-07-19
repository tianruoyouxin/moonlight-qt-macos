#include <Limelight.h>
#include "SDL_compat.h"
#include "streaming/session.h"
#include "settings/mappingmanager.h"
#include "path.h"
#include "utils.h"
#include "streaming/input/staticvalue.h"

#include <QtGlobal>
#include <QDir>
#include <QGuiApplication>

SdlInputHandler::SdlInputHandler(StreamingPreferences& prefs, int streamWidth, int streamHeight)
    : m_MultiController(prefs.multiController),
    m_GamepadMouse(prefs.gamepadMouse),
    m_SwapMouseButtons(prefs.swapMouseButtons),
    m_SwapWinAltKeys(prefs.swapWinAltKeys),
    m_ReverseScrollDirection(prefs.reverseScrollDirection),
    m_SwapFaceButtons(prefs.swapFaceButtons),
    m_MouseWasInVideoRegion(false),
    m_PendingMouseButtonsAllUpOnVideoRegionLeave(false),
    m_PointerRegionLockActive(false),
    m_PointerRegionLockToggledByUser(false),
    m_FakeCaptureActive(false),
    m_CaptureSystemKeysMode(prefs.captureSysKeysMode),
    m_MouseCursorCapturedVisibilityState(prefs.showLocalCursor ? SDL_ENABLE : SDL_DISABLE),
    m_LongPressTimer(0),
    m_StreamWidth(streamWidth),
    m_StreamHeight(streamHeight),
    m_AbsoluteMouseMode(prefs.absoluteMouseMode),
    m_AbsoluteTouchMode(prefs.absoluteTouchMode),
    m_DisabledTouchFeedback(false),
    m_LeftButtonReleaseTimer(0),
    m_RightButtonReleaseTimer(0),
    m_DragTimer(0),
    m_DragButton(0),
    m_NumFingersDown(0)
{
    // System keys are always captured when running without a DE
    if (!WMUtils::isRunningDesktopEnvironment()) {
        m_CaptureSystemKeysMode = StreamingPreferences::CSK_ALWAYS;
    }

    // Allow gamepad input when the app doesn't have focus if requested
    SDL_SetHint(SDL_HINT_JOYSTICK_ALLOW_BACKGROUND_EVENTS, prefs.backgroundGamepad ? "1" : "0");

#if !SDL_VERSION_ATLEAST(2, 0, 15)
    // For older versions of SDL (2.0.14 and earlier), use SDL_HINT_GRAB_KEYBOARD
    SDL_SetHintWithPriority(SDL_HINT_GRAB_KEYBOARD,
                            m_CaptureSystemKeysMode != StreamingPreferences::CSK_OFF ? "1" : "0",
                            SDL_HINT_OVERRIDE);
#endif

    // Opt-out of SDL's built-in Alt+Tab handling while keyboard grab is enabled
    SDL_SetHint(SDL_HINT_ALLOW_ALT_TAB_WHILE_GRABBED, "0");

    // Allow clicks to pass through to us when focusing the window. If we're in
    // absolute mouse mode, this will avoid the user having to click twice to
    // trigger a click on the host if the Moonlight window is not focused. In
    // relative mode, the click event will trigger the mouse to be recaptured.
    SDL_SetHint(SDL_HINT_MOUSE_FOCUS_CLICKTHROUGH, "1");

    // Enabling extended input reports allows rumble to function on Bluetooth PS4/PS5
    // controllers, but breaks DirectInput applications. We will enable it because
    // it's likely that working rumble is what the user is expecting. If they don't
    // want this behavior, they can override it with the environment variable.
    SDL_SetHint(SDL_HINT_JOYSTICK_HIDAPI_PS4_RUMBLE, "1");
    SDL_SetHint(SDL_HINT_JOYSTICK_HIDAPI_PS5_RUMBLE, "1");

    // Populate special key combo configuration
    m_SpecialKeyCombos[KeyComboQuit].keyCombo = KeyComboQuit;
    m_SpecialKeyCombos[KeyComboQuit].keyCode = SDLK_q;
    m_SpecialKeyCombos[KeyComboQuit].scanCode = SDL_SCANCODE_Q;
    m_SpecialKeyCombos[KeyComboQuit].enabled = true;

    m_SpecialKeyCombos[KeyComboUngrabInput].keyCombo = KeyComboUngrabInput;
    m_SpecialKeyCombos[KeyComboUngrabInput].keyCode = SDLK_z;
    m_SpecialKeyCombos[KeyComboUngrabInput].scanCode = SDL_SCANCODE_Z;
    m_SpecialKeyCombos[KeyComboUngrabInput].enabled = QGuiApplication::platformName() != "eglfs";

    m_SpecialKeyCombos[KeyComboToggleFullScreen].keyCombo = KeyComboToggleFullScreen;
    m_SpecialKeyCombos[KeyComboToggleFullScreen].keyCode = SDLK_x;
    m_SpecialKeyCombos[KeyComboToggleFullScreen].scanCode = SDL_SCANCODE_X;
    m_SpecialKeyCombos[KeyComboToggleFullScreen].enabled = QGuiApplication::platformName() != "eglfs";

    m_SpecialKeyCombos[KeyComboToggleStatsOverlay].keyCombo = KeyComboToggleStatsOverlay;
    m_SpecialKeyCombos[KeyComboToggleStatsOverlay].keyCode = SDLK_s;
    m_SpecialKeyCombos[KeyComboToggleStatsOverlay].scanCode = SDL_SCANCODE_S;
    m_SpecialKeyCombos[KeyComboToggleStatsOverlay].enabled = true;

    m_SpecialKeyCombos[KeyComboToggleMouseMode].keyCombo = KeyComboToggleMouseMode;
    m_SpecialKeyCombos[KeyComboToggleMouseMode].keyCode = SDLK_m;
    m_SpecialKeyCombos[KeyComboToggleMouseMode].scanCode = SDL_SCANCODE_M;
    m_SpecialKeyCombos[KeyComboToggleMouseMode].enabled = true;

    m_SpecialKeyCombos[KeyComboToggleCursorHide].keyCombo = KeyComboToggleCursorHide;
    m_SpecialKeyCombos[KeyComboToggleCursorHide].keyCode = SDLK_c;
    m_SpecialKeyCombos[KeyComboToggleCursorHide].scanCode = SDL_SCANCODE_C;
    m_SpecialKeyCombos[KeyComboToggleCursorHide].enabled = true;

    m_SpecialKeyCombos[KeyComboToggleMinimize].keyCombo = KeyComboToggleMinimize;
    m_SpecialKeyCombos[KeyComboToggleMinimize].keyCode = SDLK_d;
    m_SpecialKeyCombos[KeyComboToggleMinimize].scanCode = SDL_SCANCODE_D;
    m_SpecialKeyCombos[KeyComboToggleMinimize].enabled = QGuiApplication::platformName() != "eglfs";

    m_SpecialKeyCombos[KeyComboPasteText].keyCombo = KeyComboPasteText;
    m_SpecialKeyCombos[KeyComboPasteText].keyCode = SDLK_v;
    m_SpecialKeyCombos[KeyComboPasteText].scanCode = SDL_SCANCODE_V;
    m_SpecialKeyCombos[KeyComboPasteText].enabled = true;

    m_SpecialKeyCombos[KeyComboTogglePointerRegionLock].keyCombo = KeyComboTogglePointerRegionLock;
    m_SpecialKeyCombos[KeyComboTogglePointerRegionLock].keyCode = SDLK_l;
    m_SpecialKeyCombos[KeyComboTogglePointerRegionLock].scanCode = SDL_SCANCODE_L;
    m_SpecialKeyCombos[KeyComboTogglePointerRegionLock].enabled = true;

    m_SpecialKeyCombos[KeyComboQuitAndExit].keyCombo = KeyComboQuitAndExit;
    m_SpecialKeyCombos[KeyComboQuitAndExit].keyCode = SDLK_e;
    m_SpecialKeyCombos[KeyComboQuitAndExit].scanCode = SDL_SCANCODE_E;
    m_SpecialKeyCombos[KeyComboQuitAndExit].enabled = true;

    m_OldIgnoreDevices = SDL_GetHint(SDL_HINT_GAMECONTROLLER_IGNORE_DEVICES);
    m_OldIgnoreDevicesExcept = SDL_GetHint(SDL_HINT_GAMECONTROLLER_IGNORE_DEVICES_EXCEPT);

    QString streamIgnoreDevices = qgetenv("STREAM_GAMECONTROLLER_IGNORE_DEVICES");
    QString streamIgnoreDevicesExcept = qgetenv("STREAM_GAMECONTROLLER_IGNORE_DEVICES_EXCEPT");

    if (!streamIgnoreDevices.isEmpty() && !streamIgnoreDevices.endsWith(',')) {
        streamIgnoreDevices += ',';
    }
    streamIgnoreDevices += m_OldIgnoreDevices;

    // STREAM_IGNORE_DEVICE_GUIDS allows to specify additional devices to be ignored when starting
    // the stream in case the scope of STREAM_GAMECONTROLLER_IGNORE_DEVICES is too broad. One such
    // case is "Steam Virtual Gamepad" where everything is under the same VID/PID, but different GUIDs.
    // Multiple GUIDs can be provided, but need to be separated by commas:
    //
    //     <GUID>,<GUID>,<GUID>,...
    //
    QString streamIgnoreDeviceGuids = qgetenv("STREAM_IGNORE_DEVICE_GUIDS");
#if QT_VERSION >= QT_VERSION_CHECK(5, 14, 0)
    m_IgnoreDeviceGuids = streamIgnoreDeviceGuids.split(',', Qt::SkipEmptyParts);
#else
    m_IgnoreDeviceGuids = streamIgnoreDeviceGuids.split(',', QString::SkipEmptyParts);
#endif

    // For SDL_HINT_GAMECONTROLLER_IGNORE_DEVICES, we use the union of SDL_GAMECONTROLLER_IGNORE_DEVICES
    // and STREAM_GAMECONTROLLER_IGNORE_DEVICES while streaming. STREAM_GAMECONTROLLER_IGNORE_DEVICES_EXCEPT
    // overrides SDL_GAMECONTROLLER_IGNORE_DEVICES_EXCEPT while streaming.
    SDL_SetHint(SDL_HINT_GAMECONTROLLER_IGNORE_DEVICES, streamIgnoreDevices.toUtf8());
    SDL_SetHint(SDL_HINT_GAMECONTROLLER_IGNORE_DEVICES_EXCEPT, streamIgnoreDevicesExcept.toUtf8());

    // We must initialize joystick explicitly before gamecontroller in order
    // to ensure we receive gamecontroller attach events for gamepads where
    // SDL doesn't have a built-in mapping. By starting joystick first, we
    // can allow mapping manager to update the mappings before GC attach
    // events are generated.
    SDL_assert(!SDL_WasInit(SDL_INIT_JOYSTICK));
    if (SDL_InitSubSystem(SDL_INIT_JOYSTICK) != 0) {
        SDL_LogError(SDL_LOG_CATEGORY_APPLICATION,
                     "SDL_InitSubSystem(SDL_INIT_JOYSTICK) failed: %s",
                     SDL_GetError());
    }

    MappingManager mappingManager;
    mappingManager.applyMappings();

    // Flush gamepad arrival and departure events which may be queued before
    // starting the gamecontroller subsystem again. This prevents us from
    // receiving duplicate arrival and departure events for the same gamepad.
    SDL_FlushEvent(SDL_CONTROLLERDEVICEADDED);
    SDL_FlushEvent(SDL_CONTROLLERDEVICEREMOVED);

    // We need to reinit this each time, since you only get
    // an initial set of gamepad arrival events once per init.
    SDL_assert(!SDL_WasInit(SDL_INIT_GAMECONTROLLER));
    if (SDL_InitSubSystem(SDL_INIT_GAMECONTROLLER) != 0) {
        SDL_LogError(SDL_LOG_CATEGORY_APPLICATION,
                     "SDL_InitSubSystem(SDL_INIT_GAMECONTROLLER) failed: %s",
                     SDL_GetError());
    }

#if !SDL_VERSION_ATLEAST(2, 0, 9)
    SDL_assert(!SDL_WasInit(SDL_INIT_HAPTIC));
    if (SDL_InitSubSystem(SDL_INIT_HAPTIC) != 0) {
        SDL_LogError(SDL_LOG_CATEGORY_APPLICATION,
                     "SDL_InitSubSystem(SDL_INIT_HAPTIC) failed: %s",
                     SDL_GetError());
    }
#endif

    // Initialize the gamepad mask with currently attached gamepads to avoid
    // causing gamepads to unexpectedly disappear and reappear on the host
    // during stream startup as we detect currently attached gamepads one at a time.
    m_GamepadMask = getAttachedGamepadMask();

    SDL_zero(m_GamepadState);
    SDL_zero(m_LastTouchDownEvent);
    SDL_zero(m_LastTouchUpEvent);
    SDL_zero(m_TouchDownEvent);
}

SdlInputHandler::~SdlInputHandler()
{
    for (int i = 0; i < MAX_GAMEPADS; i++) {
        if (m_GamepadState[i].mouseEmulationTimer != 0) {
            Session::get()->notifyMouseEmulationMode(false);
            SDL_RemoveTimer(m_GamepadState[i].mouseEmulationTimer);
        }
#if !SDL_VERSION_ATLEAST(2, 0, 9)
        if (m_GamepadState[i].haptic != nullptr) {
            SDL_HapticClose(m_GamepadState[i].haptic);
        }
#endif
        if (m_GamepadState[i].controller != nullptr) {
            SDL_GameControllerClose(m_GamepadState[i].controller);
        }
    }

    SDL_RemoveTimer(m_LongPressTimer);
    SDL_RemoveTimer(m_LeftButtonReleaseTimer);
    SDL_RemoveTimer(m_RightButtonReleaseTimer);
    SDL_RemoveTimer(m_DragTimer);

#if !SDL_VERSION_ATLEAST(2, 0, 9)
    SDL_QuitSubSystem(SDL_INIT_HAPTIC);
    SDL_assert(!SDL_WasInit(SDL_INIT_HAPTIC));
#endif

    SDL_QuitSubSystem(SDL_INIT_GAMECONTROLLER);
    SDL_assert(!SDL_WasInit(SDL_INIT_GAMECONTROLLER));

    SDL_QuitSubSystem(SDL_INIT_JOYSTICK);
    SDL_assert(!SDL_WasInit(SDL_INIT_JOYSTICK));

    // Return background event handling to off
    SDL_SetHint(SDL_HINT_JOYSTICK_ALLOW_BACKGROUND_EVENTS, "0");

    // Restore the ignored devices
    SDL_SetHint(SDL_HINT_GAMECONTROLLER_IGNORE_DEVICES, m_OldIgnoreDevices.toUtf8());
    SDL_SetHint(SDL_HINT_GAMECONTROLLER_IGNORE_DEVICES_EXCEPT, m_OldIgnoreDevicesExcept.toUtf8());

    // 重置全局指针，防止 keyblocker 的 eventTap 访问已释放对象
    if (staticvalue::static_m_InputHandler == this) {
        staticvalue::static_m_InputHandler = nullptr;
    }

#ifdef STEAM_LINK
    // Hide SDL's cursor on Steam Link after quitting the stream.
    // FIXME: We should also do this for other situations where SDL
    // and Qt will draw their own mouse cursors like KMSDRM or RPi
    // video backends.
    SDL_ShowCursor(SDL_DISABLE);
#endif
}

void SdlInputHandler::setWindow(SDL_Window *window)
{
    m_Window = window;
    this->installEventFilter();  // 这行就是调用 SDL_SetEventFilter，安装过滤器

}

void SdlInputHandler::raiseAllKeys()
{
    if (m_KeysDown.isEmpty()) {
        return;
    }

    SDL_LogInfo(SDL_LOG_CATEGORY_APPLICATION,
                "Raising %d keys",
                (int)m_KeysDown.count());

    for (auto keyDown : m_KeysDown) {
        LiSendKeyboardEvent(keyDown, KEY_ACTION_UP, 0);
    }

    m_KeysDown.clear();
}

void SdlInputHandler::notifyMouseLeave()
{
    // SDL on Windows doesn't send the mouse button up until the mouse re-enters the window
    // after leaving it. This breaks some of the Aero snap gestures, so we'll capture it to
    // allow us to receive the mouse button up events later.
    //
    // On macOS and X11, capturing the mouse allows us to receive mouse motion outside the
    // window (button up already worked without capture).
    if (m_AbsoluteMouseMode && isCaptureActive()) {
        // NB: Not using SDL_GetGlobalMouseState() because we want our state not the system's
        Uint32 mouseState = SDL_GetMouseState(nullptr, nullptr);
        for (Uint32 button = SDL_BUTTON_LEFT; button <= SDL_BUTTON_X2; button++) {
            if (mouseState & SDL_BUTTON(button)) {
                SDL_CaptureMouse(SDL_TRUE);
                break;
            }
        }
    }
}

void SdlInputHandler::notifyFocusLost()
{
    // Release mouse cursor when another window is activated (e.g. by using ALT+TAB).
    // This lets user to interact with our window's title bar and with the buttons in it.
    // Doing this while the window is full-screen breaks the transition out of FS
    // (desktop and exclusive), so we must check for that before releasing mouse capture.
    if (!(SDL_GetWindowFlags(m_Window) & SDL_WINDOW_FULLSCREEN) && !m_AbsoluteMouseMode) {
        setCaptureActive(false);
    }

    // Raise all keys that are currently pressed. If we don't do this, certain keys
    // used in shortcuts that cause focus loss (such as Alt+Tab) may get stuck down.
    raiseAllKeys();

    // Re-enable text input when window loses focus
    SDL_StartTextInput();
}

void SdlInputHandler::notifyFocusGained()
{
    // Disable text input when window gains focus to prevent IME popup interference
    SDL_StopTextInput();

#ifdef Q_OS_DARWIN
    // macOS 上窗口重新聚焦时，SDL 的相对鼠标模式可能已退化（增量值极小/频率低）
    // 但 SDL_GetRelativeMouseMode() 仍返回 true，导致 isCaptureActive() 误判为正常。
    // 通过强制 toggle 让 SDL 完全重新初始化相对鼠标模式来修复。
    //
    // toggle 条件与 notifyFocusLost() 关闭捕获的条件对称：
    // 非全屏 + 非绝对模式时 focus lost 会关闭捕获，focus gained 时重新初始化。
    if (!(SDL_GetWindowFlags(m_Window) & SDL_WINDOW_FULLSCREEN) && !m_AbsoluteMouseMode) {
        // 先关闭再重新激活，迫使 SDL 重新初始化 CG 相对鼠标模式
        setCaptureActive(false);
        setCaptureActive(true);
    }

    // 键盘 grab 的恢复受 CaptureSystemKeysMode 控制（独立于鼠标捕获）
    if (m_CaptureSystemKeysMode != StreamingPreferences::CSK_OFF) {
        updateKeyboardGrabState();
    }
#endif
}

#ifdef Q_OS_DARWIN
void SdlInputHandler::restoreCaptureAfterWake()
{
    // 从睡眠唤醒后，显式恢复鼠标捕获和键盘拦截，
    // 不依赖窗口焦点事件（notifyFocusGained 可能不触发）。
    //
    // 即使 SDL_GetRelativeMouseMode() 返回 true（认为相对模式仍然活跃），
    // 实际鼠标增量值可能已经退化。强制 toggle 来重新初始化。
    if (!m_AbsoluteMouseMode) {
        // 强制 toggle 以重新初始化 SDL 相对鼠标模式
        setCaptureActive(false);
        setCaptureActive(true);
    }

    if (m_CaptureSystemKeysMode != StreamingPreferences::CSK_OFF) {
        updateKeyboardGrabState();
    }
}
#endif

bool SdlInputHandler::isCaptureActive()
{
    if (SDL_GetRelativeMouseMode()) {
        return true;
    }

    // Some platforms don't support SDL_SetRelativeMouseMode
    return m_FakeCaptureActive;
}

void SdlInputHandler::updateKeyboardGrabState()
{
    if (m_CaptureSystemKeysMode == StreamingPreferences::CSK_OFF) {
        return;
    }

    bool shouldGrab = isCaptureActive();
    Uint32 windowFlags = SDL_GetWindowFlags(m_Window);
    if (m_CaptureSystemKeysMode == StreamingPreferences::CSK_FULLSCREEN &&
        !(windowFlags & SDL_WINDOW_FULLSCREEN)) {
        // Ungrab if it's fullscreen only and we left fullscreen
        shouldGrab = false;
    }

    // Don't close the window on Alt+F4 when keyboard grab is enabled
    SDL_SetHint(SDL_HINT_WINDOWS_NO_CLOSE_ON_ALT_F4, shouldGrab ? "1" : "0");

#if SDL_VERSION_ATLEAST(2, 0, 15)
    // On SDL 2.0.15+, we can get keyboard-only grab on Win32, X11, and Wayland.
    // SDL 2.0.18 adds keyboard grab on macOS (if built with non-AppStore APIs).
    SDL_SetWindowKeyboardGrab(m_Window, shouldGrab ? SDL_TRUE : SDL_FALSE);
#endif
}

bool SdlInputHandler::isSystemKeyCaptureActive()
{
    if (m_CaptureSystemKeysMode == StreamingPreferences::CSK_OFF) {
        return false;
    }

    if (m_Window == nullptr) {
        return false;
    }

    Uint32 windowFlags = SDL_GetWindowFlags(m_Window);
    if (!(windowFlags & SDL_WINDOW_INPUT_FOCUS)
#if SDL_VERSION_ATLEAST(2, 0, 15)
        || !(windowFlags & SDL_WINDOW_KEYBOARD_GRABBED)
#else
        || !(windowFlags & SDL_WINDOW_INPUT_GRABBED)
#endif
        )
    {
        return false;
    }

    if (m_CaptureSystemKeysMode == StreamingPreferences::CSK_FULLSCREEN &&
        !(windowFlags & SDL_WINDOW_FULLSCREEN)) {
        return false;
    }

    return true;
}

void SdlInputHandler::setCaptureActive(bool active)
{
    // active=false;
    if (active) {
        // If we're in relative mode, try to activate SDL's relative mouse mode
        if (m_AbsoluteMouseMode || SDL_SetRelativeMouseMode(SDL_TRUE) < 0) {
            // Relative mouse mode didn't work or was disabled, so we'll just hide the cursor
            SDL_ShowCursor(m_MouseCursorCapturedVisibilityState);
            m_FakeCaptureActive = true;
        }

        // Synchronize the client and host cursor when activating absolute capture
        if (m_AbsoluteMouseMode) {
            int mouseX, mouseY;
            int windowX, windowY;

            // We have to use SDL_GetGlobalMouseState() because macOS may not reflect
            // the new position of the mouse when outside the window.
            SDL_GetGlobalMouseState(&mouseX, &mouseY);

            // Convert global mouse state to window-relative
            SDL_GetWindowPosition(m_Window, &windowX, &windowY);
            mouseX -= windowX;
            mouseY -= windowY;

            if (isMouseInVideoRegion(mouseX, mouseY)) {
                // Synthesize a mouse event to synchronize the cursor
                SDL_MouseMotionEvent motionEvent = {};
                motionEvent.type = SDL_MOUSEMOTION;
                motionEvent.timestamp = SDL_GetTicks();
                motionEvent.windowID = SDL_GetWindowID(m_Window);
                motionEvent.x = mouseX;
                motionEvent.y = mouseY;
                handleMouseMotionEvent(&motionEvent);
            }
        }
    }
    else {
        if (m_FakeCaptureActive) {
            // Display the cursor again
            SDL_ShowCursor(SDL_ENABLE);
            m_FakeCaptureActive = false;
        }
        else {
            SDL_SetRelativeMouseMode(SDL_FALSE);
        }
    }

    // Update mouse pointer region constraints
    updatePointerRegionLock();

    // Now update the keyboard grab
    updateKeyboardGrabState();
}

void SdlInputHandler::handleTouchFingerEvent(SDL_TouchFingerEvent* event)
{
#if SDL_VERSION_ATLEAST(2, 0, 10)
    if (SDL_GetTouchDeviceType(event->touchId) != SDL_TOUCH_DEVICE_DIRECT) {
        // Ignore anything that isn't a touchscreen. We may get callbacks
        // for trackpads, but we want to handle those in the mouse path.
        return;
    }
#elif defined(Q_OS_DARWIN)
    // SDL2 sends touch events from trackpads by default on
    // macOS. This totally screws our actual mouse handling,
    // so we must explicitly ignore touch events on macOS
    // until SDL 2.0.10 where we have SDL_GetTouchDeviceType()
    // to tell them apart.
    return;
#endif

    if (m_AbsoluteTouchMode) {
        handleAbsoluteFingerEvent(event);
    }
    else {
        handleRelativeFingerEvent(event);
    }
}
#include "mackeyboard.h"


void SdlInputHandler::installEventFilter()
{
    SDL_SetEventFilter(SdlInputHandler::StaticEventFilter, this);
    if (m_Window) {
        SDL_SetWindowKeyboardGrab(m_Window, SDL_TRUE);
        m_GrabEnabled = true;
    }
}

int SdlInputHandler::StaticEventFilter(void* userdata, SDL_Event* event)
{
    SdlInputHandler* self = static_cast<SdlInputHandler*>(userdata);
    return self->EventFilter(event);
}
int SdlInputHandler::EventFilter(SDL_Event* event)
{
    // 1. 没有窗口就直接透传
    if (!m_Window)
        return 1;
    // 2. 只处理键盘事件，其他透传
    if (event->type != SDL_KEYDOWN && event->type != SDL_KEYUP)
        return 1;
    SDL_KeyboardEvent* keyEvent = &event->key;
    // 4. 检查组合键
    bool ctrlHeld = (keyEvent->keysym.mod & KMOD_CTRL) != 0;
    bool altHeld = (keyEvent->keysym.mod & KMOD_ALT) != 0;
    bool shiftHeld = (keyEvent->keysym.mod & KMOD_SHIFT) != 0;
    bool cmdHeld = (keyEvent->keysym.mod & KMOD_GUI) != 0; // Cmd key on macOS
    bool isArrow = (keyEvent->keysym.sym == SDLK_LEFT || keyEvent->keysym.sym == SDLK_RIGHT);
    if (event->type == SDL_KEYDOWN)
    {
        if (ctrlHeld && isArrow)
        {
            if(keyEvent->keysym.sym == SDLK_LEFT)
            {
                setCaptureActive(false);
                mackeyboard::sendCtrlLeft();
                return 0;

            }
            else if(keyEvent->keysym.sym == SDLK_RIGHT)
            {
                setCaptureActive(false);

                mackeyboard::sendCtrlRight();
                return 0;

            }
        }
        else if(shiftHeld&&cmdHeld)
        {
            if(keyEvent->keysym.sym == SDLK_v)
            {
                setCaptureActive(false);
                mackeyboard::sendShiftAltV();
                return 0;

            }
            else if(keyEvent->keysym.sym == SDLK_c)
            {
                setCaptureActive(false);
                mackeyboard::sendShiftAltC();
                return 0;

            }
        }
        else if(cmdHeld)
        {


            // bool ctrlHeld = (keyEvent->keysym.mod & KMOD_CTRL) != 0;
            // bool altHeld = (keyEvent->keysym.mod & KMOD_ALT) != 0;
            // bool shiftHeld = (keyEvent->keysym.mod & KMOD_SHIFT) != 0;
            // bool cmdHeld = (keyEvent->keysym.mod & KMOD_GUI) != 0; // Cmd key on macOS
            if(ctrlHeld||shiftHeld)
            {
                return 1;
            }
            if (
                // 字母 A-Z
                (keyEvent->keysym.sym >= SDLK_a && keyEvent->keysym.sym <= SDLK_z) ||
                // 数字 0-9
                (keyEvent->keysym.sym >= SDLK_0 && keyEvent->keysym.sym <= SDLK_9) ||
                // 功能键 F1-F12
                (keyEvent->keysym.sym >= SDLK_F1 && keyEvent->keysym.sym <= SDLK_F12) ||
                // 常见标点符号
                keyEvent->keysym.sym == SDLK_COMMA ||      // ,
                keyEvent->keysym.sym == SDLK_PERIOD ||     // .
                keyEvent->keysym.sym == SDLK_SLASH ||      // /
                keyEvent->keysym.sym == SDLK_SEMICOLON ||  // ;
                keyEvent->keysym.sym == SDLK_QUOTE ||      // '
                keyEvent->keysym.sym == SDLK_LEFTBRACKET || // [
                keyEvent->keysym.sym == SDLK_RIGHTBRACKET || // ]
                keyEvent->keysym.sym == SDLK_BACKSLASH ||
                keyEvent->keysym.sym == SDLK_MINUS ||       // -
                keyEvent->keysym.sym == SDLK_EQUALS ||      // =
                keyEvent->keysym.sym == SDLK_BACKQUOTE ||   // `
                // Enter（回车键）
                keyEvent->keysym.sym == SDLK_RETURN ||
                keyEvent->keysym.sym == SDLK_KP_ENTER ||   // 小键盘 Enter
                // 方向键（↑ ↓ ← →）
                keyEvent->keysym.sym == SDLK_UP ||
                keyEvent->keysym.sym == SDLK_DOWN ||
                keyEvent->keysym.sym == SDLK_LEFT ||
                keyEvent->keysym.sym == SDLK_RIGHT
                )
            {
                return 1; // 拦截所有按键
            }
            // if(keyEvent->keysym.sym == SDLK_v)
            // {
            //     return 0;
            // }
            // else if(keyEvent->keysym.sym == SDLK_c)
            // {
            //     return 0;
            // }
            // else if(keyEvent->keysym.sym == SDLK_a)
            // {
            //     return 0;
            // }
            return 0;

        }
    }
    if (event->type == SDL_KEYDOWN)
    {
        // if(cmdHeld)
        // {
        //     if(keyEvent->keysym.sym == SDLK_v)
        //     {
        //         // SDL_SetWindowKeyboardGrab(m_Window, SDL_FALSE);
        //         raiseAllKeys();
        //         SendCtrlKey(VK_V);
        //         return 0;
        //     }
        //     else if(keyEvent->keysym.sym == SDLK_c)
        //     {
        //         // SDL_SetWindowKeyboardGrab(m_Window, SDL_FALSE);
        //         raiseAllKeys();
        //         SendCtrlKey(VK_C);
        //         return 0;
        //     }
        //     else if(keyEvent->keysym.sym == SDLK_a)
        //     {
        //         // SDL_SetWindowKeyboardGrab(m_Window, SDL_FALSE);
        //         raiseAllKeys();
        //         SendCtrlKey(VK_A);

        //         return 0;
        //     }
        // }
        // if(keyEvent->keysym.sym == SDLK_v)
        // {
        //     return 0;
        // }
        // else if(keyEvent->keysym.sym == SDLK_c)
        // {
        //     return 0;
        // }
    }
    return 1;
}

// 封装发送Ctrl+Key组合键的函数
 void SdlInputHandler::SendCtrlKey(uint16_t keyCode)
{
    // 1. 按下Ctrl
    LiSendKeyboardEvent2(0x8000 | VK_CONTROL, KEY_ACTION_DOWN, MODIFIER_CTRL, 0);

    // 2. 按下并释放目标键
    LiSendKeyboardEvent2(0x8000 | keyCode, KEY_ACTION_DOWN, MODIFIER_CTRL, 0);
    LiSendKeyboardEvent2(0x8000 | keyCode, KEY_ACTION_UP, MODIFIER_CTRL, 0);

    // 3. 释放Ctrl
    LiSendKeyboardEvent2(0x8000 | VK_CONTROL, KEY_ACTION_UP, 0, 0);
}

void SdlInputHandler::SendAltF4Combo()
{
    LiSendKeyboardEvent2(0x8000 | VK_MENU, KEY_ACTION_DOWN, MODIFIER_ALT, 0);
    LiSendKeyboardEvent2(0x8000 | VK_F4, KEY_ACTION_DOWN, MODIFIER_ALT, 0);
    LiSendKeyboardEvent2(0x8000 | VK_F4, KEY_ACTION_UP, MODIFIER_ALT, 0);
    LiSendKeyboardEvent2(0x8000 | VK_MENU, KEY_ACTION_UP, 0, 0);
}

void SdlInputHandler::SendCtrlShiftEscCombo()
{
    // 1. 按下Ctrl键
    LiSendKeyboardEvent2(0x8000 | VK_CONTROL, KEY_ACTION_DOWN, MODIFIER_CTRL, 0);

    // 2. 按下Shift键
    LiSendKeyboardEvent2(0x8000 | VK_SHIFT, KEY_ACTION_DOWN, MODIFIER_CTRL | MODIFIER_SHIFT, 0);

    // 3. 按下并释放Esc键
    LiSendKeyboardEvent2(0x8000 | VK_ESCAPE, KEY_ACTION_DOWN, MODIFIER_CTRL | MODIFIER_SHIFT, 0);
    LiSendKeyboardEvent2(0x8000 | VK_ESCAPE, KEY_ACTION_UP, MODIFIER_CTRL | MODIFIER_SHIFT, 0);

    // 4. 释放Shift键
    LiSendKeyboardEvent2(0x8000 | VK_SHIFT, KEY_ACTION_UP, MODIFIER_CTRL, 0);

    // 5. 释放Ctrl键
    LiSendKeyboardEvent2(0x8000 | VK_CONTROL, KEY_ACTION_UP, 0, 0);
}
constexpr uint16_t MODIFIER_WIN = 0x08; // 若项目里 modifier 位不同，请改为正确值

// sdl_input_handler.cpp
void SdlInputHandler::SendRemoteKeyCombo(const char* combo) {
    // SdlInputHandler::isemitkeyboard=true;
    raiseAllKeys();
    // 检查组合键类型
    if (strcmp(combo, "Ctrl+C") == 0) {
        SendCtrlKey(VK_C);
    }
    else if (strcmp(combo, "F11") == 0) {
        // SendCtrlKey(VK_V);
        // 1. 按下 Win 键
        LiSendKeyboardEvent2(0x8000 | VK_LWIN, KEY_ACTION_DOWN, MODIFIER_WIN, 0);

        // 2. 按下并释放 D 键
        LiSendKeyboardEvent2(0x8000 | 'D', KEY_ACTION_DOWN, MODIFIER_WIN, 0);
        LiSendKeyboardEvent2(0x8000 | 'D', KEY_ACTION_UP,   MODIFIER_WIN, 0);

        // 3. 释放 Win 键
        LiSendKeyboardEvent2(0x8000 | VK_LWIN, KEY_ACTION_UP, 0, 0);
    }
    else if (strcmp(combo, "Ctrl+V") == 0) {
        SendCtrlKey(VK_V);
    }
    else if (strcmp(combo, "Ctrl+X") == 0) {
        SendCtrlKey(VK_X);
    }
    else if (strcmp(combo, "Ctrl+I") == 0) {
        SendCtrlKey(VK_I);
    }
    else if (strcmp(combo, "Ctrl+H") == 0) {
        SendCtrlKey(VK_H);
    }
    else if (strcmp(combo, "Ctrl+Slash") == 0) {
        SendCtrlKey(VK_OEM_2);
    }
    else if (strcmp(combo, "Ctrl+Y") == 0) {
        SendCtrlKey(VK_Y);
    }
    else if (strcmp(combo, "Ctrl+Z") == 0) {
        SendCtrlKey(VK_Z);
    }
    else if (strcmp(combo, "Ctrl+A") == 0) {
        SendCtrlKey(VK_A);
    }
    else if (strcmp(combo, "Ctrl+N") == 0) {
        SendCtrlKey(VK_N);
    }
    else if (strcmp(combo, "Ctrl+O") == 0) {
        SendCtrlKey(VK_O);
    }
    else if (strcmp(combo, "Ctrl+S") == 0) {
        SendCtrlKey(VK_S);
    }
    else if (strcmp(combo, "Ctrl+P") == 0) {
        SendCtrlKey(VK_P);
    }
    else if (strcmp(combo, "Ctrl+W") == 0) {
        SendCtrlKey(VK_W);
    }
    else if (strcmp(combo, "Ctrl+F") == 0) {
        SendCtrlKey(VK_F);
    }
    else if (strcmp(combo, "Alt+F4") == 0) {
        SendAltF4Combo();
    }
    else if (strcmp(combo, "Ctrl+F5") == 0) {
        SendCtrlKey(VK_F5);
    }
    else if (strcmp(combo, "F5") == 0) {
        LiSendKeyboardEvent2(0x8000 | VK_F5, KEY_ACTION_DOWN, 0, 0);
        LiSendKeyboardEvent2(0x8000 | VK_F5, KEY_ACTION_UP, 0, 0);
    }
    else if (strcmp(combo, "Ctrl+Space") == 0) {
        SendCtrlKey(VK_SPACE);
    }
    else if (strcmp(combo, "Ctrl+Shift+Esc") == 0) {
        SendCtrlShiftEscCombo();
    }
    else {
        SDL_LogWarn(SDL_LOG_CATEGORY_APPLICATION,
                    "Unsupported key combo: %s", combo);
    }
}
