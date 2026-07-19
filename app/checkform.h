#ifndef CHECKFORM_H
#define CHECKFORM_H

#include <QDialog>
#include <QWidget>

class CheckForm : public QWidget
{
    Q_OBJECT

public:
    explicit CheckForm(QWidget *parent = nullptr);
    ~CheckForm();

    void hidetitle();
    void resizeEvent(QResizeEvent *event);
    bool isScreenRecordingAuthorized();
    bool isAccessibilityAuthorized();
    //    bool eventFilter(QObject *o, QEvent *e);
    void mousePressEvent(QMouseEvent *event);
    void mouseMoveEvent(QMouseEvent *event);
    void closeEvent(QCloseEvent *event);
    QPushButton *btnAcc;
    QPushButton *btnScr;
    QPushButton *btnRestart;
    QPushButton *btnClose;
    QPoint m_startPos;
    void restartApplication();

private slots:

    void updateStatus();

private:
    QTimer *m_timer;
};

#endif // CHECKFORM_H
