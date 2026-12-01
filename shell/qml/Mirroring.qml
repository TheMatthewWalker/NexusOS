import QtQuick

// A window laid out right to left when the shell's language is written that
// way (Arabic, Hebrew): its rows, anchors, lists and text alignment mirror,
// through LayoutMirroring on the window's content and everything in it.
// Each window has one: Mirroring { item: <window id>.contentItem }.
QtObject {
    property Item item
    readonly property Binding mirror: Binding { target: item; property: "LayoutMirroring.enabled"; value: I18n.rtl }
    readonly property Binding inherit: Binding { target: item; property: "LayoutMirroring.childrenInherit"; value: true }
}
