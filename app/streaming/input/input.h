#pragma once

#include "settings/streamingpreferences.h"
#include "backend/computermanager.h"

#include "SDL_compat.h"





struct GamepadState {
    SDL_GameController* controller;
    SDL_JoystickID jsId;
    short index;

#if !SDL_VERSION_ATLEAST(2, 0, 9)
    SDL_Haptic* haptic;
    int hapticMethod;
    int hapticEffectId;
#endif

    SDL_TimerID mouseEmulationTimer;
    uint32_t lastStartDownTime;

    bool clickpadButtonEmulationEnabled;
    bool emulatedClickpadButtonDown;

#if SDL_VERSION_ATLEAST(2, 0, 14)
    uint8_t gyroReportPeriodMs;
    float lastGyroEventData[SDL_arraysize(SDL_ControllerSensorEvent::data)];
    uint32_t lastGyroEventTime;

    uint8_t accelReportPeriodMs;
    float lastAccelEventData[SDL_arraysize(SDL_ControllerSensorEvent::data)];
    uint32_t lastAccelEventTime;
#endif

    int buttons;
    short lsX, lsY;
    short rsX, rsY;
    unsigned char lt, rt;
};


struct DualSenseOutputReport{
    uint8_t validFlag0;
    uint8_t validFlag1;

    /* For DualShock 4 compatibility mode. */
    uint8_t motorRight;
    uint8_t motorLeft;

    /* Audio controls */
    uint8_t reserved[4];
    uint8_t muteButtonLed;

    uint8_t powerSaveControl;
    uint8_t rightTriggerEffectType;
    uint8_t rightTriggerEffect[DS_EFFECT_PAYLOAD_SIZE];
    uint8_t leftTriggerEffectType;
    uint8_t leftTriggerEffect[DS_EFFECT_PAYLOAD_SIZE];
    uint8_t reserved2[6];

    /* LEDs and lightbar */
    uint8_t validFlag2;
    uint8_t reserved3[2];
    uint8_t lightbarSetup;
    uint8_t ledBrightness;
    uint8_t playerLeds;
    uint8_t lightbarRed;
    uint8_t lightbarGreen;
    uint8_t lightbarBlue;
};

// activeGamepadMask is a short, so we're bounded by the number of mask bits
#define MAX_GAMEPADS 16

#define MAX_FINGERS 2

#define GAMEPAD_HAPTIC_METHOD_NONE 0
#define GAMEPAD_HAPTIC_METHOD_LEFTRIGHT 1
#define GAMEPAD_HAPTIC_METHOD_SIMPLERUMBLE 2

#define GAMEPAD_HAPTIC_SIMPLE_HIFREQ_MOTOR_WEIGHT 0.33
#define GAMEPAD_HAPTIC_SIMPLE_LOWFREQ_MOTOR_WEIGHT 0.8

class SdlInputHandler
{
public:
    explicit SdlInputHandler(StreamingPreferences& prefs, int streamWidth, int streamHeight);

    ~SdlInputHandler();

    enum WindowsKeys{
        // 鼠标和保留键 (0x00-0x07)
        VK_NULL          = 0x00,
        VK_LBUTTON       = 0x01,
        VK_RBUTTON       = 0x02,
        VK_CANCEL        = 0x03,  // Ctrl+Break 处理
        VK_MBUTTON       = 0x04,
        VK_XBUTTON1      = 0x05,
        VK_XBUTTON2      = 0x06,
        // 0x07 未定义

        // 控制键 (0x08-0x0F)
        VK_BACK          = 0x08,
        VK_TAB           = 0x09,
        // 0x0A-0x0B 保留
        VK_CLEAR         = 0x0C,  // NumLock关闭时的数字键盘5
        VK_RETURN        = 0x0D,
        // 0x0E-0x0F 未定义

        // 修饰键 (0x10-0x1F)
        VK_SHIFT         = 0x10,
        VK_CONTROL       = 0x11,
        VK_MENU         = 0x12,  // Alt键
        VK_PAUSE         = 0x13,
        VK_CAPITAL       = 0x14,
        VK_KANA          = 0x15,  // IME输入模式
        VK_HANGUL        = 0x15,  // 韩文输入法
        // 0x16 未定义
        VK_JUNJA         = 0x17,  // 日文输入法
        VK_FINAL         = 0x18,
        VK_HANJA         = 0x19,
        VK_KANJI         = 0x19,
        // 0x1A 未定义
        VK_ESCAPE        = 0x1B,
        VK_CONVERT       = 0x1C,  // IME转换
        VK_NONCONVERT    = 0x1D,  // IME非转换
        VK_ACCEPT        = 0x1E,
        VK_MODECHANGE    = 0x1F,

