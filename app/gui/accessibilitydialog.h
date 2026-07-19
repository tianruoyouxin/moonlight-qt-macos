#ifndef ACCESSIBILITYDIALOG_H
#define ACCESSIBILITYDIALOG_H

#include <QWidget>
#include <QPushButton>
#include <QLabel>
#include <QTimer>

class AccessibilityDialog : public QWidget
{
    Q_OBJECT

public:
    explicit AccessibilityDialog(QWidget *parent = nullptr);
    ~AccessibilityDialog();

    /** 检查辅助功能权限（静态，无需实例化） */
    static bool isAccessibilityAuthorized();

protected:
    void mousePressEvent(QMouseEvent *event) override;
    void mouseMoveEvent(QMouseEvent *event) override;

private slots:
    void updateStatus();

private:
    QPushButton *m_permBtn;
    QPushButton *m_restartBtn;
    QPushButton *m_closeBtn;
    QLabel *m_statusIcon;
    QLabel *m_statusLabel;
    QTimer *m_timer;
    QPoint m_startPos;
    bool m_permissionGranted;
};

#endif // ACCESSIBILITYDIALOG_H
