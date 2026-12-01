pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import "lib/i18n.mjs" as I

// The shell's language for every component (Settings' rows, headers,
// buttons and choices translate their own text through I18n.t): the
// catalogue for LANGUAGE/LANG from shell/qml/i18n, as Translations.qml.
// Text with no translation yet stays English, so a partly translated
// shell is always complete.
Singleton {
    id: i18n
    readonly property string language: I.pick(Quickshell.env("LANGUAGE"), Quickshell.env("LANG"))
    // Arabic and Hebrew: every window lays out right to left (Mirroring.qml).
    readonly property bool rtl: I.rtl(language)
    property var catalogue: ({})
    function t(text, args) { return I.t(catalogue, text, args) }

    FileView {
        path: i18n.language ? Quickshell.shellDir + "/i18n/" + i18n.language + ".json" : ""
        onLoaded: { try { i18n.catalogue = JSON.parse(text()) } catch (e) { i18n.catalogue = ({}) } }
    }
}
