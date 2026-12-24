import QtQuick
import "../../core"
import "../../ui"
import "../../services"

// Control center: real PipeWire audio, NetworkManager Wi-Fi, BlueZ Bluetooth,
// UPower battery, power profiles, brightness, night light and notification modes.
Item {
    id: root
    anchors.fill: parent
    focus: true

    property var pendingNetwork: null
    property var savedAttempt: null
    property bool showPsk: false
    property bool pskReady: false
    property bool connecting: false

    readonly property real panelHeight: Math.min(root.height - 82, 720)

    function promptPsk(network) {
        root.pendingNetwork = network;
        root.showPsk = true;
        root.pskReady = false;
        root.connecting = false;
        pskField.text = "";
        Qt.callLater(function () { pskField.inputItem.forceActiveFocus(); });
    }

    function handleNetwork(network) {
        if (!network || root.connecting) return;
        NetworkService.clearError();
        if (network.connected) {
            NetworkService.disconnect(network);
            return;
        }
        root.savedAttempt = null;
        if (NetworkService.requiresPassphrase(network) && NetworkService.needsPsk(network)) {
            if (!network.known) {
                root.promptPsk(network);
                return;
            }
            // Saved network: try the stored credentials first. If that fails,
            // ask for the passphrase.
            root.savedAttempt = network;
        }
        root.connecting = true;
        if (!NetworkService.connectNetwork(network, "")) {
            root.connecting = false;
            root.savedAttempt = null;
        }
    }

    function handleConnectionFailure(reason) {
        NetworkService.reportFailure(reason);
        root.connecting = false;
        var attempted = root.savedAttempt;
        root.savedAttempt = null;
        if (attempted && NetworkService.needsPsk(attempted)) {
            root.promptPsk(attempted);
        }
    }

    function cancelPsk() {
        pskField.text = "";
        root.pskReady = false;
        root.showPsk = false;
        root.pendingNetwork = null;
        root.savedAttempt = null;
    }

    function submitPsk() {
        if (!root.pendingNetwork || !root.pskReady) return;
        var network = root.pendingNetwork;
        var secret = pskField.text;
        root.showPsk = false;
        root.pskReady = false;
        root.pendingNetwork = null;
        root.savedAttempt = null;
        root.connecting = true;
        pskField.text = "";
        if (!NetworkService.connectNetwork(network, secret)) root.connecting = false;
        secret = "";
        root.forceActiveFocus();
    }

    Component.onCompleted: {
        NetworkService.clearError();
        BluetoothService.clearError();
        BrightnessService.refresh();
        NetworkService.requestScan(true);
        root.forceActiveFocus();
    }

    Component.onDestruction: {
        NetworkService.requestScan(false);
    }

    Connections {
        target: NetworkService
        function onConnectedChanged() {
            if (NetworkService.connected) {
                root.connecting = false;
                root.showPsk = false;
                root.pendingNetwork = null;
                root.savedAttempt = null;
            }
        }
        function onLastErrorChanged() {
            if (NetworkService.lastError.length > 0) root.connecting = false;
        }
    }

    Keys.onPressed: (event) => {
        if (event.key === Qt.Key_Escape) {
            if (root.showPsk) {
                root.cancelPsk();
            } else {
                UiState.close();
            }
            event.accepted = true;
        }
    }

    // Invisible adapters listen for NetworkManager connection failures.
    Item {
        visible: false
        width: 0
        height: 0

        Repeater {
            model: NetworkService.wifiNetworks
            Item {
                required property var modelData
                visible: false
                width: 0
                height: 0
                Connections {
                    target: modelData
                    function onConnectionFailed(reason) {
                        root.handleConnectionFailure(reason);
                    }
                }
            }
        }
    }

    Rectangle {
        id: panel
        anchors.right: parent.right
        anchors.rightMargin: Spacing.overlayMargin
        y: 66
        width: Math.max(300, Math.min(Spacing.controlCenterWidth, root.width - 32))
        height: root.panelHeight
        radius: Shape.radiusLg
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
            id: header
            x: 20
            y: 20
            width: panel.width - 40
            height: 32

            SectionHeader {
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                text: "Control center"
                level: "heading"
            }

            TextButton {
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                text: "Settings"
                icon: "settings"
                variant: "ghost"
                implicitHeight: 32
                onClicked: UiState.openFrom("settings", "controlCenter")
            }
        }

        Flickable {
            id: scroll
            x: 20
            y: 60
            width: panel.width - 40
            height: panel.height - 80
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            contentWidth: width
            contentHeight: contentColumn.height

            Column {
                id: contentColumn
                width: scroll.width
                spacing: 18

                // ---- Audio -------------------------------------------------
                Column {
                    width: parent.width
                    spacing: 8

                    SectionHeader { text: "Audio"; level: "meta" }

                    Text {
                        visible: !AudioService.available
                        width: parent.width
                        text: AudioService.unavailableReason
                        textFormat: Text.PlainText
                        color: Theme.textSecondary
                        font.family: Typography.uiFamily
                        font.pixelSize: Typography.caption
                        wrapMode: Text.WordWrap
                    }

                    Column {
                        visible: AudioService.available
                        width: parent.width
                        spacing: 6

                        Row {
                            width: parent.width
                            spacing: 8

                            IconButton {
                                buttonSize: 36
                                icon: (AudioService.muted || AudioService.volume <= 0) ? "volume-x" : (AudioService.volume < 0.5 ? "volume-1" : "volume-2")
                                label: AudioService.muted ? "Unmute output" : "Mute output"
                                tooltip: AudioService.muted ? "Unmute" : "Mute"
                                onClicked: AudioService.toggleMuted()
                            }

                            Slider {
                                width: parent.width - 36 - 56 - 16
                                anchors.verticalCenter: parent.verticalCenter
                                from: 0
                                to: 1
                                value: AudioService.volume
                                label: "Output volume"
                                onMoved: (value) => AudioService.setVolume(value)
                            }

                            Text {
                                width: 56
                                horizontalAlignment: Text.AlignRight
                                anchors.verticalCenter: parent.verticalCenter
                                text: Math.round(AudioService.volume * 100) + "%"
                                textFormat: Text.PlainText
                                color: Theme.textPrimary
                                font.family: Typography.monoFamily
                                font.pixelSize: Typography.meta
                            }
                        }

                        Text {
                            width: parent.width
                            text: "Output: " + (AudioService.outputName.length > 0 ? AudioService.outputName : "None")
                            textFormat: Text.PlainText
                            color: Theme.textSecondary
                            font.family: Typography.uiFamily
                            font.pixelSize: Typography.caption
                            elide: Text.ElideRight
                        }

                        Repeater {
                            model: AudioService.sinks

                            ListRow {
                                id: sinkRow
                                required property var modelData
                                width: contentColumn.width
                                icon: "volume-2"
                                title: AudioService.nodeLabel(modelData)
                                subtitle: modelData === AudioService.defaultSink ? "Current output" : ""
                                selected: modelData === AudioService.defaultSink
                                onClicked: AudioService.setDefaultSink(modelData)
                            }
                        }

                        Row {
                            width: parent.width
                            spacing: 8
                            visible: AudioService.hasInput

                            IconButton {
                                buttonSize: 36
                                icon: AudioService.micMuted ? "mic-off" : "mic"
                                label: AudioService.micMuted ? "Unmute microphone" : "Mute microphone"
                                tooltip: AudioService.micMuted ? "Unmute microphone" : "Mute microphone"
                                selected: AudioService.micMuted
                                onClicked: AudioService.toggleMicMuted()
                            }

                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                width: parent.width - 44
                                text: "Input: " + (AudioService.inputName.length > 0 ? AudioService.inputName : "Default") + (AudioService.micMuted ? " (muted)" : "")
                                textFormat: Text.PlainText
                                color: Theme.textSecondary
                                font.family: Typography.uiFamily
                                font.pixelSize: Typography.caption
                                elide: Text.ElideRight
                            }
                        }

                        Repeater {
                            model: AudioService.sources

                            ListRow {
                                id: sourceRow
                                required property var modelData
                                width: contentColumn.width
                                icon: "mic"
                                title: AudioService.nodeLabel(modelData)
                                subtitle: modelData === AudioService.defaultSource ? "Current input" : ""
                                selected: modelData === AudioService.defaultSource
                                onClicked: AudioService.setDefaultSource(modelData)
                            }
                        }
                    }
                }

                // ---- Brightness / Night light -----------------------------
                Column {
                    visible: BrightnessService.available || (NightLightService.checked && NightLightService.available)
                    width: parent.width
                    spacing: 10

                    SectionHeader { text: "Display"; level: "meta" }

                    Column {
                        visible: BrightnessService.available
                        width: parent.width
                        spacing: 4

                        Item {
                            width: parent.width
                            height: 20

                            Text {
                                anchors.left: parent.left
                                anchors.verticalCenter: parent.verticalCenter
                                text: "Brightness"
                                textFormat: Text.PlainText
                                color: Theme.textSecondary
                                font.family: Typography.uiFamily
                                font.pixelSize: Typography.label
                            }

                            Text {
                                anchors.right: parent.right
                                anchors.verticalCenter: parent.verticalCenter
                                text: BrightnessService.percent + "%"
                                textFormat: Text.PlainText
                                color: Theme.textPrimary
                                font.family: Typography.monoFamily
                                font.pixelSize: Typography.meta
                            }
                        }

                        Slider {
                            width: parent.width
                            from: 0
                            to: 100
                            value: BrightnessService.percent
                            label: "Brightness"
                            onMoved: (value) => BrightnessService.setPercent(value)
                        }

                        Text {
                            visible: BrightnessService.lastError.length > 0
                            width: parent.width
                            text: BrightnessService.lastError
                            textFormat: Text.PlainText
                            color: Theme.error
                            font.family: Typography.uiFamily
                            font.pixelSize: Typography.caption
                            wrapMode: Text.WordWrap
                        }
                    }

                    Column {
                        visible: NightLightService.checked && NightLightService.available
                        width: parent.width
                        spacing: 6

                        Row {
                            width: parent.width
                            spacing: 8

                            Icon {
                                anchors.verticalCenter: parent.verticalCenter
                                name: "moon"
                                size: 18
                                color: NightLightService.enabled ? Theme.accentPrimary : Theme.textSecondary
                            }

                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: "Night light"
                                textFormat: Text.PlainText
                                color: Theme.textSecondary
                                font.family: Typography.uiFamily
                                font.pixelSize: Typography.label
                            }

                            Item {
                                width: Math.max(0, parent.width - 18 - 8 - 110 - 48 - 16)
                                height: 1
                            }

                            Toggle {
                                checked: NightLightService.enabled
                                label: "Night light"
                                enabled: !NightLightService.busy
                                onToggled: (value) => NightLightService.setEnabled(value)
                            }
                        }

                        Column {
                            visible: NightLightService.enabled
                            width: parent.width
                            spacing: 4

                            Item {
                                width: parent.width
                                height: 20

                                Text {
                                    anchors.left: parent.left
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: "Temperature"
                                    textFormat: Text.PlainText
                                    color: Theme.textSecondary
                                    font.family: Typography.uiFamily
                                    font.pixelSize: Typography.label
                                }

                                Text {
                                    anchors.right: parent.right
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: NightLightService.temperature + " K"
                                    textFormat: Text.PlainText
                                    color: Theme.textPrimary
                                    font.family: Typography.monoFamily
                                    font.pixelSize: Typography.meta
                                }
                            }

                            Slider {
                                width: parent.width
                                from: 2500
                                to: 6500
                                value: NightLightService.temperature
                                label: "Night light temperature"
                                onCommitted: (value) => NightLightService.setTemperature(value)
                            }
                        }

                        Text {
                            visible: NightLightService.lastError.length > 0
                            width: parent.width
                            text: NightLightService.lastError
                            textFormat: Text.PlainText
                            color: Theme.error
                            font.family: Typography.uiFamily
                            font.pixelSize: Typography.caption
                            wrapMode: Text.WordWrap
                        }
                    }
                }

                // ---- Network ------------------------------------------------
                Column {
                    width: parent.width
                    spacing: 8

                    SectionHeader { text: "Network"; level: "meta" }

                    Text {
                        visible: !NetworkService.available
                        width: parent.width
                        text: NetworkService.unavailableReason
                        textFormat: Text.PlainText
                        color: Theme.textSecondary
                        font.family: Typography.uiFamily
                        font.pixelSize: Typography.caption
                        wrapMode: Text.WordWrap
                    }

                    Row {
                        visible: NetworkService.hasWifi
                        width: parent.width
                        spacing: 8

                        Icon {
                            anchors.verticalCenter: parent.verticalCenter
                            name: NetworkService.iconName
                            size: 18
                            color: NetworkService.connected ? Theme.accentPrimary : Theme.textSecondary
                        }

                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            width: parent.width - 18 - 8 - 48 - 8 - 130
                            text: "Wi-Fi · " + NetworkService.statusText
                            textFormat: Text.PlainText
                            color: Theme.textSecondary
                            font.family: Typography.uiFamily
                            font.pixelSize: Typography.label
                            elide: Text.ElideRight
                        }

                        TextButton {
                            visible: NetworkService.hasWifi
                            implicitHeight: 32
                            text: NetworkService.wifiEnabled ? "Refresh" : "Enable"
                            variant: "ghost"
                            enabled: NetworkService.wifiEnabled && NetworkService.wifiHardwareEnabled
                            onClicked: NetworkService.requestScan(true)
                        }

                        Toggle {
                            checked: NetworkService.wifiEnabled
                            label: "Wi-Fi"
                            enabled: NetworkService.hasWifi && NetworkService.wifiHardwareEnabled
                            onToggled: (value) => NetworkService.setWifiEnabled(value)
                        }
                    }

                    Text {
                        visible: NetworkService.hasWifi && !NetworkService.wifiHardwareEnabled
                        width: parent.width
                        text: "Wi-Fi hardware is disabled (rfkill)."
                        textFormat: Text.PlainText
                        color: Theme.warning
                        font.family: Typography.uiFamily
                        font.pixelSize: Typography.caption
                    }

                    Text {
                        visible: NetworkService.wiredConnected
                        width: parent.width
                        text: "Wired connection: " + NetworkService.activeName
                        textFormat: Text.PlainText
                        color: Theme.textSecondary
                        font.family: Typography.uiFamily
                        font.pixelSize: Typography.caption
                        elide: Text.ElideRight
                    }

                    // Wi-Fi passphrase prompt (in memory only, cleared on submit/cancel)
                    Rectangle {
                        visible: root.showPsk && root.pendingNetwork !== null
                        width: parent.width
                        height: pskColumn.implicitHeight + 24
                        radius: Shape.radiusSm
                        color: Theme.surfaceHighest
                        border.width: 1
                        border.color: Theme.borderStrong
                        antialiasing: true

                        Column {
                            id: pskColumn
                            x: 12
                            y: 12
                            width: parent.width - 24
                            spacing: 8

                            Text {
                                width: parent.width
                                text: "Connect to " + (root.pendingNetwork ? root.pendingNetwork.name : "")
                                textFormat: Text.PlainText
                                color: Theme.textPrimary
                                font.family: Typography.uiFamily
                                font.pixelSize: Typography.label
                                font.weight: Typography.weightMedium
                                elide: Text.ElideRight
                            }

                            TextField {
                                id: pskField
                                width: parent.width
                                secure: true
                                placeholderText: "Password"
                                label: "Wi-Fi password"
                                maxLength: 256
                                onTextEdited: (text) => root.pskReady = text.length > 0
                                onAccepted: root.submitPsk()
                            }

                            Row {
                                width: parent.width
                                spacing: 8

                                TextButton {
                                    width: (parent.width - 8) / 2
                                    text: "Cancel"
                                    variant: "secondary"
                                    onClicked: root.cancelPsk()
                                }

                                TextButton {
                                    width: (parent.width - 8) / 2
                                    text: "Connect"
                                    variant: "primary"
                                    enabled: root.pskReady && !root.connecting
                                    onClicked: root.submitPsk()
                                }
                            }

                            Text {
                                width: parent.width
                                text: "The password is sent directly to NetworkManager and is never stored."
                                textFormat: Text.PlainText
                                color: Theme.textMuted
                                font.family: Typography.uiFamily
                                font.pixelSize: Typography.meta
                                wrapMode: Text.WordWrap
                            }
                        }
                    }

                    Text {
                        visible: root.connecting
                        width: parent.width
                        text: "Connecting…"
                        textFormat: Text.PlainText
                        color: Theme.textSecondary
                        font.family: Typography.uiFamily
                        font.pixelSize: Typography.caption
                    }

                    Text {
                        visible: NetworkService.lastError.length > 0
                        width: parent.width
                        text: NetworkService.lastError
                        textFormat: Text.PlainText
                        color: Theme.error
                        font.family: Typography.uiFamily
                        font.pixelSize: Typography.caption
                        wrapMode: Text.WordWrap
                    }

                    Column {
                        visible: NetworkService.hasWifi && NetworkService.wifiEnabled
                        width: parent.width
                        spacing: 2

                        Repeater {
                            model: NetworkService.wifiNetworks

                            ListRow {
                                id: netRow
                                required property var modelData
                                width: contentColumn.width
                                icon: modelData.connected ? "check" : "wifi"
                                title: modelData.name
                                subtitle: (modelData.connected ? "Connected · " : "")
                                    + NetworkService.securityLabel(modelData)
                                    + " · " + Math.round((Number(modelData.signalStrength) || 0) * 100) + "%"
                                selected: !!modelData.connected
                                enabled: !root.connecting
                                onClicked: root.handleNetwork(netRow.modelData)
                            }
                        }

                        Text {
                            visible: NetworkService.wifiNetworks.length === 0
                            width: parent.width
                            text: "No Wi-Fi networks found yet."
                            textFormat: Text.PlainText
                            color: Theme.textMuted
                            font.family: Typography.uiFamily
                            font.pixelSize: Typography.caption
                        }
                    }
                }

                // ---- Bluetooth ----------------------------------------------
                Column {
                    width: parent.width
                    spacing: 8

                    SectionHeader { text: "Bluetooth"; level: "meta" }

                    Text {
                        visible: !BluetoothService.available
                        width: parent.width
                        text: BluetoothService.unavailableReason
                        textFormat: Text.PlainText
                        color: Theme.textSecondary
                        font.family: Typography.uiFamily
                        font.pixelSize: Typography.caption
                        wrapMode: Text.WordWrap
                    }

                    Row {
                        visible: BluetoothService.available
                        width: parent.width
                        spacing: 8

                        Icon {
                            anchors.verticalCenter: parent.verticalCenter
                            name: BluetoothService.iconName
                            size: 18
                            color: BluetoothService.enabled ? Theme.accentPrimary : Theme.textSecondary
                        }

                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            width: parent.width - 18 - 8 - 48 - 8 - 140
                            text: "Bluetooth · " + BluetoothService.statusText
                            textFormat: Text.PlainText
                            color: Theme.textSecondary
                            font.family: Typography.uiFamily
                            font.pixelSize: Typography.label
                            elide: Text.ElideRight
                        }

                        TextButton {
                            implicitHeight: 32
                            text: BluetoothService.discovering ? "Stop scan" : "Scan"
                            variant: "ghost"
                            enabled: BluetoothService.enabled
                            onClicked: BluetoothService.setDiscovering(!BluetoothService.discovering)
                        }

                        Toggle {
                            checked: BluetoothService.enabled
                            label: "Bluetooth"
                            enabled: BluetoothService.available
                            onToggled: (value) => BluetoothService.setEnabled(value)
                        }
                    }

                    Text {
                        visible: BluetoothService.lastError.length > 0
                        width: parent.width
                        text: BluetoothService.lastError
                        textFormat: Text.PlainText
                        color: Theme.error
                        font.family: Typography.uiFamily
                        font.pixelSize: Typography.caption
                        wrapMode: Text.WordWrap
                    }

                    Column {
                        visible: BluetoothService.available && BluetoothService.enabled
                        width: parent.width
                        spacing: 2

                        Repeater {
                            model: BluetoothService.sortedDevices

                            ListRow {
                                id: btRow
                                required property var modelData
                                readonly property string deviceSubtitle: {
                                    var d = modelData;
                                    if (!d) return "";
                                    if (d.pairing) return "Pairing…";
                                    var parts = [];
                                    if (d.connected) parts.push("Connected");
                                    else if (d.paired) parts.push("Paired");
                                    var bat = BluetoothService.batteryText(d);
                                    if (bat.length > 0) parts.push(bat);
                                    if (d.trusted) parts.push("Trusted");
                                    return parts.join(" · ");
                                }
                                width: contentColumn.width
                                icon: "bluetooth"
                                title: BluetoothService.deviceName(modelData)
                                subtitle: deviceSubtitle
                                selected: !!modelData.connected
                                onClicked: {
                                    if (modelData.pairing) BluetoothService.cancelPair(modelData);
                                    else if (modelData.paired) BluetoothService.connectDevice(modelData);
                                    else BluetoothService.pair(modelData);
                                }

                                Row {
                                    spacing: 0

                                    IconButton {
                                        visible: btRow.modelData.paired
                                        buttonSize: 30
                                        iconSize: 15
                                        icon: "shield"
                                        selected: !!btRow.modelData.trusted
                                        label: btRow.modelData.trusted ? "Untrust device" : "Trust device"
                                        tooltip: btRow.modelData.trusted ? "Trusted — click to untrust" : "Trust device"
                                        onClicked: BluetoothService.toggleTrust(btRow.modelData)
                                    }

                                    IconButton {
                                        visible: btRow.modelData.paired || btRow.modelData.connected
                                        buttonSize: 30
                                        iconSize: 15
                                        icon: "trash-2"
                                        label: "Forget device"
                                        tooltip: "Forget device"
                                        onClicked: BluetoothService.forget(btRow.modelData)
                                    }
                                }
                            }
                        }

                        Text {
                            visible: BluetoothService.sortedDevices.length === 0
                            width: parent.width
                            text: BluetoothService.discovering ? "Scanning for devices…" : "No Bluetooth devices found. Start a scan to look for devices."
                            textFormat: Text.PlainText
                            color: Theme.textMuted
                            font.family: Typography.uiFamily
                            font.pixelSize: Typography.caption
                            wrapMode: Text.WordWrap
                        }
                    }
                }

                // ---- Battery and power profile ------------------------------
                Column {
                    visible: PowerService.hasBattery || PowerService.profilesAvailable
                    width: parent.width
                    spacing: 8

                    SectionHeader { text: "Power"; level: "meta" }

                    Row {
                        visible: PowerService.hasBattery
                        width: parent.width
                        spacing: 8

                        Icon {
                            anchors.verticalCenter: parent.verticalCenter
                            name: PowerService.iconName
                            size: 18
                            color: PowerService.charging ? Theme.success : Theme.textSecondary
                        }

                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            width: parent.width - 26
                            text: PowerService.batteryLabel
                            textFormat: Text.PlainText
                            color: Theme.textSecondary
                            font.family: Typography.uiFamily
                            font.pixelSize: Typography.label
                            elide: Text.ElideRight
                        }
                    }

                    Column {
                        visible: PowerService.profilesAvailable
                        width: parent.width
                        spacing: 4

                        SegmentedControl {
                            width: parent.width
                            options: PowerService.performanceAvailable
                                ? [
                                    { value: "saver", label: "Power saver" },
                                    { value: "balanced", label: "Balanced" },
                                    { value: "performance", label: "Performance" }
                                ]
                                : [
                                    { value: "saver", label: "Power saver" },
                                    { value: "balanced", label: "Balanced" }
                                ]
                            currentValue: PowerService.profileKey
                            label: "Power profile"
                            onSelected: (value) => PowerService.setProfile(value)
                        }

                        Text {
                            visible: PowerService.lastError.length > 0
                            width: parent.width
                            text: PowerService.lastError
                            textFormat: Text.PlainText
                            color: Theme.error
                            font.family: Typography.uiFamily
                            font.pixelSize: Typography.caption
                            wrapMode: Text.WordWrap
                        }
                    }
                }

                // ---- Notifications ------------------------------------------
                Column {
                    width: parent.width
                    spacing: 6

                    SectionHeader { text: "Notifications"; level: "meta" }

                    Row {
                        width: parent.width
                        spacing: 8

                        Toggle {
                            checked: NotificationService.dnd
                            label: "Do not disturb"
                            onToggled: (value) => NotificationService.setDnd(value)
                        }

                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: "Do not disturb"
                            textFormat: Text.PlainText
                            color: Theme.textSecondary
                            font.family: Typography.uiFamily
                            font.pixelSize: Typography.label
                        }
                    }

                    Row {
                        width: parent.width
                        spacing: 8

                        Toggle {
                            checked: NotificationService.previews
                            label: "Notification previews"
                            onToggled: (value) => NotificationService.setPreviews(value)
                        }

                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: "Show notification previews"
                            textFormat: Text.PlainText
                            color: Theme.textSecondary
                            font.family: Typography.uiFamily
                            font.pixelSize: Typography.label
                        }
                    }
                }

                // ---- Shortcuts ----------------------------------------------
                Column {
                    width: parent.width
                    spacing: 8

                    SectionHeader { text: "Open"; level: "meta" }

                    Flow {
                        width: parent.width
                        spacing: 6

                        TextButton { text: "Calendar"; icon: "calendar"; variant: "ghost"; onClicked: UiState.open("calendar") }
                        TextButton { text: "Notifications"; icon: "bell"; variant: "ghost"; onClicked: UiState.open("notifications") }
                        TextButton { text: "Media"; icon: "music"; variant: "ghost"; onClicked: UiState.open("media") }
                        TextButton { text: "Clipboard"; icon: "clipboard"; variant: "ghost"; onClicked: UiState.open("clipboard") }
                        TextButton { text: "Wallpaper"; icon: "image"; variant: "ghost"; onClicked: UiState.open("wallpaper") }
                        TextButton { text: "Power"; icon: "power"; variant: "ghost"; onClicked: UiState.open("power") }
                        TextButton { text: "Overview"; icon: "layout-grid"; variant: "ghost"; onClicked: UiState.open("overview") }
                    }
                }
            }
        }
    }
}
