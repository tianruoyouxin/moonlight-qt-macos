#ifndef MACKEYBOARD_H
#define MACKEYBOARD_H

class mackeyboard
{
public:
    mackeyboard();
    static void sendCtrlArrow(bool leftArrow);
    static void simulateCtrlShiftEsc();
    static void sendCtrlLeft();
    static void sendCtrlRight();
    static void sendShiftAltV();
    static void sendShiftAltC();
    static void sendCtrlC();

};

#endif // MACKEYBOARD_H
