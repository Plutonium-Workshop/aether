import QtQuick
import Quickshell.Io
import "../../core"
import "../../ui"
import "../../services"

// Settings: 960x680 panel capped at 92vw x 88vh. Live apply through Config.update
// (atomic write, backup, validation). Left rail becomes a horizontal strip on
// narrow panels. Diagnostics are real checks, never simulated state.
Item {
    id: root
    anchors.fill: parent
    focus: true

    property string category: "appearance"
    property string _pendingDate: ""
    property string _pendingLockPath: ""
    property bool confirmClearClipboard: false
    property string hypridleState: "Checking…"
    property string lockerState: "Checking…"

    readonly property var categories: [
        { key: "appearance", label: "Appearance", icon: "palette" },
        { key: "typography", label: "Typography", icon: "type" },
        { key: "animations", label: "Animations", icon: "play" },
        { key: "desktop", label: "Desktop", icon: "monitor" },
        { key: "lock", label: "Lock screen", icon: "lock" },
        { key: "system", label: "System", icon: "settings" }
    ]

    readonly property string notice: {
        if (Config.saveError && Config.saveError.length > 0) return Config.saveError;
        if (Config.loadWarning && Config.loadWarning.length > 0) return Config.loadWarning;
        if (Config.warnings && Config.warnings.length > 0) return Config.warnings.join(" ");
        if (Config.readOnlyConfig) return "Configuration is read-only because it was written by a newer Aether version.";
        return "";
    }

    readonly property string categoryTitle: {
        for (var i = 0; i < root.categories.length; i++) {
            if (root.categories[i].key === root.category) return root.categories[i].label;
        }
        return "Settings";
    }

    function hasModule(name) {
        return (Config.desktop.barModules || []).indexOf(name) >= 0;
    }

    function toggleModule(name, on) {
        var canonical = ["workspaces", "clock", "status"];
        var current = Config.desktop.barModules || [];
        var next = [];
        for (var i = 0; i < canonical.length; i++) {
            var m = canonical[i];
            var enabled = (m === name) ? on : (current.indexOf(m) >= 0);
            if (enabled) next.push(m);
        }
        Config.update("desktop.barModules", next);
    }

    function removeFavorite(id) {
        LauncherService.toggleFavorite(id);
    }

    Component.onCompleted: {
        dateField.inputItem.text = Config.lock.dateFormat;
        lockPathField.inputItem.text = Config.lock.wallpaper;
        root.forceActiveFocus();
        diagnosticsProc.exec(["sh", "-c",
            "printf 'hypridle=%s\\nlocker=%s\\n' \"$(pgrep -x hypridle >/dev/null 2>&1 && echo active || echo not-running)\" \"$(systemctl --user is-active aether-lock.service 2>/dev/null || echo inactive)\""]);
    }

    Connections {
        target: Config
        function onChanged() {
            // Keep text fields in sync after reset or external config updates.
            if (dateField.inputItem.text !== Config.lock.dateFormat) dateField.inputItem.text = Config.lock.dateFormat;
            if (lockPathField.inputItem.text !== Config.lock.wallpaper) lockPathField.inputItem.text = Config.lock.wallpaper;
        }
    }

    Keys.onPressed: (event) => {
        if (event.key === Qt.Key_Escape) {
            UiState.backFromSettings();
            event.accepted = true;
        }
    }

    Timer {
        id: dateDebounce
        interval: 450
        repeat: false
        onTriggered: {
            var trimmed = root._pendingDate.trim();
            if (trimmed.length > 0) Config.update("lock.dateFormat", trimmed);
        }
    }

    Timer {
        id: lockPathDebounce
        interval: 450
        repeat: false
        onTriggered: {
            Config.update("lock.wallpaper", root._pendingLockPath.trim());
        }
    }

    Timer {
        id: clipboardConfirmTimer
        interval: 4000
        repeat: false
        onTriggered: root.confirmClearClipboard = false
    }

    Process {
        id: diagnosticsProc
        stdout: StdioCollector {
            id: diagnosticsOut
            onStreamFinished: {
                var lines = String(diagnosticsOut.text || "").split(/\r?\n/);
                for (var i = 0; i < lines.length; i++) {
                    var line = lines[i];
                    if (line.indexOf("hypridle=") === 0) root.hypridleState = line.slice(9).trim();
                    else if (line.indexOf("locker=") === 0) root.lockerState = line.slice(7).trim();
                }
            }
        }
    }

    FileView {
        id: lockHelperFile
        path: Config.home + "/.local/bin/aether-lock-request"
        blockLoading: true
        printErrors: false
    }

    FileView {
        id: hypridleConfFile
        path: Config.configDir.replace(/\/aether$/, "") + "/hypr/hypridle.conf"
        blockLoading: true
        printErrors: false
    }

    Rectangle {
        id: panel
        anchors.horizontalCenter: parent.horizontalCenter
        y: Math.max(54, Math.round((root.height - height) / 2))
        width: Math.max(360, Math.min(Spacing.settingsWidth, root.width * 0.92))
        height: Math.min(Spacing.settingsHeight, root.height * 0.88)

        readonly property bool compact: width < 720

        radius: Shape.radiusXl
        color: Theme.panelFill
        border.width: 1
        border.color: Theme.borderSubtle
        antialiasing: true

        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.AllButtons
            onWheel: (wheel) => wheel.accepted = true
        }

        Item {
            id: panelHeader
            x: 20
            y: 16
            width: panel.width - 40
            height: 36

            SectionHeader {
                id: headerTitle
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                text: "Settings"
                level: "heading"
            }

            Text {
                anchors.left: headerTitle.right
                anchors.leftMargin: 10
                anchors.right: headerButtons.left
                anchors.rightMargin: 8
                anchors.verticalCenter: parent.verticalCenter
                text: root.categoryTitle
                textFormat: Text.PlainText
                color: Theme.textMuted
                font.family: Typography.uiFamily
                font.pixelSize: Typography.caption
                elide: Text.ElideRight
            }


            Row {
                id: headerButtons
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                spacing: 6

                TextButton {
                    text: "Reset section"
                    icon: "rotate-ccw"
                    variant: "ghost"
                    implicitHeight: 32
                    enabled: !Config.readOnlyConfig
                    onClicked: Config.resetSection(root.category)
                }

                TextButton {
                    text: "Done"
                    icon: "check"
                    variant: "primary"
                    implicitHeight: 32
                    onClicked: UiState.backFromSettings()
                }
            }
        }

        Item {
            id: mainArea
            x: 16
            y: 60
            width: panel.width - 32
            height: panel.height - 76

            // Left rail (regular width)
            Item {
                id: rail
                visible: !panel.compact
                x: 0
                y: 0
                width: 196
                height: mainArea.height

                Column {
                    width: parent.width
                    spacing: 4

                    Repeater {
                        model: root.categories

                        TextButton {
                            required property var modelData
                            width: rail.width
                            implicitHeight: 40
                            text: modelData.label
                            icon: modelData.icon
                            variant: "ghost"
                            selected: root.category === modelData.key
                            onClicked: root.category = modelData.key
                        }
                    }
                }
            }

            // Horizontal category strip (compact width)
            Flickable {
                id: compactStrip
                visible: panel.compact
                x: 0
                y: 0
                width: mainArea.width
                height: 40
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                contentWidth: compactRow.width
                contentHeight: 36
                flickableDirection: Flickable.HorizontalFlick

                Row {
                    id: compactRow
                    spacing: 4

                    Repeater {
                        model: root.categories

                        TextButton {
                            required property var modelData
                            implicitHeight: 36
                            text: modelData.label
                            icon: modelData.icon
                            variant: "ghost"
                            selected: root.category === modelData.key
                            onClicked: root.category = modelData.key
                        }
                    }
                }
            }

            Flickable {
                id: contentFlick
                x: panel.compact ? 0 : 204
                y: panel.compact ? 48 : 0
                width: panel.compact ? mainArea.width : mainArea.width - 204
                height: panel.compact ? mainArea.height - 48 : mainArea.height
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                contentWidth: width
                contentHeight: contentColumn.height

                Column {
                    id: contentColumn
                    width: contentFlick.width - 10
                    spacing: 18

                    // Notice banner (load warnings, save errors, read-only)
                    Rectangle {
                        visible: root.notice.length > 0
                        width: parent.width
                        height: noticeText.implicitHeight + 20
                        radius: Shape.radiusSm
                        color: Theme.errorContainer
                        border.width: 1
                        border.color: Theme.error
                        antialiasing: true

                        Text {
                            id: noticeText
                            x: 10
                            y: 10
                            width: parent.width - 20
                            text: root.notice
                            textFormat: Text.PlainText
                            color: Theme.errorOnContainer
                            font.family: Typography.uiFamily
                            font.pixelSize: Typography.caption
                            lineHeight: Typography.captionLine
                            wrapMode: Text.WordWrap
                            Accessible.role: Accessible.AlertMessage
                            Accessible.name: root.notice
                        }
                    }

                    // ================= Appearance =================
                    Column {
                        visible: root.category === "appearance"
                        width: parent.width
                        spacing: 14

                        SectionHeader { text: "Appearance"; level: "heading" }

                        Column {
                            width: parent.width
                            spacing: 6

                            Text {
                                text: "Accent"
                                textFormat: Text.PlainText
                                color: Theme.textPrimary
                                font.family: Typography.uiFamily
                                font.pixelSize: Typography.body
                                font.weight: Typography.weightMedium
                            }

                            Text {
                                width: parent.width
                                text: "Frost is the default accent. Signal is a fixed red preset. Dynamic derives a contrast-checked accent from the current wallpaper and falls back to Frost when no usable color is found."
                                textFormat: Text.PlainText
                                color: Theme.textSecondary
                                font.family: Typography.uiFamily
                                font.pixelSize: Typography.caption
                                lineHeight: Typography.captionLine
                                wrapMode: Text.WordWrap
                            }

                            SegmentedControl {
                                width: parent.width
                                options: [
                                    { value: "frost", label: "Frost" },
                                    { value: "signal", label: "Signal" },
                                    { value: "dynamic", label: "Dynamic" }
                                ]
                                currentValue: Config.appearance.accentMode
                                label: "Accent mode"
                                onSelected: (value) => Config.update("appearance.accentMode", value)
                            }

                            Text {
                                width: parent.width
                                text: Theme.dynamicActive
                                    ? "Dynamic accent is active."
                                    : (Config.appearance.accentMode === "dynamic"
                                        ? "Dynamic accent is unavailable for this wallpaper; Frost is used."
                                        : "Fixed accent preset is active.")
                                textFormat: Text.PlainText
                                color: Theme.textMuted
                                font.family: Typography.uiFamily
                                font.pixelSize: Typography.caption
                            }
                        }

                        Column {
                            width: parent.width
                            spacing: 6

                            Text {
                                text: "Wallpaper"
                                textFormat: Text.PlainText
                                color: Theme.textPrimary
                                font.family: Typography.uiFamily
                                font.pixelSize: Typography.body
                                font.weight: Typography.weightMedium
                            }

                            Text {
                                width: parent.width
                                text: Config.appearance.wallpaper
                                textFormat: Text.PlainText
                                color: Theme.textSecondary
                                font.family: Typography.monoFamily
                                font.pixelSize: Typography.meta
                                elide: Text.ElideMiddle
                            }

                            Text {
                                width: parent.width
                                text: "Fit"
                                textFormat: Text.PlainText
                                color: Theme.textSecondary
                                font.family: Typography.uiFamily
                                font.pixelSize: Typography.label
                            }

                            SegmentedControl {
                                width: parent.width
                                options: [
                                    { value: "fill", label: "Fill" },
                                    { value: "fit", label: "Fit" },
                                    { value: "center", label: "Center" }
                                ]
                                currentValue: Config.appearance.wallpaperFit
                                label: "Wallpaper fit"
                                onSelected: (value) => Config.update("appearance.wallpaperFit", value)
                            }

                            TextButton {
                                text: "Open wallpaper picker"
                                icon: "image"
                                variant: "secondary"
                                onClicked: UiState.open("wallpaper")
                            }
                        }

                        SettingSliderRow {
                            width: parent.width
                            title: "Surface opacity"
                            description: "Text-bearing panels never become more transparent than 88%."
                            from: 0.88
                            to: 1.0
                            value: Config.appearance.surfaceOpacity
                            valueText: Math.round(Config.appearance.surfaceOpacity * 100) + "%"
                            onCommitted: (value) => Config.update("appearance.surfaceOpacity", Math.round(value * 100) / 100)
                        }

                        SettingToggleRow {
                            width: parent.width
                            title: "Reduce motion"
                            description: "Removes animations and looping indicators. State feedback stays immediate."
                            checked: Config.appearance.reducedMotion
                            onToggled: (value) => Config.update("appearance.reducedMotion", value)
                        }

                        Text {
                            width: parent.width
                            text: "Theme: Midnight (built-in). Aether uses one fixed dark theme with token-driven surfaces."
                            textFormat: Text.PlainText
                            color: Theme.textMuted
                            font.family: Typography.uiFamily
                            font.pixelSize: Typography.caption
                            wrapMode: Text.WordWrap
                        }
                    }

                    // ================= Typography =================
                    Column {
                        visible: root.category === "typography"
                        width: parent.width
                        spacing: 14

                        SectionHeader { text: "Typography"; level: "heading" }

                        SettingSliderRow {
                            width: parent.width
                            title: "Type scale"
                            description: "Scales font sizes and line heights, including the lock screen. Spacing and layout do not scale."
                            from: 0.85
                            to: 1.25
                            value: Config.typography.scale
                            valueText: Number(Config.typography.scale).toFixed(2) + "×"
                            onCommitted: (value) => Config.update("typography.scale", Math.round(value * 100) / 100)
                        }

                        Column {
                            width: parent.width
                            spacing: 8

                            SectionHeader { text: "Bundled fonts"; level: "meta" }

                            Row {
                                width: parent.width
                                spacing: 12

                                Text {
                                    width: 120
                                    text: "Interface"
                                    textFormat: Text.PlainText
                                    color: Theme.textSecondary
                                    font.family: Typography.uiFamily
                                    font.pixelSize: Typography.label
                                }

                                Text {
                                    text: "Inter"
                                    textFormat: Text.PlainText
                                    color: Theme.textPrimary
                                    font.family: Typography.uiFamily
                                    font.pixelSize: Typography.label
                                }
                            }

                            Row {
                                width: parent.width
                                spacing: 12

                                Text {
                                    width: 120
                                    text: "Monospace"
                                    textFormat: Text.PlainText
                                    color: Theme.textSecondary
                                    font.family: Typography.uiFamily
                                    font.pixelSize: Typography.label
                                }

                                Text {
                                    text: "JetBrains Mono"
                                    textFormat: Text.PlainText
                                    color: Theme.textPrimary
                                    font.family: Typography.monoFamily
                                    font.pixelSize: Typography.label
                                }
                            }

                            Row {
                                width: parent.width
                                spacing: 12

                                Text {
                                    width: 120
                                    text: "Display numerals"
                                    textFormat: Text.PlainText
                                    color: Theme.textSecondary
                                    font.family: Typography.uiFamily
                                    font.pixelSize: Typography.label
                                }

                                Text {
                                    text: "Doto"
                                    textFormat: Text.PlainText
                                    color: Theme.textPrimary
                                    font.family: Typography.displayFamily
                                    font.pixelSize: Typography.label
                                }
                            }

                            Text {
                                width: parent.width
                                text: "Aether bundles three typefaces for predictable rendering. Font families are read from configuration; changing to an unbundled family requires that font to be installed on the system."
                                textFormat: Text.PlainText
                                color: Theme.textMuted
                                font.family: Typography.uiFamily
                                font.pixelSize: Typography.caption
                                lineHeight: Typography.captionLine
                                wrapMode: Text.WordWrap
                            }
                        }
                    }

                    // ================= Animations =================
                    Column {
                        visible: root.category === "animations"
                        width: parent.width
                        spacing: 14

                        SectionHeader { text: "Animations"; level: "heading" }

                        SettingToggleRow {
                            width: parent.width
                            title: "Enable animations"
                            description: "Panel fades, hover washes, toasts and lock-screen transitions use short token durations."
                            checked: Config.animations.enabled
                            onToggled: (value) => Config.update("animations.enabled", value)
                        }

                        SettingToggleRow {
                            width: parent.width
                            title: "Reduce motion"
                            description: "Same switch as Appearance → Reduce motion. It disables animations and looping indicators."
                            checked: Config.appearance.reducedMotion
                            onToggled: (value) => Config.update("appearance.reducedMotion", value)
                        }

                        Text {
                            width: parent.width
                            text: "When either switch turns motion off, hover and focus feedback remains immediate and no looping indicator runs."
                            textFormat: Text.PlainText
                            color: Theme.textMuted
                            font.family: Typography.uiFamily
                            font.pixelSize: Typography.caption
                            wrapMode: Text.WordWrap
                        }
                    }

                    // ================= Desktop =================
                    Column {
                        visible: root.category === "desktop"
                        width: parent.width
                        spacing: 14

                        SectionHeader { text: "Desktop"; level: "heading" }

                        Column {
                            width: parent.width
                            spacing: 2

                            SectionHeader { text: "Bar modules"; level: "meta" }

                            SettingToggleRow {
                                width: parent.width
                                title: "Workspaces"
                                description: "Workspace markers with the active workspace numbered."
                                checked: root.hasModule("workspaces")
                                onToggled: (value) => root.toggleModule("workspaces", value)
                            }

                            SettingToggleRow {
                                width: parent.width
                                title: "Clock"
                                description: "Center clock. Selecting it opens the calendar."
                                checked: root.hasModule("clock")
                                onToggled: (value) => root.toggleModule("clock", value)
                            }

                            SettingToggleRow {
                                width: parent.width
                                title: "Status cluster"
                                description: "Network, Bluetooth, volume, battery, notifications and settings indicators."
                                checked: root.hasModule("status")
                                onToggled: (value) => root.toggleModule("status", value)
                            }
                        }

                        SettingToggleRow {
                            width: parent.width
                            title: "Show seconds in bar clock"
                            description: "Adds dot-matrix seconds to the top bar clock."
                            checked: Config.desktop.showSeconds
                            onToggled: (value) => Config.update("desktop.showSeconds", value)
                        }

                        SettingSliderRow {
                            width: parent.width
                            title: "Recent applications remembered"
                            description: "Number of recently launched applications used when ranking launcher results."
                            from: 0
                            to: 20
                            value: Config.desktop.launcherRecentCount
                            valueText: String(Config.desktop.launcherRecentCount)
                            onCommitted: (value) => Config.update("desktop.launcherRecentCount", Math.max(0, Math.min(20, Math.round(value))))
                        }

                        Column {
                            width: parent.width
                            spacing: 6

                            SectionHeader { text: "Launcher favorites"; level: "meta" }

                            Text {
                                visible: (Config.desktop.launcherFavorites || []).length === 0
                                width: parent.width
                                text: "No favorites yet. Use the star button on a launcher result to pin an application."
                                textFormat: Text.PlainText
                                color: Theme.textMuted
                                font.family: Typography.uiFamily
                                font.pixelSize: Typography.caption
                                wrapMode: Text.WordWrap
                            }

                            Repeater {
                                model: Config.desktop.launcherFavorites || []

                                Rectangle {
                                    id: favRow
                                    required property string modelData
                                    width: contentColumn.width
                                    height: 38
                                    radius: Shape.radiusSm
                                    color: Theme.surfaceBase
                                    border.width: 1
                                    border.color: Theme.borderSubtle
                                    antialiasing: true

                                    Icon {
                                        anchors.left: parent.left
                                        anchors.leftMargin: 10
                                        anchors.verticalCenter: parent.verticalCenter
                                        name: "star"
                                        size: 15
                                        color: Theme.accentPrimary
                                    }

                                    Text {
                                        anchors.left: parent.left
                                        anchors.leftMargin: 34
                                        anchors.right: removeFavButton.left
                                        anchors.rightMargin: 8
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: favRow.modelData
                                        textFormat: Text.PlainText
                                        color: Theme.textPrimary
                                        font.family: Typography.monoFamily
                                        font.pixelSize: Typography.meta
                                        elide: Text.ElideMiddle
                                    }

                                    IconButton {
                                        id: removeFavButton
                                        anchors.right: parent.right
                                        anchors.rightMargin: 2
                                        anchors.verticalCenter: parent.verticalCenter
                                        buttonSize: 32
                                        iconSize: 15
                                        icon: "x"
                                        label: "Remove " + favRow.modelData + " from favorites"
                                        tooltip: "Remove favorite"
                                        onClicked: root.removeFavorite(favRow.modelData)
                                    }
                                }
                            }
                        }
                    }

                    // ================= Lock screen =================
                    Column {
                        visible: root.category === "lock"
                        width: parent.width
                        spacing: 14

                        SectionHeader { text: "Lock screen"; level: "heading" }

                        Text {
                            width: parent.width
                            text: "Lock screen settings are read when the screen locks. Changes apply at the next lock."
                            textFormat: Text.PlainText
                            color: Theme.textMuted
                            font.family: Typography.uiFamily
                            font.pixelSize: Typography.caption
                            wrapMode: Text.WordWrap
                        }

                        SettingToggleRow {
                            width: parent.width
                            title: "24-hour clock"
                            description: "Use 24-hour time on the lock screen clock."
                            checked: Config.lock.use24Hour
                            onToggled: (value) => Config.update("lock.use24Hour", value)
                        }

                        SettingToggleRow {
                            width: parent.width
                            title: "Show seconds"
                            description: "Show dot-matrix seconds beside the lock screen clock."
                            checked: Config.lock.showSeconds
                            onToggled: (value) => Config.update("lock.showSeconds", value)
                        }

                        Column {
                            width: parent.width
                            spacing: 4

                            Text {
                                text: "Date format"
                                textFormat: Text.PlainText
                                color: Theme.textPrimary
                                font.family: Typography.uiFamily
                                font.pixelSize: Typography.body
                                font.weight: Typography.weightMedium
                            }

                            TextField {
                                id: dateField
                                width: parent.width
                                placeholderText: "dddd, d MMMM"
                                label: "Lock screen date format"
                                maxLength: 60
                                onTextEdited: (text) => {
                                    root._pendingDate = text;
                                    dateDebounce.restart();
                                }
                            }

                            Text {
                                width: parent.width
                                text: "Qt date pattern, for example dddd, d MMMM or ddd d MMM."
                                textFormat: Text.PlainText
                                color: Theme.textSecondary
                                font.family: Typography.uiFamily
                                font.pixelSize: Typography.caption
                                wrapMode: Text.WordWrap
                            }
                        }

                        SettingSliderRow {
                            width: parent.width
                            title: "Clock scale"
                            description: "Scales the lock clock between 0.85× and 1.15×. The clock still shrinks to fit the output."
                            from: 0.85
                            to: 1.15
                            value: Config.lock.clockScale
                            valueText: Number(Config.lock.clockScale).toFixed(2) + "×"
                            onCommitted: (value) => Config.update("lock.clockScale", Math.round(value * 100) / 100)
                        }

                        Column {
                            width: parent.width
                            spacing: 6

                            SectionHeader { text: "Lock wallpaper"; level: "meta" }

                            SegmentedControl {
                                width: parent.width
                                options: [
                                    { value: "theme", label: "Desktop wallpaper" },
                                    { value: "custom", label: "Custom image" }
                                ]
                                currentValue: Config.lock.wallpaperSource
                                label: "Lock wallpaper source"
                                onSelected: (value) => Config.update("lock.wallpaperSource", value)
                            }

                            TextField {
                                id: lockPathField
                                visible: Config.lock.wallpaperSource === "custom"
                                width: parent.width
                                placeholderText: "Absolute path or file:// URL to an image"
                                label: "Custom lock wallpaper path"
                                showClear: true
                                onTextEdited: (text) => {
                                    root._pendingLockPath = text;
                                    lockPathDebounce.restart();
                                }
                            }

                            Text {
                                visible: Config.lock.wallpaperSource === "custom"
                                width: parent.width
                                text: "Custom lock wallpaper is read directly from the path you provide. If it cannot be loaded the lock screen uses an opaque gradient fallback."
                                textFormat: Text.PlainText
                                color: Theme.textMuted
                                font.family: Typography.uiFamily
                                font.pixelSize: Typography.caption
                                lineHeight: Typography.captionLine
                                wrapMode: Text.WordWrap
                            }
                        }

                        SettingSliderRow {
                            width: parent.width
                            title: "Lock dim"
                            description: "Optional darkening between the base scrim and the reading veil (0–30%)."
                            from: 0
                            to: 0.3
                            value: Config.lock.dim
                            valueText: Math.round(Config.lock.dim * 100) + "%"
                            onCommitted: (value) => Config.update("lock.dim", Math.round(value * 100) / 100)
                        }

                        SettingToggleRow {
                            width: parent.width
                            title: "Show battery on lock screen"
                            description: "Optional read-only battery line in the bottom-left corner. Hidden when no battery is present."
                            checked: !!(Config.lock.optionalInfo && Config.lock.optionalInfo.battery)
                            onToggled: (value) => Config.update("lock.optionalInfo.battery", value)
                        }
                    }

                    // ================= System =================
                    Column {
                        visible: root.category === "system"
                        width: parent.width
                        spacing: 14

                        SectionHeader { text: "System"; level: "heading" }

                        Column {
                            width: parent.width
                            spacing: 2

                            SectionHeader { text: "Notifications"; level: "meta" }

                            SettingToggleRow {
                                width: parent.width
                                title: "Do not disturb"
                                description: "Suppresses toast popups. Notifications are still kept in the rail until dismissed."
                                checked: NotificationService.dnd
                                onToggled: (value) => NotificationService.setDnd(value)
                            }

                            SettingToggleRow {
                                width: parent.width
                                title: "Notification previews"
                                description: "When off, toasts and the rail show the application name without summary, body or action labels."
                                checked: NotificationService.previews
                                onToggled: (value) => NotificationService.setPreviews(value)
                            }
                        }

                        Column {
                            width: parent.width
                            spacing: 2

                            SectionHeader { text: "Clipboard"; level: "meta" }

                            SettingToggleRow {
                                width: parent.width
                                title: "Capture clipboard history"
                                description: "Watches text and image clipboard selections with wl-paste and stores them through cliphist."
                                checked: ClipboardService.enabled
                                enabled: ClipboardService.available
                                onToggled: (value) => ClipboardService.setEnabled(value)
                            }

                            SettingSliderRow {
                                width: parent.width
                                title: "History limit"
                                description: "Older entries beyond this limit are removed after a refresh."
                                from: 5
                                to: 500
                                value: ClipboardService.limit
                                valueText: ClipboardService.limit + " entries"
                                onCommitted: (value) => Config.update("system.clipboardLimit", Math.max(5, Math.min(500, Math.round(value))))
                            }

                            SettingToggleRow {
                                width: parent.width
                                title: "Clear clipboard history on log out, restart and shut down"
                                description: "Runs cliphist wipe before ending the session. Suspend and screen lock keep history."
                                checked: Config.system.clipboardClearOnLogout
                                onToggled: (value) => Config.update("system.clipboardClearOnLogout", value)
                            }

                            Row {
                                width: parent.width
                                spacing: 8

                                TextButton {
                                    text: root.confirmClearClipboard ? "Confirm clear all" : "Clear clipboard history"
                                    icon: "trash-2"
                                    variant: root.confirmClearClipboard ? "danger" : "secondary"
                                    enabled: ClipboardService.available && !root.confirmClearClipboard
                                    onClicked: {
                                        root.confirmClearClipboard = true;
                                        clipboardConfirmTimer.restart();
                                    }
                                }

                                TextButton {
                                    visible: root.confirmClearClipboard
                                    text: "Cancel"
                                    variant: "ghost"
                                    onClicked: {
                                        root.confirmClearClipboard = false;
                                        clipboardConfirmTimer.stop();
                                    }
                                }

                                TextButton {
                                    visible: root.confirmClearClipboard
                                    text: "Clear now"
                                    variant: "danger"
                                    onClicked: {
                                        root.confirmClearClipboard = false;
                                        clipboardConfirmTimer.stop();
                                        ClipboardService.clearAll();
                                    }
                                }
                            }

                            Text {
                                visible: ClipboardService.lastError.length > 0
                                width: parent.width
                                text: ClipboardService.lastError
                                textFormat: Text.PlainText
                                color: Theme.error
                                font.family: Typography.uiFamily
                                font.pixelSize: Typography.caption
                                wrapMode: Text.WordWrap
                            }
                        }

                        Column {
                            width: parent.width
                            spacing: 2

                            SectionHeader { text: "Night light"; level: "meta" }

                            SettingSliderRow {
                                width: parent.width
                                title: "Night light temperature"
                                description: "Warmth applied through hyprsunset when night light is on (2500 K warmest, 6500 K neutral)."
                                from: 2500
                                to: 6500
                                value: Config.system.nightLightTemperature
                                valueText: Config.system.nightLightTemperature + " K"
                                onCommitted: (value) => NightLightService.setTemperature(value)
                            }
                        }

                        Column {
                            width: parent.width
                            spacing: 2

                            SectionHeader { text: "Power"; level: "meta" }

                            Text {
                                width: parent.width
                                text: "Battery status, power profiles and power actions are available in the Control Center and the Power menu, where the running services and session manager can be verified."
                                textFormat: Text.PlainText
                                color: Theme.textSecondary
                                font.family: Typography.uiFamily
                                font.pixelSize: Typography.caption
                                lineHeight: Typography.captionLine
                                wrapMode: Text.WordWrap
                            }
                        }

                        Column {
                            width: parent.width
                            spacing: 8

                            SectionHeader { text: "Diagnostics"; level: "meta" }

                            Rectangle {
                                width: parent.width
                                height: diagnosticsColumn.implicitHeight + 24
                                radius: Shape.radiusSm
                                color: Theme.surfaceBase
                                border.width: 1
                                border.color: Theme.borderSubtle
                                antialiasing: true

                                Column {
                                    id: diagnosticsColumn
                                    x: 12
                                    y: 12
                                    width: parent.width - 24
                                    spacing: 8

                                    Text {
                                        width: parent.width
                                        text: "Locker service: " + root.lockerState
                                            + (lockHelperFile.loaded ? " · lock helper present" : " · lock helper not found at ~/.local/bin/aether-lock-request")
                                        textFormat: Text.PlainText
                                        color: (root.lockerState === "active" && lockHelperFile.loaded) ? Theme.success : Theme.warning
                                        font.family: Typography.uiFamily
                                        font.pixelSize: Typography.caption
                                        wrapMode: Text.WordWrap
                                    }

                                    Text {
                                        width: parent.width
                                        text: "hypridle: " + root.hypridleState
                                            + (hypridleConfFile.loaded ? " · config present" : " · config not found at ~/.config/hypr/hypridle.conf")
                                        textFormat: Text.PlainText
                                        color: (root.hypridleState === "active" && hypridleConfFile.loaded) ? Theme.success : Theme.warning
                                        font.family: Typography.uiFamily
                                        font.pixelSize: Typography.caption
                                        wrapMode: Text.WordWrap
                                    }

                                    Text {
                                        width: parent.width
                                        text: "Notifications: " + NotificationService.serverStatus
                                            + (NotificationService.diagnostic.length > 0 ? " — " + NotificationService.diagnostic : "")
                                        textFormat: Text.PlainText
                                        color: NotificationService.ownershipConflict ? Theme.warning : Theme.textSecondary
                                        font.family: Typography.uiFamily
                                        font.pixelSize: Typography.caption
                                        wrapMode: Text.WordWrap
                                    }

                                    Text {
                                        width: parent.width
                                        text: "Brightness: " + (BrightnessService.available
                                            ? "available (" + BrightnessService.device + ")"
                                            : (BrightnessService.checking ? "checking…" : BrightnessService.unavailableReason))
                                        textFormat: Text.PlainText
                                        color: BrightnessService.available ? Theme.success : Theme.textSecondary
                                        font.family: Typography.uiFamily
                                        font.pixelSize: Typography.caption
                                        wrapMode: Text.WordWrap
                                    }

                                    Text {
                                        width: parent.width
                                        text: "Night light: " + (NightLightService.available
                                            ? "hyprsunset available"
                                            : (NightLightService.checked ? NightLightService.unavailableReason : "checking…"))
                                        textFormat: Text.PlainText
                                        color: NightLightService.available ? Theme.success : Theme.textSecondary
                                        font.family: Typography.uiFamily
                                        font.pixelSize: Typography.caption
                                        wrapMode: Text.WordWrap
                                    }

                                    Text {
                                        width: parent.width
                                        text: "Clipboard: " + (ClipboardService.available
                                            ? ClipboardService.statusText + " · " + ClipboardService.items.length + " entries"
                                            : (ClipboardService.checked ? ClipboardService.unavailableReason : "checking…"))
                                        textFormat: Text.PlainText
                                        color: ClipboardService.available ? Theme.success : Theme.textSecondary
                                        font.family: Typography.uiFamily
                                        font.pixelSize: Typography.caption
                                        wrapMode: Text.WordWrap
                                    }

                                    Text {
                                        width: parent.width
                                        text: "Config file: " + Config.configPath
                                            + (Config.readOnlyConfig ? " (read-only)" : "")
                                        textFormat: Text.PlainText
                                        color: Theme.textMuted
                                        font.family: Typography.monoFamily
                                        font.pixelSize: Typography.meta
                                        elide: Text.ElideMiddle
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
