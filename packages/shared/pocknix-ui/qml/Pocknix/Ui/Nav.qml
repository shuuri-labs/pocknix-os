pragma Singleton
import QtQuick
import Pocknix.Ui

// Arrow keys move focus to the nearest control (an item taking Tab focus; a list at its current
// row) in that direction, inside one scope: the rail, a page or the top sheet.
QtObject {
    // open sheets, newest last: the top one owns focus
    property var sheets: []
    readonly property var topSheet: sheets.length > 0 ? sheets[sheets.length - 1] : null
    // opened and not yet given their initial focus
    property var fresh: []

    function sheetOpened(s) {
        sheets = sheets.filter(x => x !== s).concat([s])
        fresh = fresh.concat([s])
    }
    function sheetClosed(s) {
        sheets = sheets.filter(x => x !== s)
        fresh = fresh.filter(x => x !== s)
    }
    // true once per opening: Qt focuses a popup's first control itself, which may be a Danger one
    function takeFresh(s) {
        const was = fresh.indexOf(s) >= 0
        fresh = fresh.filter(x => x !== s)
        return was
    }

    // no size test: a sheet's layout settles a frame after it opens, when focus is already placed
    function navigable(item) {
        return !!item && item.visible && item.enabled && item.activeFocusOnTab
    }
    function within(item, scope) {
        for (let p = item; p; p = p.parent) {
            if (p === scope)
                return true
        }
        return false
    }
    // the control holding `item` (a SpinBox's text, a list's row), or null
    function owner(item, scope) {
        for (let p = item; p && p !== scope; p = p.parent) {
            if (touchOnly(p))
                return null
            if (navigable(p))
                return p
        }
        return null
    }
    // click focus without Tab (a SpinBox would trap the pad): no pad stop, nor its inner field
    function touchOnly(item) {
        return (item.focusPolicy & Qt.ClickFocus) && !(item.focusPolicy & Qt.TabFocus)
    }
    function targets(scope) {
        const out = []
        const walk = item => {
            for (const c of item.children) {
                if (!c.visible || touchOnly(c))
                    continue
                if (navigable(c))
                    out.push(c)
                else
                    walk(c)
            }
        }
        if (scope)
            walk(scope)
        return out
    }
    // `safe`: where a sheet opens, never on a Danger button
    function first(scope, safe) {
        const all = targets(scope)
        if (!safe)
            return all[0] || null
        return all.find(c => c.kind === Button.Primary) || all.find(c => c.kind !== Button.Danger) || null
    }
    function box(item) {
        const t = item.currentItem ? item.currentItem : item
        return t.mapToItem(null, 0, 0, t.width, t.height)
    }
    function nearest(scope, point) {
        let best = null, dist = Infinity
        for (const c of targets(scope)) {
            const b = box(c)
            const d = Math.hypot(b.x + b.width / 2 - point.x, b.y + b.height / 2 - point.y)
            if (d < dist) {
                dist = d
                best = c
            }
        }
        return best
    }
    // Up/Down: the nearest row first, then the closest control in it. Left/Right stay in the row.
    function move(from, key, scope) {
        const vertical = key === Qt.Key_Up || key === Qt.Key_Down
        const sign = key === Qt.Key_Down || key === Qt.Key_Right ? 1 : -1
        const a = box(from)
        const found = []
        for (const c of targets(scope)) {
            if (c === from)
                continue
            const b = box(c)
            const main = sign * (vertical ? (b.y + b.height / 2) - (a.y + a.height / 2)
                                          : (b.x + b.width / 2) - (a.x + a.width / 2))
            const cross = Math.abs(vertical ? (b.x + b.width / 2) - (a.x + a.width / 2)
                                            : (b.y + b.height / 2) - (a.y + a.height / 2))
            if (vertical ? main > Math.min(a.height, b.height) / 2
                         : main > 0 && cross < Math.max(a.height, b.height) / 2)
                found.push({ c: c, main: main, cross: cross })
        }
        if (found.length === 0)
            return null
        if (!vertical)
            return found.reduce((x, y) => y.main < x.main ? y : x).c
        const row = Math.min(...found.map(f => f.main)) + Theme.touchTarget / 2
        return found.filter(f => f.main <= row).reduce((x, y) => y.cross < x.cross ? y : x).c
    }
}
