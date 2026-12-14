#pragma once

#include <QList>
#include <QObject>
#include <QTimer>

struct SDL_Gamepad;

// Reads every pad through SDL while the app is the active one, and reports presses as keys:
// d-pad and left stick = arrows, south = Select, east = Escape. Never grabs a pad.
class Gamepad : public QObject
{
    Q_OBJECT

public:
    explicit Gamepad(QObject *parent = nullptr);
    ~Gamepad() override;

signals:
    void key(int key, bool down, bool repeat);

private:
    void setActive(bool active);
    void tick();
    quint32 readState();

    bool m_ok = false;
    bool m_armed = false;
    QTimer m_timer;
    QList<SDL_Gamepad *> m_pads;
    quint32 m_held = 0;
    quint32 m_ignore = 0;
    quint32 m_stick = 0;
    int m_repeatBit = -1;
    quint64 m_repeatAt = 0;
};
