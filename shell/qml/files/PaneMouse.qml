import QtQuick
import "../lib/files.mjs" as F

// The mouse over a pane's items (inside the view's content, so it scrolls
// with it): click, Ctrl/Shift click, double click to open, middle click for a
// new tab, right click for the menu, a rubber band from empty space, and
// dragging the selection to another pane, tab, the sidebar or another app.
MouseArea {
    id: area
    property var pane
    property var view
    acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton | Qt.BackButton | Qt.ForwardButton
    preventStealing: true
    hoverEnabled: false

    property point pressAt
    property int pressIndex: -1
    property bool banding: false
    property var bandBase: []
    drag.target: pressIndex >= 0 ? dragProxy : null
    drag.threshold: 8

    readonly property bool details: pane.view === "details"
    function indexAt(x, y) {
        if (details) { const i = Math.floor(y / view.rowHeight); return i >= 0 && i < pane.rows.length ? i : -1 }
        const col = Math.floor(x / view.cellWidth), row = Math.floor(y / view.cellHeight);
        if (col >= pane.columns) return -1;
        const i = row * pane.columns + col;
        return i >= 0 && i < pane.rows.length ? i : -1;
    }
    function rectOf(i) {
        if (details) return Qt.rect(0, i * view.rowHeight, view.width, view.rowHeight);
        return Qt.rect((i % pane.columns) * view.cellWidth + 4, Math.floor(i / pane.columns) * view.cellHeight + 4, view.cellWidth - 8, view.cellHeight - 8);
    }

    onPressed: mouse => {
        pane.forceActiveFocus();
        pane.focusedPane();
        if (mouse.button === Qt.BackButton) { pane.goBack(); return }
        if (mouse.button === Qt.ForwardButton) { pane.goForward(); return }
        const i = indexAt(mouse.x, mouse.y);
        pressAt = Qt.point(mouse.x, mouse.y);
        if (mouse.button === Qt.RightButton) {
            if (i >= 0 && !pane.selectedMap[pane.rows[i].path]) pane.clickAt(i, 0);
            if (i < 0) pane.clearSelection();
            const p = mapToItem(null, mouse.x, mouse.y);
            pane.menuRequested(i >= 0 ? pane.rows[i] : null, p.x, p.y);
            return;
        }
        if (mouse.button === Qt.MiddleButton) { if (i >= 0 && pane.rows[i].isDir) pane.open(pane.rows[i], true); return }
        // A press on a chosen item keeps the selection (it may be dragged); else the click chooses.
        if (i >= 0 && pane.selectedMap[pane.rows[i].path] && !(mouse.modifiers & (Qt.ControlModifier | Qt.ShiftModifier))) pressIndex = i;
        else { pane.clickAt(i, mouse.modifiers); pressIndex = i >= 0 && pane.selectedMap[pane.rows[i].path] ? i : -1 }
        if (i < 0) { banding = true; bandBase = mouse.modifiers & Qt.ControlModifier ? pane.selectedIndexes() : []; band.x = mouse.x; band.y = mouse.y; band.width = 0; band.height = 0 }
        dragProxy.x = mouse.x; dragProxy.y = mouse.y;
    }
    onPositionChanged: mouse => {
        if (!banding) return;
        const x0 = Math.min(pressAt.x, mouse.x), y0 = Math.min(pressAt.y, mouse.y);
        band.x = x0; band.y = y0; band.width = Math.abs(mouse.x - pressAt.x); band.height = Math.abs(mouse.y - pressAt.y);
        const hit = bandBase.slice();
        for (let i = 0; i < pane.rows.length; i++) {
            const r = rectOf(i);
            if (r.x < band.x + band.width && r.x + r.width > band.x && r.y < band.y + band.height && r.y + r.height > band.y && !hit.includes(i)) hit.push(i);
        }
        pane.selectIndexes(hit);
        // Scroll while the band reaches the edge.
        const vy = mouse.y - view.contentY;
        if (vy > view.height - 10) view.contentY = Math.min(view.contentHeight - view.height, view.contentY + 12);
        else if (vy < 10) view.contentY = Math.max(0, view.contentY - 12);
    }
    onReleased: mouse => {
        if (pressIndex >= 0 && !dragProxy.Drag.active && mouse.button === Qt.LeftButton && Math.abs(mouse.x - pressAt.x) < 4 && Math.abs(mouse.y - pressAt.y) < 4)
            pane.clickAt(pressIndex, mouse.modifiers);     // a plain click on a chosen item: just that one
        banding = false; band.width = 0; band.height = 0; pressIndex = -1;
    }
    onDoubleClicked: mouse => {
        if (mouse.button !== Qt.LeftButton) return;
        const i = indexAt(mouse.x, mouse.y);
        if (i >= 0) pane.open(pane.rows[i], false);
        else if (pane.mode === "folder") pane.goUp();     // double click on empty space: up, as in Dolphin
    }
    onWheel: wheel => {
        if (wheel.modifiers & Qt.ControlModifier) { pane.zoomBy(wheel.angleDelta.y > 0 ? 0.1 : -0.1); wheel.accepted = true }
        else wheel.accepted = false;
    }

    Rectangle {
        id: band
        visible: area.banding && width > 2
        color: Qt.rgba(0.49, 0.42, 1, 0.14); border.color: Qt.rgba(0.53, 0.66, 1, 0.8); radius: 4
    }
    // What leaves the window when items are dragged: the paths as a uri-list.
    Item {
        id: dragProxy
        width: 1; height: 1
        Drag.active: area.drag.active
        Drag.dragType: Drag.Automatic
        Drag.supportedActions: Qt.CopyAction | Qt.MoveAction
        Drag.proposedAction: Qt.MoveAction
        Drag.mimeData: ({ "text/uri-list": F.uriList(area.pane.targets()) })
        Drag.onDragFinished: { area.pressIndex = -1 }
    }
}
