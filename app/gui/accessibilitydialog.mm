#include "accessibilitydialog.h"
#include <QVBoxLayout>
#include <QHBoxLayout>
#include <QFrame>
#include <QMouseEvent>
#include <QWindow>
#include <QApplication>
#include <QProcess>
#include <QDir>

#import <ApplicationServices/ApplicationServices.h>
#import <Cocoa/Cocoa.h>

AccessibilityDialog::AccessibilityDialog(QWidget *parent)
    : QWidget(parent)
    , m_permissionGranted(false)
{
    setWindowFlags(Qt::Window | Qt::FramelessWindowHint | Qt::WindowStaysOnTopHint);
    setAttribute(Qt::WA_TranslucentBackground);
    setFixedSize(420, 260);

    setStyleSheet(R"(
        #contentFrame {
            background-color: #1e2022;
            border-radius: 12px;
            border: 1px solid #3A3A3C;
        }
        QLabel#titleLabel {
            font-size: 16px;
            font-weight: 700;
            color: #FFFFFF;
        }
        QLabel#descLabel {
            font-size: 12px;
            color: #98989D;
            line-height: 150%;
        }
        QLabel#statusIcon {
            font-size: 14px;
        }
        QLabel#statusLabel {
            font-size: 12px;
            color: #98989D;
        }
        QPushButton#permBtn {
            background-color: #2C2C2E;
            border: 1px solid #48484A;
            border-radius: 8px;
            color: #FFFFFF;
            font-size: 12px;
            padding: 10px 16px;
        }
        QPushButton#permBtn:hover {
            background-color: #3A3A3C;
            border-color: #5A5A5E;
        }
        QPushButton#restartBtn {
            background-color: #007AFF;
            border: none;
            border-radius: 6px;
            color: #FFFFFF;
            font-size: 13px;
            font-weight: 500;
            padding: 8px 24px;
        }
        QPushButton#restartBtn:hover {
            background-color: #0062CC;
        }
        QPushButton#closeBtn {
            background-color: transparent;
            border: 1px solid #48484A;
            border-radius: 6px;
            color: #98989D;
            font-size: 13px;
            padding: 8px 24px;
        }
        QPushButton#closeBtn:hover {
            background-color: #3A3A3C;
            color: #FFFFFF;
        }
    )");

    // 主布局
    auto *mainLayout = new QVBoxLayout(this);
    mainLayout->setContentsMargins(0, 0, 0, 0);

    // 内容框架
    auto *contentFrame = new QFrame(this);
    contentFrame->setObjectName("contentFrame");
    auto *vLayout = new QVBoxLayout(contentFrame);
    vLayout->setContentsMargins(28, 24, 28, 20);
    vLayout->setSpacing(12);

    // 标题
    auto *titleLabel = new QLabel("辅助功能权限", contentFrame);
    titleLabel->setObjectName("titleLabel");
    titleLabel->setAlignment(Qt::AlignLeft);

    // 描述
    auto *descLabel = new QLabel(
        QStringLiteral("Moonlight 需要「辅助功能」权限来拦截系统键盘快捷键（如 "
                       "Command + Tab、Command + Q 等），"
                       "并将其转换为 Windows 键位发送到远程主机，"
                       "以便在远程桌面中正常操作。"),
        contentFrame);
    descLabel->setObjectName("descLabel");
    descLabel->setWordWrap(true);
    descLabel->setAlignment(Qt::AlignLeft);

    // 状态图标 + 文字
    auto *statusLayout = new QHBoxLayout();
    statusLayout->setSpacing(6);

    m_statusIcon = new QLabel("⚠", contentFrame);
    m_statusIcon->setObjectName("statusIcon");

    m_statusLabel = new QLabel("未获得权限", contentFrame);
    m_statusLabel->setObjectName("statusLabel");

    statusLayout->addWidget(m_statusIcon);
    statusLayout->addWidget(m_statusLabel);
    statusLayout->addStretch();

    // 权限按钮
    m_permBtn = new QPushButton("打开系统设置 → 隐私与安全性 → 辅助功能", contentFrame);
    m_permBtn->setObjectName("permBtn");
    m_permBtn->setCursor(Qt::PointingHandCursor);

    connect(m_permBtn, &QPushButton::clicked, this, []() {
        NSURL *url = [NSURL URLWithString:
            @"x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility"];
        [[NSWorkspace sharedWorkspace] openURL:url];
    });

    // 关闭按钮（左侧）
    m_closeBtn = new QPushButton("关闭", contentFrame);
    m_closeBtn->setObjectName("closeBtn");
    m_closeBtn->setCursor(Qt::PointingHandCursor);
    connect(m_closeBtn, &QPushButton::clicked, this, &QWidget::close);

    // 重启按钮（右侧）
    m_restartBtn = new QPushButton("重启软件", contentFrame);
    m_restartBtn->setObjectName("restartBtn");
    m_restartBtn->setCursor(Qt::PointingHandCursor);

    connect(m_restartBtn, &QPushButton::clicked, this, []() {
        // 通过 QDir::cdUp() 从 Contents/MacOS 回退到 .app bundle
        QDir bundleDir(QCoreApplication::applicationDirPath());
        bundleDir.cdUp();  // Contents
        bundleDir.cdUp();  // Moonlight.app
        QString bundlePath = bundleDir.absolutePath();

        QStringList args;
        args << "-n" << bundlePath;

        // 传递原始命令行参数到新实例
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
    });

    // 按钮行：关闭在左，重启在右
    auto *btnLayout = new QHBoxLayout();
    btnLayout->setSpacing(12);
    btnLayout->addWidget(m_closeBtn);
    btnLayout->addStretch();
    btnLayout->addWidget(m_restartBtn);

    // 主布局
    vLayout->addWidget(titleLabel);
    vLayout->addWidget(descLabel);
    vLayout->addSpacing(6);
    vLayout->addLayout(statusLayout);
    vLayout->addWidget(m_permBtn);
    vLayout->addStretch();
    vLayout->addLayout(btnLayout);

    mainLayout->addWidget(contentFrame);

    // macOS 原生窗口样式
    winId(); // 强制创建原生窗口句柄
    QWindow *window = windowHandle();
    if (window) {
        // 去掉原 FramelessWindowHint 添加的标题栏
        NSView *view = reinterpret_cast<NSView *>(winId());
        if (view) {
            NSWindow *nsWindow = [view window];
            if (nsWindow) {
                nsWindow.styleMask |= NSWindowStyleMaskFullSizeContentView;
                nsWindow.titlebarAppearsTransparent = YES;
                nsWindow.titleVisibility = NSWindowTitleHidden;
                nsWindow.backgroundColor = [NSColor clearColor];
                nsWindow.opaque = NO;
                nsWindow.movableByWindowBackground = YES;
            }
        }
    }

    // 定时刷新权限状态
    m_timer = new QTimer(this);
    connect(m_timer, &QTimer::timeout, this, &AccessibilityDialog::updateStatus);
    m_timer->start(1000);

    // 立即检查一次
    updateStatus();
}