        // 空格和导航键 (0x20-0x2F)
        VK_SPACE         = 0x20,
        VK_PRIOR         = 0x21,
        VK_NEXT          = 0x22,
        VK_END           = 0x23,
        VK_HOME          = 0x24,
        VK_LEFT          = 0x25,
        VK_UP            = 0x26,
        VK_RIGHT         = 0x27,
        VK_DOWN          = 0x28,
        VK_SELECT        = 0x29,
        VK_PRINT         = 0x2A,
        VK_EXECUTE       = 0x2B,
        VK_SNAPSHOT      = 0x2C,
        VK_INSERT        = 0x2D,
        VK_DELETE        = 0x2E,
        VK_HELP          = 0x2F,

        // 数字键 (0x30-0x39)
        VK_0             = 0x30,
        VK_1             = 0x31,
        VK_2             = 0x32,
        VK_3             = 0x33,
        VK_4             = 0x34,
        VK_5             = 0x35,
        VK_6             = 0x36,
        VK_7             = 0x37,
        VK_8             = 0x38,
        VK_9             = 0x39,

        // 字母键 (0x41-0x5A)
        VK_A             = 0x41,
        VK_B             = 0x42,
        VK_C             = 0x43,
        VK_D             = 0x44,
        VK_E             = 0x45,
        VK_F             = 0x46,
        VK_G             = 0x47,
        VK_H             = 0x48,
        VK_I             = 0x49,
        VK_J             = 0x4A,
        VK_K             = 0x4B,
        VK_L             = 0x4C,
        VK_M             = 0x4D,
        VK_N             = 0x4E,
        VK_O             = 0x4F,
        VK_P             = 0x50,
        VK_Q             = 0x51,
        VK_R             = 0x52,
        VK_S             = 0x53,
        VK_T             = 0x54,
        VK_U             = 0x55,
        VK_V             = 0x56,
        VK_W             = 0x57,
        VK_X             = 0x58,
        VK_Y             = 0x59,
        VK_Z             = 0x5A,

        // 系统键 (0x5B-0x5F)
        VK_LWIN          = 0x5B,
        VK_RWIN          = 0x5C,
        VK_APPS          = 0x5D,
        // 0x5E 保留
        VK_SLEEP         = 0x5F,

        // 小键盘键 (0x60-0x6F)
        VK_NUMPAD0       = 0x60,
        VK_NUMPAD1       = 0x61,
        VK_NUMPAD2       = 0x62,
        VK_NUMPAD3       = 0x63,
        VK_NUMPAD4       = 0x64,
        VK_NUMPAD5       = 0x65,
        VK_NUMPAD6       = 0x66,
        VK_NUMPAD7       = 0x67,
        VK_NUMPAD8       = 0x68,
        VK_NUMPAD9       = 0x69,
        VK_MULTIPLY      = 0x6A,
        VK_ADD           = 0x6B,
        VK_SEPARATOR     = 0x6C,
        VK_SUBTRACT      = 0x6D,
        VK_DECIMAL       = 0x6E,
        VK_DIVIDE        = 0x6F,

        // 功能键 (0x70-0x87)
        VK_F1            = 0x70,
        VK_F2            = 0x71,
        VK_F3            = 0x72,
        VK_F4            = 0x73,
        VK_F5            = 0x74,
        VK_F6            = 0x75,
        VK_F7            = 0x76,
        VK_F8            = 0x77,
        VK_F9            = 0x78,
        VK_F10           = 0x79,
        VK_F11           = 0x7A,
        VK_F12           = 0x7B,
        VK_F13           = 0x7C,
        VK_F14           = 0x7D,
        VK_F15           = 0x7E,
        VK_F16           = 0x7F,
        VK_F17           = 0x80,
        VK_F18           = 0x81,
        VK_F19           = 0x82,
        VK_F20           = 0x83,
        VK_F21           = 0x84,
        VK_F22           = 0x85,
        VK_F23           = 0x86,
        VK_F24           = 0x87,

        // 锁定键 (0x90-0x9F)
        VK_NUMLOCK       = 0x90,
        VK_SCROLL        = 0x91,
        // 0x92-0x9F OEM特定

