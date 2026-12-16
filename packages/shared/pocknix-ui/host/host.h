#pragma once

#include <QHash>
#include <QObject>
#include <QPointer>
#include <QQuickItem>
#include <QtQml/qqmlregistration.h>

class Gamepad;

// Arrow keys, Escape and Select that no control used come back as navKey(), which Pocknix.Ui
// spends on moving focus; the pad arrives as those same keys.
class Host : public QObject
{
    Q_OBJECT
    QML_ELEMENT
    QML_SINGLETON
    Q_PROPERTY(bool gamescope READ gamescope CONSTANT)
    // true from a key or pad press until the next tap or click: the focus ring shows only then
    Q_PROPERTY(bool keyNavigation READ keyNavigation NOTIFY keyNavigationChanged)

public:
    explicit Host(QObject *parent = nullptr);

    bool gamescope() const { return qEnvironmentVariableIsSet("GAMESCOPE_WAYLAND_DISPLAY"); }
    bool keyNavigation() const { return m_keyNavigation; }

    // what a pad press sends to the focused window
    Q_INVOKABLE void padKey(int key, bool down, bool repeat = false);

signals:
    void keyNavigationChanged();
    void navKey(QObject *window, int key);

protected:
    bool eventFilter(QObject *watched, QEvent *event) override;

private:
    void setKeyNavigation(bool on);
    bool swallowRelease(QQuickWindow *window, int key);

    bool m_keyNavigation = false;
    Gamepad *m_gamepad = nullptr;
    // per key, the control its last press went to; null = the press was spent on navigation
    QHash<int, QPointer<QQuickItem>> m_presses;
};
