import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.UPower
import "../core"
import "../ui"
import "../core/lib/Layout.js" as LayoutLib

// Full-bleed lock layout for one output. Every surface renders the complete
// composition from LockService; there is no primary/secondary output split.
Item {
    id: root

    property var screenInfo: null
    property int phase: 0

    // Focus stays on the field when input is available; otherwise the surface
    // receives keys so Escape or Enter still work while authenticating.
    focus: LockService.sessionSecure && !LockService.inputEnabled
    activeFocusOnTab: false

    readonly property bool use24Hour: Config.lock.use24Hour
    readonly property bool showSeconds: Config.lock.showSeconds
    readonly property real typeScale: Typography.scale
    readonly property string dateString: Format.dateText(clock.date, Config.lock.dateFormat)
    readonly property var metrics: LayoutLib.lockMetrics({
        width: Math.max(1, width),
        height: Math.max(1, height),
        typeScale: typeScale,
        clockScale: Config.lock.clockScale,
        dateText: dateString,
        use24Hour: use24Hour,
        showSeconds: showSeconds,
        authPresent: true
    })

    readonly property var clockParts: Format.clockParts(clock.hours, clock.minutes, use24Hour)
    readonly property string secondsString: Format.pad2(clock.seconds)

    SystemClock {
        id: clock
        precision: SystemClock.Seconds
    }

    // ---- Wallpaper ---------------------------------------------------------
    readonly property string lockWallpaperConfig: {
        var l = Config.lock;
        if (l.wallpaperSource === "custom" && l.wallpaper && l.wallpaper.length > 0) return l.wallpaper;
        var w = Config.appearance.wallpaper;
        return (w && w.length > 0) ? w : "assets/wallpaper/aether-default.png";
    }
    readonly property string wallpaperPath: resolvePath(lockWallpaperConfig)
    readonly property string wallpaperUrl: fileUrl(wallpaperPath)
    readonly property string fit: Config.appearance.wallpaperFit || "fill"

    function resolvePath(path) {
        if (!path) return "";
        var p = String(path);
        if (p.indexOf("file://") === 0) {
            try {
                return decodeURIComponent(p.slice(7));
            } catch (e) {
                return p.slice(7);
            }
        }
        if (p.charAt(0) === "/") return p;
        try {
            return Quickshell.shellPath(p);
        } catch (e) {
            return p;
        }
    }

    function fileUrl(path) {
        if (!path) return "";
        var parts = String(path).split("/");
        for (var i = 0; i < parts.length; i++) parts[i] = encodeURIComponent(parts[i]);
        return "file://" + parts.join("/");
    }

    // Opaque fallback gradient; never transparent while locked.
    Rectangle {
        anchors.fill: parent
        color: Theme.bgCanvas
    }

    Rectangle {
        anchors.fill: parent
        gradient: Gradient {
            GradientStop { position: 0.0; color: Theme.lockFallbackTop }
            GradientStop { position: 1.0; color: Theme.lockFallbackBottom }
        }
    }

    Image {
        id: wallpaperImage
        anchors.fill: parent
        source: root.wallpaperUrl
        asynchronous: false
        cache: false
        smooth: true
        mipmap: true
        visible: status === Image.Ready
        fillMode: root.fit === "fill"
            ? Image.PreserveAspectCrop
            : (root.fit === "fit" ? Image.PreserveAspectFit : Image.Pad)
        horizontalAlignment: Image.AlignHCenter
        verticalAlignment: Image.AlignVCenter
        sourceSize: root.fit === "center"
            ? Qt.size(0, 0)
            : Qt.size(Math.max(1, Math.round(root.width)), Math.max(1, Math.round(root.height)))
    }

    // ---- Readability veils -------------------------------------------------
    // Base scrim: 0.30 top, 0.26 middle, 0.56 bottom.
    Rectangle {
        anchors.fill: parent
        gradient: Gradient {
            GradientStop { position: 0.0; color: Theme.alpha(Theme.bgCanvas, 0.30) }
            GradientStop { position: 0.5; color: Theme.alpha(Theme.bgCanvas, 0.26) }
            GradientStop { position: 1.0; color: Theme.alpha(Theme.bgCanvas, 0.56) }
        }
    }

    // Optional user dim sits above the base scrim and below the reading veil.
    Rectangle {
        anchors.fill: parent
        visible: Config.lock.dim > 0
        color: Theme.alpha(Theme.bgCanvas, Config.lock.dim)
    }

    // Reading veil: left plateau 0.62, then linear fade to 0 at the right edge.
    // The plateau is recomputed from the measured column; compact widths use 0.62 uniformly.
    Rectangle {
        anchors.fill: parent
        visible: !root.uniformVeil
        gradient: Gradient {
            GradientStop { position: 0.0; color: Theme.alpha(Theme.bgCanvas, 0.62) }
            GradientStop { position: Math.min(1.0, root.plateauWidth / Math.max(1, root.width)); color: Theme.alpha(Theme.bgCanvas, 0.62) }
            GradientStop { position: 1.0; color: Theme.alpha(Theme.bgCanvas, 0.0) }
        }
    }

    Rectangle {
        anchors.fill: parent
        visible: root.uniformVeil
        color: Theme.alpha(Theme.bgCanvas, 0.62)
    }

    // ---- Content -----------------------------------------------------------
    Item {
        id: contentRoot
        anchors.fill: parent

        // Wordmark (decorative)
        Row {
            id: wordmarkRow
            x: root.metrics.margin
            y: root.metrics.wordmarkTop
            spacing: 6
            Accessible.ignored: true

            Icon {
                family: "aether"
                name: "mark"
                size: 12
                color: Theme.lockSecondary
                anchors.verticalCenter: parent.verticalCenter
            }
            Text {
                text: "AETHER"
                textFormat: Text.PlainText
                color: Theme.lockSecondary
                font.family: Typography.monoFamily
                font.pixelSize: Typography.meta
                font.weight: Typography.weightMedium
                font.letterSpacing: Typography.meta * Typography.trackingWordmark
                anchors.verticalCenter: parent.verticalCenter
            }
        }

        Column {
            id: readingColumn
            x: root.metrics.margin
            y: root.metrics.groupTop
            width: Math.max(1, root.width - 2 * root.metrics.margin)
            spacing: 0

            // Clock row: minutes in Inter Light, seconds in Doto.
            Item {
                id: clockBlock
                width: clockRow.width
                height: clockRow.height

                Item {
                    id: clockRow
                    width: timeText.implicitWidth + ((root.showSeconds || !root.use24Hour)
                        ? 16 + Math.max(root.showSeconds ? secondsText.implicitWidth : 0, !root.use24Hour ? ampmText.implicitWidth : 0)
                        : 0)
                    height: timeText.implicitHeight

                    Text {
                        id: timeText
                        text: root.clockParts.time
                        textFormat: Text.PlainText
                        color: Theme.lockPrimary
                        font.family: Typography.uiFamily
                        font.pixelSize: root.metrics.clockSize
                        font.weight: Typography.weightLight
                        font.letterSpacing: root.metrics.clockSize * -0.035
                        font.features: ({ "tnum": 1 })
                        lineHeight: 0.94
                    }

                    Text {
                        id: ampmText
                        visible: !root.use24Hour
                        anchors.left: timeText.right
                        anchors.leftMargin: 16
                        y: root.showSeconds ? 0 : (timeText.implicitHeight - implicitHeight - Math.round(root.metrics.clockSize * 0.04))
                        text: root.clockParts.period
                        textFormat: Text.PlainText
                        color: Theme.lockSecondary
                        font.family: Typography.monoFamily
                        font.pixelSize: Math.max(10, Math.round(root.metrics.clockSize * 0.13))
                        font.weight: Typography.weightMedium
                        font.letterSpacing: Math.max(10, Math.round(root.metrics.clockSize * 0.13)) * 0.06
                    }

                    Text {
                        id: secondsText
                        visible: root.showSeconds
                        anchors.left: timeText.right
                        anchors.leftMargin: 16
                        anchors.bottom: timeText.bottom
                        anchors.bottomMargin: Math.round(root.metrics.clockSize * 0.07)
                        text: root.secondsString
                        textFormat: Text.PlainText
                        color: Theme.accentPrimary
                        font.family: Typography.displayFamily
                        font.pixelSize: root.metrics.secondsSize
                        font.weight: Typography.weightSemiBold
                        lineHeight: 1.0
                    }
                }
            }

            Item { width: 1; height: 12 }

            Text {
                id: dateText
                width: Math.min(Math.max(1, root.width - 2 * root.metrics.margin), Math.max(root.metrics.authWidth, implicitWidth))
                text: root.dateString
                textFormat: Text.PlainText
                color: Theme.lockSecondary
                font.family: Typography.uiFamily
                font.pixelSize: root.metrics.dateSize
                font.weight: Typography.weightMedium
                lineHeight: 1.35
                wrapMode: Text.WordWrap
                elide: Text.ElideNone
            }

            Item { width: 1; height: 10 }

            Row {
                id: dotRule
                spacing: 5
                Accessible.ignored: true

                Repeater {
                    model: 3
                    Rectangle {
                        width: 4
                        height: 4
                        radius: 2
                        color: index === 0 ? Theme.accentPrimary : Theme.lockDotInactive
                        antialiasing: true
                    }
                }
            }

            Item { width: 1; height: 28 }

            // Inline authentication line
            Item {
                id: fieldWrap
                width: root.metrics.authWidth
                height: root.metrics.authHeight

                // Focus ring: 2 px outer ring with a 2 px dark gap.
                Rectangle {
                    anchors.fill: parent
                    anchors.margins: -4
                    radius: Shape.lockFieldRadius + 4
                    color: "transparent"
                    border.width: 2
                    border.color: LockService.hasError ? Theme.lockError : Theme.accentPrimary
                    visible: lockInput.activeFocus && LockService.sessionSecure
                    antialiasing: true
                    z: 2
                }

                Rectangle {
                    anchors.fill: parent
                    radius: Shape.lockFieldRadius
                    color: Theme.lockFieldFill
                    border.width: 1
                    border.color: LockService.hasError
                        ? Theme.lockError
                        : (lockInput.activeFocus ? Theme.accentPrimary : Theme.lockFieldBorder)
                    antialiasing: true
                }

                Text {
                    anchors.left: parent.left
                    anchors.leftMargin: 14
                    anchors.right: submitButton.left
                    anchors.rightMargin: 8
                    anchors.verticalCenter: parent.verticalCenter
                    text: LockService.promptText
                    textFormat: Text.PlainText
                    color: Theme.lockSecondary
                    font.family: Typography.uiFamily
                    font.pixelSize: Typography.bodyL
                    elide: Text.ElideRight
                    visible: lockInput.text.length === 0 && !lockInput.preeditText
                    Accessible.ignored: true
                }

                TextInput {
                    id: lockInput
                    anchors.left: parent.left
                    anchors.leftMargin: 14
                    anchors.right: submitButton.left
                    anchors.rightMargin: 8
                    anchors.top: parent.top
                    anchors.bottom: parent.bottom
                    verticalAlignment: TextInput.AlignVCenter
                    color: Theme.lockPrimary
                    selectionColor: Theme.accentPrimary
                    selectedTextColor: Theme.accentOn
                    font.family: Typography.uiFamily
                    font.pixelSize: Typography.bodyL
                    font.weight: Typography.weightRegular
                    echoMode: LockService.promptVisible ? TextInput.Normal : TextInput.Password
                    passwordCharacter: "•"
                    maximumLength: 1024
                    selectByMouse: false
                    clip: true
                    focus: LockService.sessionSecure && LockService.inputEnabled
                    activeFocusOnTab: false
                    enabled: LockService.sessionSecure && LockService.inputEnabled
                    cursorVisible: activeFocus && enabled
                    inputMethodHints: LockService.promptVisible
                        ? Qt.ImhNone
                        : (Qt.ImhHiddenText | Qt.ImhNoPredictiveText | Qt.ImhNoAutoUppercase)
                    Accessible.role: Accessible.EditableText
                    Accessible.name: "Password"
                    Accessible.description: LockService.statusText

                    Component.onCompleted: {
                        lockInput.text = LockService.draft;
                        lockInput.forceActiveFocus();
                    }

                    Connections {
                        target: LockService
                        function onDraftChanged() {
                            if (lockInput.text !== LockService.draft) lockInput.text = LockService.draft;
                        }
                        function onInputEnabledChanged() {
                            if (LockService.inputEnabled) lockInput.forceActiveFocus();
                        }
                        function onSessionSecureChanged() {
                            if (LockService.sessionSecure && LockService.inputEnabled) lockInput.forceActiveFocus();
                        }
                    }

                    onTextEdited: {
                        LockService.setDraft(lockInput.text);
                    }

                    Keys.priority: Keys.BeforeItem
                    Keys.onPressed: (event) => {
                        if (event.key === Qt.Key_Escape) {
                            LockService.escape();
                            event.accepted = true;
                            return;
                        }
                        if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                            LockService.submit();
                            event.accepted = true;
                            return;
                        }
                        var mods = event.modifiers;
                        var blockCombo = false;
                        if (mods & Qt.ControlModifier) {
                            blockCombo = event.key === Qt.Key_V || event.key === Qt.Key_C
                                || event.key === Qt.Key_X || event.key === Qt.Key_Insert;
                        }
                        if ((mods & Qt.ShiftModifier) && (event.key === Qt.Key_Insert || event.key === Qt.Key_Delete)) {
                            blockCombo = true;
                        }
                        if (blockCombo) {
                            event.accepted = true;
                        }
                    }
                }

                // Submit control: 36x36 inside the field, enabled only when submittable.
                Item {
                    id: submitButton
                    width: 36
                    height: 36
                    anchors.right: parent.right
                    anchors.rightMargin: 3
                    anchors.verticalCenter: parent.verticalCenter
                    Accessible.role: Accessible.Button
                    Accessible.name: "Unlock"
                    Accessible.onPressAction: if (LockService.canSubmit) LockService.submit()

                    Rectangle {
                        anchors.fill: parent
                        radius: Shape.radiusSm
                        color: submitArea.pressed ? Theme.pressedWash
                            : (submitArea.containsMouse && LockService.canSubmit ? Theme.hoverWash : "transparent")
                        antialiasing: true
                    }

                    Icon {
                        anchors.centerIn: parent
                        name: "arrow-right"
                        size: 18
                        color: LockService.canSubmit ? Theme.accentPrimary : Theme.textDisabled
                    }

                    MouseArea {
                        id: submitArea
                        anchors.fill: parent
                        hoverEnabled: true
                        enabled: LockService.canSubmit
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            lockInput.forceActiveFocus();
                            LockService.submit();
                        }
                    }
                }

            }

            Item { width: 1; height: 8 }

            // Status line: error icon + text, or Checking…/Locked.
            Item {
                id: statusWrap
                width: root.metrics.authWidth
                height: statusContent.height

                Item {
                    id: statusContent
                    width: parent.width
                    height: Math.max(normalRow.visible ? normalRow.height : 0, errorRow.visible ? errorRow.height : 0)

                    Row {
                        id: normalRow
                        visible: !LockService.hasError
                        width: parent.width
                        spacing: 6

                        Row {
                            id: activityDots
                            visible: LockService.authenticating && !Motion.reduced
                            spacing: 4
                            anchors.verticalCenter: parent.verticalCenter

                            Repeater {
                                model: 3
                                Rectangle {
                                    width: 3
                                    height: 3
                                    radius: 2
                                    color: Theme.lockSecondary
                                    opacity: (root.phase % 3) === index ? 1.0 : 0.25
                                    antialiasing: true
                                }
                            }
                        }

                        Text {
                            width: normalRow.width - (activityDots.visible ? activityDots.width + 6 : 0)
                            text: LockService.statusText
                            textFormat: Text.PlainText
                            color: Theme.lockSecondary
                            font.family: Typography.uiFamily
                            font.pixelSize: Typography.caption
                            lineHeight: 1.35
                            wrapMode: Text.WordWrap
                        }
                    }

                    Row {
                        id: errorRow
                        visible: LockService.hasError
                        width: parent.width
                        spacing: 6

                        Icon {
                            name: "triangle-alert"
                            size: 14
                            color: Theme.lockError
                            anchors.top: parent.top
                            anchors.topMargin: 2
                        }

                        Text {
                            width: errorRow.width - 20
                            text: LockService.statusText
                            textFormat: Text.PlainText
                            color: Theme.lockError
                            font.family: Typography.uiFamily
                            font.pixelSize: Typography.caption
                            lineHeight: 1.35
                            wrapMode: Text.WordWrap
                        }
                    }
                }
            }

            Item {
                width: 1
                height: LockService.showRetry ? 12 : 0
            }

            Rectangle {
                id: retryButton
                visible: LockService.showRetry
                width: retryLabel.implicitWidth + 32
                height: 36
                radius: Shape.radiusSm
                color: retryArea.pressed ? Theme.alpha(Theme.accentPrimary, 0.22) : Theme.accentContainer
                border.width: retryButton.activeFocus ? 2 : 1
                border.color: retryButton.activeFocus ? Theme.focus : Theme.alpha(Theme.accentPrimary, 0.55)
                antialiasing: true
                activeFocusOnTab: LockService.showRetry
                Accessible.role: Accessible.Button
                Accessible.name: "Try again"
                Accessible.onPressAction: if (LockService.showRetry) LockService.retry()

                Text {
                    id: retryLabel
                    anchors.centerIn: parent
                    text: "Try again"
                    textFormat: Text.PlainText
                    color: Theme.accentOnContainer
                    font.family: Typography.uiFamily
                    font.pixelSize: Typography.label
                    font.weight: Typography.weightMedium
                }

                MouseArea {
                    id: retryArea
                    anchors.fill: parent
                    hoverEnabled: true
                    enabled: retryButton.visible
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        retryButton.forceActiveFocus();
                        LockService.retry();
                    }
                }

                Keys.onPressed: (event) => {
                    if (event.key === Qt.Key_Space || event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                        LockService.retry();
                        event.accepted = true;
                    }
                }
            }
        }

        // Optional information line (battery only in v1; hidden if unavailable).
        Row {
            id: infoLine
            x: root.metrics.margin
            y: root.height - root.metrics.infoBottom - height
            spacing: 6
            visible: root.infoText.length > 0
            opacity: LockService.sessionSecure ? 1.0 : 0.0
            Accessible.role: Accessible.StaticText
            Accessible.name: root.infoText

            Behavior on opacity {
                NumberAnimation { duration: Motion.lockEnter; easing.type: Motion.easeOutCubic }
            }

            Rectangle {
                width: 5
                height: 5
                radius: 2
                color: Theme.accentPrimary
                anchors.verticalCenter: parent.verticalCenter
                antialiasing: true
            }

            Text {
                text: root.infoText
                textFormat: Text.PlainText
                color: Theme.lockSecondary
                font.family: Typography.monoFamily
                font.pixelSize: Typography.meta
                font.weight: Typography.weightMedium
            }
        }
    }

    // ---- Optional battery indicator (read-only UPower) ---------------------
    readonly property var batteryDevice: {
        var disp = UPower.displayDevice;
        if (disp && disp.isLaptopBattery && disp.ready) return disp;
        var model = UPower.devices;
        var list = [];
        if (model) {
            if (model.values !== undefined) list = model.values;
            else if (Array.isArray(model)) list = model;
        }
        for (var i = 0; i < list.length; i++) {
            var d = list[i];
            if (d && d.isLaptopBattery && d.ready) return d;
        }
        return null;
    }
    readonly property string infoText: {
        if (!Config.lock.optionalInfo || !Config.lock.optionalInfo.battery) return "";
        if (!root.batteryDevice) return "";
        var state = "";
        try {
            state = String(UPowerDeviceState.toString(root.batteryDevice.state));
        } catch (e) {
            state = "";
        }
        return Format.lockBatteryLine(Number(root.batteryDevice.percentage), state);
    }

    // ---- Measured reading column and plateau -------------------------------
    readonly property real measuredColumnWidth: {
        var w = 388; // auth field + focus ring minimum when the field is present
        w = Math.max(w, root.metrics.authWidth + 8);
        w = Math.max(w, clockRow.width);
        w = Math.max(w, Math.min(dateText.implicitWidth, Math.max(1, root.width - 2 * root.metrics.margin)));
        w = Math.max(w, wordmarkRow.width);
        w = Math.max(w, statusWrap.width);
        w = Math.max(w, infoLine.width);
        return w;
    }
    readonly property real rawPlateauWidth: root.metrics.margin + root.measuredColumnWidth + 24
    readonly property bool uniformVeil: root.metrics.compact || root.rawPlateauWidth >= root.width * 0.80
    readonly property real plateauWidth: root.uniformVeil ? root.width : root.rawPlateauWidth

    Keys.onPressed: (event) => {
        if (!LockService.sessionSecure) return;
        if (event.key === Qt.Key_Escape) {
            LockService.escape();
            event.accepted = true;
        } else if ((event.key === Qt.Key_Return || event.key === Qt.Key_Enter) && LockService.showRetry) {
            LockService.retry();
            event.accepted = true;
        }
    }

    // Three-dot activity loop only while authenticating; stops under reduced motion.
    Timer {
        interval: 300
        repeat: true
        running: LockService.authenticating && !Motion.reduced
        onTriggered: root.phase = (root.phase + 1) % 3
    }

    NumberAnimation {
        id: enterAnim
        target: contentRoot
        property: "opacity"
        to: 1.0
        duration: Motion.lockEnter
        easing.type: Motion.easeOutCubic
    }

    Component.onCompleted: {
        if (!Motion.reduced) {
            contentRoot.opacity = 0.86;
            enterAnim.start();
        }
        if (LockService.inputEnabled) lockInput.forceActiveFocus();
    }
}
