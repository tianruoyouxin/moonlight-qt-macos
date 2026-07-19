#ifndef KEYBLOCKER_H
#define KEYBLOCKER_H

#include <QObject>

class keyblocker
{
public:
    keyblocker();
    static void startBlocking();
    static void stopBlocking();

};

#endif // KEYBLOCKER_H
