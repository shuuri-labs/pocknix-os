#include "host.h"
#include "gamepad.h"

#include <QGuiApplication>
#include <QKeyEvent>
#include <QQuickItem>
#include <QQuickWindow>

Host::Host(QObject *parent)
    : QObject(parent)
{
    qApp->installEventFilter(this);
    m_gamepad = new Gamepad(this);
    connect(m_gamepad, &Gamepad::key, this, &Host::padKey);
}

void Host::padKey(int key, bool down, bool repeat)
{
    QWindow *window = QGuiApplication::focusWindow();
    if (!window)
        return;
    QKeyEvent event(down ? QEvent::KeyPress : QEvent::KeyRelease, key, Qt::NoModifier, QString(), repeat);
    QCoreApplication::sendEvent(window, &event);
}

void Host::setKeyNavigation(bool on)
{
    if (m_keyNavigation == on)
        return;
    m_keyNavigation = on;
    emit keyNavigationChanged();
}

static bool isMoveKey(int key)
{
    return key == Qt::Key_Up || key == Qt::Key_Down || key == Qt::Key_Left || key == Qt::Key_Right;
}

bool Host::eventFilter(QObject *watched, QEvent *event)
{
    switch (event->type()) {
    case QEvent::MouseButtonPress:
    case QEvent::TouchBegin:
    case QEvent::TabletPress:
        setKeyNavigation(false);
        return false;
    case QEvent::KeyPress:
    case QEvent::KeyRelease:
        break;
    default:
        return false;
    }
    auto *window = qobject_cast<QQuickWindow *>(watched);
    if (!window)
        return false;

    auto *key = static_cast<QKeyEvent *>(event);
    const int k = key->key();
    if (event->type() == QEvent::KeyRelease)
        return !key->isAutoRepeat() && swallowRelease(window, k);

    const bool nav = isMoveKey(k) || k == Qt::Key_Select || k == Qt::Key_Escape;
    QQuickItem *focus = window->activeFocusItem();
    const bool typing = focus && (focus->flags() & QQuickItem::ItemAcceptsInputMethod);
    // After a tap the focus is not drawn: the first move or select only shows it, so a press
    // never acts on a control the user cannot see. Escape and a text field's caret always act.
    if (!m_keyNavigation && !typing && (isMoveKey(k) || k == Qt::Key_Select)) {
        setKeyNavigation(true);
        m_presses.insert(k, nullptr);
        return true;
    }
    // typing a digit is no pad use: it would end a tapped touch-only field's focus exemption
    if (!nav) {
        if (!typing)
            setKeyNavigation(true);
        return false;
    }
    setKeyNavigation(true);

    // The focused control and its parents get it first (a slider, caret or list keeps its keys);
    // never a popup, as a modal one accepts every key to block the page behind it.
    for (QQuickItem *item = focus; item && !item->inherits("QQuickPopupItem"); item = item->parentItem()) {
        key->accept();
        QCoreApplication::sendEvent(item, key);
        if (key->isAccepted()) {
            m_presses.insert(k, item);
            return true;
        }
    }
    m_presses.insert(k, nullptr);
    emit navKey(watched, k);
    return true;
}

// A release goes only where its press went: one from a press spent on navigation, or whose
// control lost focus since, would reach whatever has focus now (a sheet's button, say).
bool Host::swallowRelease(QQuickWindow *window, int key)
{
    const auto it = m_presses.constFind(key);
    if (it == m_presses.cend())
        return false;
    const QPointer<QQuickItem> pressed = it.value();
    m_presses.erase(it);
    for (QQuickItem *item = window->activeFocusItem(); pressed && item; item = item->parentItem()) {
        if (item == pressed)
            return false;
    }
    return true;
}
