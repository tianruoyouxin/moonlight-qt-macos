#include "checkform.h"
#include <QMouseEvent>
#include <QDebug>
#include "staticvalue.h"
#include <stdio.h>
#import <CoreFoundation/CoreFoundation.h>
#import <ApplicationServices/ApplicationServices.h>
#import <CoreGraphics/CoreGraphics.h>
#include <QString>
#include <QEvent>
#include <QProcess>
#import <Cocoa/Cocoa.h>
#import <Foundation/Foundation.h>
#include <QApplication>
#include <QtCore/qstringliteral.h>
#include <QVBoxLayout>
#include <QHBoxLayout>
#include <QFrame>
#include <QWindow>
#include <QIcon>
#include "qvcocoafunctions.h"

CheckForm::CheckForm(QWidget *parent) :
    QWidget(parent)
{
    setWindowFlags(Qt::Window | Qt::FramelessWindowHint | Qt::WindowStaysOnTopHint);
    setAttribute(Qt::WA_TranslucentBackground);
    setFixedSize(400, 190);

    setStyleSheet(R"(
        #mainFrame {
            background-color: rgba(0,0,0,0);
            border-radius: 12px;
            border: 0px solid #DCDCDC;
        }
        QLabel#title {
            font-size: 18px;
            font-weight: 700;
            color: #1D1D1F;
        }
        QLabel#desc {
            font-size: 13px;
            color: #48484A;
            line-height: 150%;
        }
        QPushButton {
            border-radius: 6px;
            font-size: 13px;
            font-weight: 500;
        }
        QPushButton#permBtn {
            background-color: #E8E8E8;
            border: none;
            color: #1D1D1F;
            padding: 8px 15px;
        }
        QPushButton#permBtn:hover { background-color: #DDDDDD; }
        QPushButton#btnRestart {
            background-color: #007AFF;
            color: white;
            min-height: 32px;
            padding: 0 20px;
            border: none;
        }
        QPushButton#btnRestart:hover { background-color: #0062CC; }
        QPushButton#btnClose {
            background-color: #FFFFFF;
            border: 1px solid #C5C5C5;
            color: #1D1D1F;
            min-height: 32px;
            padding: 0 20px;
        }
        QPushButton#btnClose:hover { background-color: #F0F0F0; }
    )");

    auto mainLayout = new QVBoxLayout(this);
    mainLayout->setContentsMargins(15, 0, 15, 15);

    QFrame *contentFrame = new QFrame();
    contentFrame->setObjectName("mainFrame");

    auto vLayout = new QVBoxLayout(contentFrame);
    vLayout->setContentsMargins(30, 0, 30, 20);
    vLayout->setSpacing(15);

    QLabel *title = new QLabel("权限请求");
    title->setObjectName("title");
    title->setAlignment(Qt::AlignCenter);

    QLabel *desc = new QLabel("为了 SpCat 录屏功能正常运行，请开启以下权限：");
    desc->setObjectName("desc");
    desc->setWordWrap(true);
    desc->setAlignment(Qt::AlignCenter);

    auto hPermLayout = new QHBoxLayout();
    hPermLayout->setSpacing(10);

    btnAcc = new QPushButton(" 辅助功能");
    btnAcc->setObjectName("permBtn");
    btnAcc->setIcon(QIcon(":/res/setting/error.svg"));
    btnAcc->setIconSize(QSize(16, 16));

    btnScr = new QPushButton(" 屏幕录制");
    btnScr->setObjectName("permBtn");
    btnScr->setIcon(QIcon(":/res/setting/error.svg"));
    btnScr->setIconSize(QSize(16, 16));

    hPermLayout->addStretch();
    hPermLayout->addWidget(btnAcc);
    hPermLayout->addWidget(btnScr);
    hPermLayout->addStretch();

    auto hActionLayout = new QHBoxLayout();
    btnRestart = new QPushButton("重启软件");
    btnRestart->setObjectName("btnRestart");

    btnClose = new QPushButton("关闭窗口");
    btnClose->setObjectName("btnClose");

    hActionLayout->addWidget(btnRestart);
    hActionLayout->addWidget(btnClose);

    vLayout->addWidget(title);
    vLayout->addWidget(desc);
    vLayout->addLayout(hPermLayout);
    vLayout->addStretch();
    vLayout->addLayout(hActionLayout);

    mainLayout->addWidget(contentFrame);

    connect(btnClose, &QPushButton::clicked, this, [=]() {
        qApp->quit();
    });

    this->winId();

    QWindow *window = this->windowHandle();
    if (window) {
        window->setFlag(Qt::FramelessWindowHint, false);
        QVCocoaFunctions::setLight(window);
        QVCocoaFunctions::hidetitleClose(window->winId());
    }

    connect(btnAcc, &QPushButton::clicked,[=](){
        bool canAccessibility = isAccessibilityAuthorized();
        if(!canAccessibility)
        {
            NSURL *Accessibility = [NSURL URLWithString:@"x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility"];
            [[NSWorkspace sharedWorkspace] openURL:Accessibility];
        }
        else
        {
            staticvalue::tip_ok("已经获得辅助功能权限");
        }
        qDebug().noquote() << "辅助功能权限" << canAccessibility;
    });

    connect(btnScr, &QPushButton::clicked,[=](){
        bool canRecord = isScreenRecordingAuthorized();
        if(!canRecord)
        {
            CGDisplayStreamRef stream = CGDisplayStreamCreate(
                CGMainDisplayID(), 1, 1, kCVPixelFormatType_32BGRA, nil,
                ^(CGDisplayStreamFrameStatus status, uint64_t displayTime,
                    IOSurfaceRef frameSurface, CGDisplayStreamUpdateRef updateRef) {});
            if (stream)
            {
                CFRelease(stream);
            }
            // 现代 macOS (13+) 推荐使用的路径
            NSURL *prefsURL = [NSURL URLWithString:@"x-apple.systempreferences:com.apple.preference.security?Privacy_ScreenCapture"];

            // 如果上面的不生效，或者为了极致兼容：
            if (![[NSWorkspace sharedWorkspace] openURL:prefsURL]) {
                // 备用方案（旧版路径）
                prefsURL = [NSURL URLWithString:@"x-apple.systempreferences:com.apple.preference.security?Privacy_ScreenRecording"];
                [[NSWorkspace sharedWorkspace] openURL:prefsURL];
            }
        }
        else
        {
            staticvalue::tip_ok("已经获得屏幕录制权限");
        }
    });

    connect(btnRestart, &QPushButton::clicked,[=](){
      restartApplication();
    });
    m_timer = new QTimer(this);
    connect(m_timer, &QTimer::timeout, this, &CheckForm::updateStatus);
    m_timer->start(1000);
}

