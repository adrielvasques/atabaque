pragma Singleton
import QtQuick
import AtabaqueStudio

QtObject {
    id: theme

    readonly property bool dark: UiPreferences.darkMode

    // ----- Paleta (devtool, alto contraste; mode-aware) -----
    readonly property color bg:               dark ? "#0a0c0f" : "#f6f7f9"
    readonly property color topbarBg:         dark ? "#0e1217" : "#eef0f3"
    readonly property color ink:              dark ? "#f0f2f5" : "#14181d"
    readonly property color textMuted:        dark ? "#98a1ad" : "#5b636e"
    readonly property color line:             dark ? "#232a33" : "#e3e6ea"
    readonly property color cardBg:           dark ? "#12161c" : "#ffffff"
    readonly property color cardHover:        dark ? "#171c23" : "#f3f5f8"
    readonly property color cardBorderHover:  dark ? "#7a4a2c" : "#e0b9a4"
    readonly property color accent:           dark ? "#ff7a33" : "#c6652e"
    readonly property color accentDark:       dark ? "#ffcaa0" : "#994717"
    readonly property color accentSoft:       dark ? "#2a1d14" : "#fbeadd"
    readonly property color accentSoftBorder: dark ? "#3d2a1c" : "#f0d7c3"
    readonly property color iconBg:           dark ? "#1b212a" : "#fbfafa"
    readonly property color iconBorder:       dark ? "#2a323d" : "#e7e9ec"
    readonly property color fieldBg:          dark ? "#0e1217" : "#ffffff"
    readonly property color fieldBorder:      dark ? "#2a323d" : "#d8dce1"
    readonly property color rowHover:         dark ? "#1a2027" : "#f0f2f5"
    readonly property color hoverSoft:        dark ? "#1e242c" : "#e9ecf0"
    readonly property color codeBg:           dark ? "#0c0f13" : "#fbfbfc"
    readonly property color success:          dark ? "#46c46f" : "#2f8f4e"
    readonly property color danger:           dark ? "#ff6b5a" : "#c0392b"

    // ----- Editor -----
    readonly property color editorToolbarBg:  dark ? "#0e1217" : "#f0f2f5"
    readonly property color gutterBg:         dark ? "#0c0f13" : "#f0f2f5"
    readonly property color gutterText:       dark ? "#5b646f" : "#aab0b8"
    readonly property color selectionBg:      dark ? "#1d2b3a" : "#dcebff"

    // ----- App shell (workspace) -----
    readonly property color railBg:           dark ? "#0e1217" : "#eef0f3"
    readonly property color railActive:       dark ? "#1a2027" : "#e0e4e9"
    readonly property color statusBarBg:      dark ? "#0e1217" : "#eef0f3"

    // ----- Syntax highlighting do XML -----
    readonly property color syntaxTag:    dark ? "#6cb6ff" : "#1f6feb"
    readonly property color syntaxAttr:   dark ? "#d2a8ff" : "#8250df"
    readonly property color syntaxValue:  dark ? "#7ee787" : "#0a7d33"
    readonly property color syntaxText:   dark ? "#e6edf3" : "#14181d"
    readonly property color syntaxPunct:  dark ? "#8b949e" : "#57606a"

    // ----- Tipografia -----
    readonly property string fontFamily: "DejaVu Sans"
    readonly property string monoFamily: "DejaVu Sans Mono"

    // ----- Forma / espacamento -----
    readonly property int radiusCard: 10
    readonly property int radiusMd: 8
    readonly property int radiusSm: 6
    readonly property int radiusPill: 13
    readonly property int contentMaxWidth: 1024
    readonly property int contentWideWidth: 1120
    readonly property int gutter: 32

    // ----- Icones (SVGs proprios em assets/icons/, via provider themeicons) -----
    readonly property var iconNames: [
        "folder", "antenna", "edit", "code", "settings", "file", "xml",
        "home", "back", "next", "play", "clear", "check", "warning",
        "sun", "moon", "chevron",
        "save", "saveas", "plus", "trash", "undo", "redo", "new",
        "addchild", "addsibling", "import", "mark", "copy", "wrap"
    ]

    function iconName(kind) {
        return iconNames.indexOf(kind) >= 0 ? kind : "fallback"
    }

    function icon(kind, size, color) {
        return "image://themeicons/" + iconName(kind) + "/" + size + "/" + String(color).replace("#", "")
    }
}