        // 左右修饰键 (0xA0-0xAF)
        VK_LSHIFT        = 0xA0,
        VK_RSHIFT        = 0xA1,
        VK_LCONTROL      = 0xA2,
        VK_RCONTROL      = 0xA3,
        VK_LMENU         = 0xA4,
        VK_RMENU         = 0xA5,
        VK_BROWSER_BACK       = 0xA6,
        VK_BROWSER_FORWARD    = 0xA7,
        VK_BROWSER_REFRESH    = 0xA8,
        VK_BROWSER_STOP       = 0xA9,
        VK_BROWSER_SEARCH     = 0xAA,
        VK_BROWSER_FAVORITES  = 0xAB,
        VK_BROWSER_HOME       = 0xAC,
        VK_VOLUME_MUTE        = 0xAD,
        VK_VOLUME_DOWN        = 0xAE,
        VK_VOLUME_UP          = 0xAF,

        // 多媒体键 (0xB0-0xB7)
        VK_MEDIA_NEXT_TRACK   = 0xB0,
        VK_MEDIA_PREV_TRACK   = 0xB1,
        VK_MEDIA_STOP         = 0xB2,
        VK_MEDIA_PLAY_PAUSE   = 0xB3,
        VK_LAUNCH_MAIL        = 0xB4,
        VK_LAUNCH_MEDIA_SELECT= 0xB5,
        VK_LAUNCH_APP1        = 0xB6,
        VK_LAUNCH_APP2        = 0xB7,

        // OEM特定键 (0xB8-0xDF)
        // ... (完整OEM键码)
        VK_OEM_1         = 0xBA,  // ;: 键
        VK_OEM_PLUS      = 0xBB,  // + 键
        VK_OEM_COMMA     = 0xBC,  // , 键
        VK_OEM_MINUS     = 0xBD,  // - 键
        VK_OEM_PERIOD    = 0xBE,  // . 键
        VK_OEM_2         = 0xBF,  // /? 键
        VK_OEM_3         = 0xC0,  // `~ 键
        VK_OEM_4         = 0xDB,  // [{ 键
        VK_OEM_5         = 0xDC,  // \| 键
        VK_OEM_6         = 0xDD,  // ]} 键
        VK_OEM_7         = 0xDE,  // '" 键
        VK_OEM_8         = 0xDF,
        VK_OEM_102       = 0xE2,  // <> 或 \| 键（非美式键盘）
        VK_PROCESSKEY    = 0xE5,  // IME处理键
        VK_PACKET        = 0xE7,  // Unicode字符传递
        // 0xE8 未定义
        VK_ATTN          = 0xF6,
        VK_CRSEL         = 0xF7,
        VK_EXSEL         = 0xF8,
        VK_EREOF         = 0xF9,
        VK_PLAY          = 0xFA,
        VK_ZOOM          = 0xFB,
        VK_NONAME        = 0xFC,
        VK_PA1           = 0xFD,
        VK_OEM_CLEAR     = 0xFE
    };


    void setWindow(SDL_Window* window);

    void handleKeyEvent(SDL_KeyboardEvent* event);

    void handleMouseButtonEvent(SDL_MouseButtonEvent* event);

    void handleMouseMotionEvent(SDL_MouseMotionEvent* event);

    void handleMouseWheelEvent(SDL_MouseWheelEvent* event);

    void handleControllerAxisEvent(SDL_ControllerAxisEvent* event);

    void handleControllerButtonEvent(SDL_ControllerButtonEvent* event);

    void handleControllerDeviceEvent(SDL_ControllerDeviceEvent* event);

#if SDL_VERSION_ATLEAST(2, 0, 14)
    void handleControllerSensorEvent(SDL_ControllerSensorEvent* event);

    void handleControllerTouchpadEvent(SDL_ControllerTouchpadEvent* event);
#endif

#if SDL_VERSION_ATLEAST(2, 24, 0)
    void handleJoystickBatteryEvent(SDL_JoyBatteryEvent* event);
#endif

    void handleJoystickArrivalEvent(SDL_JoyDeviceEvent* event);

    void sendText(QString& string);

    void rumble(uint16_t controllerNumber, uint16_t lowFreqMotor, uint16_t highFreqMotor);

    void rumbleTriggers(uint16_t controllerNumber, uint16_t leftTrigger, uint16_t rightTrigger);

    void setMotionEventState(uint16_t controllerNumber, uint8_t motionType, uint16_t reportRateHz);

    void setControllerLED(uint16_t controllerNumber, uint8_t r, uint8_t g, uint8_t b);

    void setAdaptiveTriggers(uint16_t controllerNumber, DualSenseOutputReport *report);

    void handleTouchFingerEvent(SDL_TouchFingerEvent* event);

    int getAttachedGamepadMask();

    void raiseAllKeys();

    void notifyMouseLeave();

