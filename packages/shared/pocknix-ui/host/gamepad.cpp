#include "gamepad.h"

#include <QGuiApplication>
#include <cstdlib>

#include <SDL3/SDL.h>

namespace {
enum Bit { Up, Down, Left, Right, Confirm, Back, Count };
const int keys[Count] = { Qt::Key_Up, Qt::Key_Down, Qt::Key_Left, Qt::Key_Right, Qt::Key_Select, Qt::Key_Escape };
constexpr quint32 directions = (1u << Up) | (1u << Down) | (1u << Left) | (1u << Right);
constexpr quint64 repeatDelayMs = 400;
constexpr quint64 repeatIntervalMs = 100;
// The stick counts as a direction past 60% and lets go under 35%, so resting noise never moves focus.
constexpr int stickOn = 32767 * 60 / 100;
constexpr int stickOff = 32767 * 35 / 100;
}

Gamepad::Gamepad(QObject *parent)
    : QObject(parent)
{
    // evdev only, over any SDL variable Steam exports: SDL's HIDAPI drivers send the pad their own
    // commands (lizard mode off), which would fight Steam and InputPlumber over the controller.
    SDL_SetHintWithPriority(SDL_HINT_JOYSTICK_HIDAPI, "0", SDL_HINT_OVERRIDE);
    SDL_SetHint(SDL_HINT_NO_SIGNAL_HANDLERS, "1");
    // no SDL window to be in front of: the active-app gate below decides
    SDL_SetHintWithPriority(SDL_HINT_JOYSTICK_ALLOW_BACKGROUND_EVENTS, "1", SDL_HINT_OVERRIDE);
    m_ok = SDL_Init(SDL_INIT_GAMEPAD);
    if (!m_ok) {
        qWarning("pocknix-ui: no gamepad input: %s", SDL_GetError());
        return;
    }
    m_timer.setInterval(16);
    connect(&m_timer, &QTimer::timeout, this, &Gamepad::tick);
    connect(qGuiApp, &QGuiApplication::applicationStateChanged, this,
            [this](Qt::ApplicationState state) { setActive(state == Qt::ApplicationActive); });
    setActive(QGuiApplication::applicationState() == Qt::ApplicationActive);
}

Gamepad::~Gamepad()
{
    if (!m_ok)
        return;
    for (SDL_Gamepad *pad : std::as_const(m_pads))
        SDL_CloseGamepad(pad);
    SDL_Quit();
}

// Unfocused (desktop mode, a game in front) the pad belongs to whatever has focus.
void Gamepad::setActive(bool active)
{
    if (!active) {
        m_timer.stop();
        return;
    }
    // A button already down was pressed for something else: it counts again once released.
    m_armed = false;
    m_repeatBit = -1;
    m_timer.start();
}

quint32 Gamepad::readState()
{
    quint32 state = 0;
    int x = 0, y = 0;
    for (SDL_Gamepad *pad : std::as_const(m_pads)) {
        const auto pressed = [pad](SDL_GamepadButton b) { return SDL_GetGamepadButton(pad, b); };
        if (pressed(SDL_GAMEPAD_BUTTON_DPAD_UP))
            state |= 1u << Up;
        if (pressed(SDL_GAMEPAD_BUTTON_DPAD_DOWN))
            state |= 1u << Down;
        if (pressed(SDL_GAMEPAD_BUTTON_DPAD_LEFT))
            state |= 1u << Left;
        if (pressed(SDL_GAMEPAD_BUTTON_DPAD_RIGHT))
            state |= 1u << Right;
        if (pressed(SDL_GAMEPAD_BUTTON_SOUTH))
            state |= 1u << Confirm;
        if (pressed(SDL_GAMEPAD_BUTTON_EAST))
            state |= 1u << Back;
        const int px = SDL_GetGamepadAxis(pad, SDL_GAMEPAD_AXIS_LEFTX);
        const int py = SDL_GetGamepadAxis(pad, SDL_GAMEPAD_AXIS_LEFTY);
        if (std::abs(px) > std::abs(x))
            x = px;
        if (std::abs(py) > std::abs(y))
            y = py;
    }

    // One stick direction at a time: it holds while its own axis stays past 60%, so a diagonal
    // cannot flicker between two; rolling off it onto another switches.
    const int along = m_stick & (1u << Left) ? -x : m_stick & (1u << Right) ? x : m_stick & (1u << Up) ? -y : y;
    const bool holds = m_stick && along > stickOn;
    if (!holds && (std::abs(x) > stickOn || std::abs(y) > stickOn))
        m_stick = std::abs(x) > std::abs(y) ? 1u << (x < 0 ? Left : Right) : 1u << (y < 0 ? Up : Down);
    else if (std::abs(x) < stickOff && std::abs(y) < stickOff)
        m_stick = 0;
    return state | m_stick;
}

void Gamepad::tick()
{
    SDL_Event event;
    while (SDL_PollEvent(&event)) {
        if (event.type == SDL_EVENT_GAMEPAD_ADDED) {
            if (SDL_Gamepad *pad = SDL_OpenGamepad(event.gdevice.which))
                m_pads.append(pad);
        } else if (event.type == SDL_EVENT_GAMEPAD_REMOVED) {
            if (SDL_Gamepad *pad = SDL_GetGamepadFromID(event.gdevice.which)) {
                m_pads.removeAll(pad);
                SDL_CloseGamepad(pad);
            }
        }
    }

    const quint32 state = readState();
    if (!m_armed) {
        m_held = state;
        m_ignore = state;
        m_armed = true;
        return;
    }
    const quint64 now = SDL_GetTicks();
    const quint32 changed = state ^ m_held;
    for (int bit = 0; bit < Count; ++bit) {
        const quint32 mask = 1u << bit;
        if (!(changed & mask))
            continue;
        const bool down = state & mask;
        if (m_ignore & mask) {
            if (!down)
                m_ignore &= ~mask;
            continue;
        }
        emit key(keys[bit], down, false);
        if (down && (mask & directions)) {
            m_repeatBit = bit;
            m_repeatAt = now + repeatDelayMs;
        } else if (!down && bit == m_repeatBit) {
            // another direction still held takes the repeat over
            m_repeatBit = -1;
            for (int other = 0; other < Count; ++other) {
                if ((directions & state & ~m_ignore) & (1u << other)) {
                    m_repeatBit = other;
                    m_repeatAt = now + repeatDelayMs;
                    break;
                }
            }
        }
    }
    if (m_repeatBit >= 0 && (state & (1u << m_repeatBit)) && now >= m_repeatAt) {
        emit key(keys[m_repeatBit], true, true);
        m_repeatAt = now + repeatIntervalMs;
    }
    m_held = state;
}