void CheckForm::restartApplication()
{
    QString appExecutable = QCoreApplication::applicationFilePath();
    QDir appDir(appExecutable);
    appDir.cdUp();
    appDir.cdUp();
    appDir.cdUp();
    QString bundlePath = appDir.absolutePath();
    QStringList args;
    args << "-n" << bundlePath;
    QStringList originalArgs = QCoreApplication::arguments();
    if (originalArgs.size() > 1) {
        args << "--args";
        for (int i = 1; i < originalArgs.size(); ++i) {
            args << originalArgs[i];
        }
    }
    if (QProcess::startDetached("open", args)) {
        QCoreApplication::quit();
    }
}
void CheckForm::updateStatus()
{
    bool acc = isAccessibilityAuthorized();
    bool scr = isScreenRecordingAuthorized();
    // qDebug()<<"辅助功能权限"<<acc<<"-----"<<"屏幕录制权限"<<scr;

    if (acc) {
        btnAcc->setIcon(QIcon(":/res/setting/sucess.svg"));
        btnAcc->setText(" 辅助功能已开启");
    } else {
        btnAcc->setIcon(QIcon(":/res/setting/error.svg"));
        btnAcc->setText(" 辅助功能");
    }

    if (scr) {
        btnScr->setIcon(QIcon(":/res/setting/sucess.svg"));
        btnScr->setText(" 屏幕录制已开启");
    } else {
        btnScr->setIcon(QIcon(":/res/setting/error.svg"));
        btnScr->setText(" 屏幕录制");
    }
}
void CheckForm::hidetitle()
{
    NSView* view = (NSView*)winId();
    if (0 == view) {
        return;
    }
    NSWindow *window = view.window;
    if (0 == window)
    {
        return;
    }
    window.styleMask = window.styleMask | NSWindowStyleMaskFullSizeContentView;
    window.titlebarAppearsTransparent = YES;
}

CheckForm::~CheckForm()
{
}

void CheckForm::resizeEvent(QResizeEvent *event)
{
    QWidget::resizeEvent(event);
}

bool CheckForm::isAccessibilityAuthorized()
{
    try
    {
        NSDictionary* options = @{static_cast<id> (kAXTrustedCheckOptionPrompt): @NO};
        return AXIsProcessTrustedWithOptions(static_cast<CFDictionaryRef> (options));
    }
    catch(int ex)
    {
        return false;
    }
}

bool CheckForm::isScreenRecordingAuthorized()
{
    if (@available(macOS 10.15, *)) {
        CFArrayRef windowList = CGWindowListCopyWindowInfo(kCGWindowListOptionOnScreenOnly, kCGNullWindowID);
        NSUInteger numberOfWindows = CFArrayGetCount(windowList);
        NSUInteger numberOfWindowsWithInfoGet = 0;
        for (int idx = 0; idx < numberOfWindows; idx++) {
            NSDictionary *windowInfo = (NSDictionary *)CFArrayGetValueAtIndex(windowList, idx);
            NSString *windowName = windowInfo[(id)kCGWindowName];
            NSNumber* sharingType = windowInfo[(id)kCGWindowSharingState];
            if (windowName || kCGWindowSharingNone != sharingType.intValue) {
                numberOfWindowsWithInfoGet++;
            } else {
                NSNumber* pid = windowInfo[(id)kCGWindowOwnerPID];
                NSString* appName = windowInfo[(id)kCGWindowOwnerName];
                // NSLog(@"windowInfo get Fail pid:%lu appName:%@", pid.integerValue, appName);
            }
        }
        CFRelease(windowList);
        if (numberOfWindows == numberOfWindowsWithInfoGet) {
            return YES;
        } else {
            return NO;
        }
    }
    return YES;
}

void CheckForm::mousePressEvent(QMouseEvent *event)
{
    if (event->button() == Qt::LeftButton) {
        m_startPos = event->globalPos();
        event->accept();
    }
}

void CheckForm::mouseMoveEvent(QMouseEvent *event)
{
    if (event->buttons() & Qt::LeftButton) {
        int distance = (event->globalPos() - m_startPos).manhattanLength();
        if (distance >= qApp->startDragDistance()) {
            if (window() && window()->windowHandle()) {
                window()->windowHandle()->startSystemMove();
            }
        }
    }
    QWidget::mouseMoveEvent(event);
}

void CheckForm::closeEvent(QCloseEvent *event)
{
    QApplication::quit();
}