    void notifyFocusLost();

    void notifyFocusGained();

#ifdef Q_OS_DARWIN
    /**
     * macOS 唤醒后强制恢复 mouse capture 和 keyboard grab，
     * 用于 NSWorkspaceDidWakeNotification 的兜底处理。
     * 和 notifyFocusGained() 的逻辑相同，但不依赖窗口焦点事件。
     */
    void restoreCaptureAfterWake();
#endif

    bool isCaptureActive();

    bool isSystemKeyCaptureActive();

    void setCaptureActive(bool active);

    bool isMouseInVideoRegion(int mouseX, int mouseY, int windowWidth = -1, int windowHeight = -1);

    void updateKeyboardGrabState();

    void updatePointerRegionLock();

    static
    QString getUnmappedGamepads();

private:
    enum KeyCombo {
        KeyComboQuit,
        KeyComboUngrabInput,
        KeyComboToggleFullScreen,
        KeyComboToggleStatsOverlay,
        KeyComboToggleMouseMode,
        KeyComboToggleCursorHide,
        KeyComboToggleMinimize,
        KeyComboPasteText,
        KeyComboTogglePointerRegionLock,
        KeyComboQuitAndExit,
        KeyComboMax
    };

    GamepadState*
    findStateForGamepad(SDL_JoystickID id);

    void sendGamepadState(GamepadState* state);

    void sendGamepadBatteryState(GamepadState* state, SDL_JoystickPowerLevel level);

    void handleAbsoluteFingerEvent(SDL_TouchFingerEvent* event);

    void emulateAbsoluteFingerEvent(SDL_TouchFingerEvent* event);

    void disableTouchFeedback();

    void handleRelativeFingerEvent(SDL_TouchFingerEvent* event);

    void performSpecialKeyCombo(KeyCombo combo);

    static
    Uint32 longPressTimerCallback(Uint32 interval, void* param);

    static
    Uint32 mouseEmulationTimerCallback(Uint32 interval, void* param);

    static
    Uint32 releaseLeftButtonTimerCallback(Uint32 interval, void* param);

    static
    Uint32 releaseRightButtonTimerCallback(Uint32 interval, void* param);

    static
    Uint32 dragTimerCallback(Uint32 interval, void* param);

    SDL_Window* m_Window;
    bool m_MultiController;
    bool m_GamepadMouse;
    bool m_SwapMouseButtons;
    bool m_SwapWinAltKeys;
    bool m_ReverseScrollDirection;
    bool m_SwapFaceButtons;

    bool m_MouseWasInVideoRegion;
    bool m_PendingMouseButtonsAllUpOnVideoRegionLeave;
    bool m_PointerRegionLockActive;
    bool m_PointerRegionLockToggledByUser;

    int m_GamepadMask;
    GamepadState m_GamepadState[MAX_GAMEPADS];
    QSet<short> m_KeysDown;
    bool m_FakeCaptureActive;
    QString m_OldIgnoreDevices;
    QString m_OldIgnoreDevicesExcept;
    QStringList m_IgnoreDeviceGuids;
    StreamingPreferences::CaptureSysKeysMode m_CaptureSystemKeysMode;
    int m_MouseCursorCapturedVisibilityState;

    struct {
        KeyCombo keyCombo;
        SDL_Keycode keyCode;
        SDL_Scancode scanCode;
        bool enabled;
    } m_SpecialKeyCombos[KeyComboMax];

    SDL_TouchFingerEvent m_LastTouchDownEvent;
    SDL_TouchFingerEvent m_LastTouchUpEvent;
    SDL_TimerID m_LongPressTimer;
    int m_StreamWidth;
    int m_StreamHeight;
    bool m_AbsoluteMouseMode;
    bool m_AbsoluteTouchMode;
    bool m_DisabledTouchFeedback;

    SDL_TouchFingerEvent m_TouchDownEvent[MAX_FINGERS];
    SDL_TimerID m_LeftButtonReleaseTimer;
    SDL_TimerID m_RightButtonReleaseTimer;
    SDL_TimerID m_DragTimer;
    char m_DragButton;
    int m_NumFingersDown;

    static const int k_ButtonMap[];


    void installEventFilter();


    bool m_GrabEnabled = true;
    bool m_InCtrlArrowCombo = false;

    static int StaticEventFilter(void* userdata, SDL_Event* event);
    int EventFilter(SDL_Event* event);
public:
     void SendCtrlKey(uint16_t keyCode);
     void SendRemoteKeyCombo(const char* combo);
     void SendAltF4Combo();
     void SendCtrlShiftEscCombo();
};