AccessibilityDialog::~AccessibilityDialog()
{
}

bool AccessibilityDialog::isAccessibilityAuthorized()
{
    NSDictionary *options = @{(__bridge id)kAXTrustedCheckOptionPrompt: @NO};
    return AXIsProcessTrustedWithOptions((__bridge CFDictionaryRef)options);
}

void AccessibilityDialog::updateStatus()
{
    bool granted = isAccessibilityAuthorized();

    if (granted != m_permissionGranted) {
        m_permissionGranted = granted;

        if (granted) {
            m_statusIcon->setText("✓");
            m_statusIcon->setStyleSheet("color: #30D158; font-size: 14px;");
            m_statusLabel->setText("已获得权限");
            m_statusLabel->setStyleSheet("color: #30D158; font-size: 12px;");
            m_permBtn->setText("辅助功能权限已开启");
            m_permBtn->setStyleSheet(
                "QPushButton#permBtn {"
                "  background-color: #1C3A1C;"
                "  border: 1px solid #30D158;"
                "  border-radius: 8px;"
                "  color: #30D158;"
                "  font-size: 12px;"
                "  padding: 10px 16px;"
                "}"
            );
        } else {
            m_statusIcon->setText("⚠");
            m_statusIcon->setStyleSheet("color: #FF9F0A; font-size: 14px;");
            m_statusLabel->setText("未获得权限");
            m_statusLabel->setStyleSheet("color: #98989D; font-size: 12px;");
            m_permBtn->setText("打开系统设置 → 隐私与安全性 → 辅助功能");
            m_permBtn->setStyleSheet(""); // 恢复默认 stylesheet
        }
    }
}

void AccessibilityDialog::mousePressEvent(QMouseEvent *event)
{
    if (event->button() == Qt::LeftButton) {
        m_startPos = event->globalPosition().toPoint();
        event->accept();
    }
}

void AccessibilityDialog::mouseMoveEvent(QMouseEvent *event)
{
    if (event->buttons() & Qt::LeftButton) {
        int distance = (event->globalPosition().toPoint() - m_startPos).manhattanLength();
        if (distance >= QApplication::startDragDistance()) {
            if (window() && window()->windowHandle()) {
                window()->windowHandle()->startSystemMove();
            }
        }
    }
    QWidget::mouseMoveEvent(event);
}
