import QtQuick
import "../../core"
import "../../ui"
import "../../services"

// Power menu with UPower summary, power profiles, and confirmed session actions.
Item {
    id: root
    anchors.fill: parent
    focus: true

    property string confirmAction: ""

    readonly property var actions: [
        { action: "lock", title: "Lock screen", subtitle: "", icon: "lock", enabled: !PowerService.busy },
        { action: "logout", title: "Log out", subtitle: PowerService.logoutAvailable ? "" : PowerService.logoutUnavailableReason, icon: "log-out", enabled: PowerService.logoutAvailable && !PowerService.busy },
        { action: "suspend", title: "Suspend", subtitle: "", icon: "moon", enabled: !PowerService.busy },
        { action: "reboot", title: "Restart", subtitle: "", icon: "refresh-cw", enabled: !PowerService.busy },
        { action: "poweroff", title: "Shut down", subtitle: "", icon: "power", enabled: !PowerService.busy }
    ]

    readonly property string confirmTitle: {
        switch (root.confirmAction) {
        case "logout": return "Log out of this session?";
        case "suspend": return "Suspend the system?";
        case "reboot": return "Restart the system?";
        case "poweroff": return "Shut down the system?";
        default: return "";
        }
    }
    readonly property string confirmBody: {
        switch (root.confirmAction) {
        case "logout": return "All applications will close and the UWSM session will end.";
        case "suspend": return "The system will suspend to RAM. Wake it to continue your session.";
        case "reboot": return "All applications will close and the system will restart.";
        case "poweroff": return "All applications will close and the system will power off.";
        default: return "";
        }
    }
    readonly property string confirmButtonText: {
        switch (root.confirmAction) {
        case "logout": return "Log out";
        case "suspend": return "Suspend";
        case "reboot": return "Restart";
        case "poweroff": return "Shut down";
        default: return "";
        }
    }

    readonly property var profileOptions: PowerService.performanceAvailable
        ? [
            { value: "saver", label: "Power saver" },
            { value: "balanced", label: "Balanced" },
            { value: "performance", label: "Performance" }
        ]
        : [
            { value: "saver", label: "Power saver" },
            { value: "balanced", label: "Balanced" }
        ]

    Component.onCompleted: {
        PowerService.clearError();
        root.forceActiveFocus();
    }

    Keys.onPressed: (event) => {
        if (event.key === Qt.Key_Escape) {
            if (root.confirmAction.length > 0) root.confirmAction = "";
            else UiState.close();
            event.accepted = true;
        }
    }

    function begin(action) {
        if (action === "lock") {
            if (PowerService.lock()) UiState.close();
            return;
        }
        root.confirmAction = action;
    }

    function runConfirmed() {
        var ok = false;
        switch (root.confirmAction) {
        case "logout": ok = PowerService.logout(); break;
        case "suspend": ok = PowerService.suspend(); break;
        case "reboot": ok = PowerService.reboot(); break;
        case "poweroff": ok = PowerService.poweroff(); break;
        default: break;
        }
        if (ok) {
            root.confirmAction = "";
            UiState.close();
        }
    }

    Rectangle {
        id: panel
        anchors.right: parent.right
        anchors.rightMargin: Spacing.overlayMargin
        y: 66
        width: Math.max(280, Math.min(Spacing.powerWidth, root.width - 32))
        height: contentColumn.implicitHeight + 40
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

        Column {
            id: contentColumn
            x: 20
            y: 20
            width: panel.width - 40
            spacing: 12

            SectionHeader {
                text: "Power"
                level: "heading"
            }

            // Battery summary
            Item {
                visible: PowerService.hasBattery
                width: parent.width
                height: visible ? 44 : 0

                Rectangle {
                    anchors.fill: parent
                    radius: Shape.radiusSm
                    color: Theme.surfaceBase
                    border.width: 1
                    border.color: Theme.borderSubtle
                    antialiasing: true
                }

                Icon {
                    x: 12
                    anchors.verticalCenter: parent.verticalCenter
                    name: PowerService.iconName
                    size: 20
                    color: PowerService.charging ? Theme.success : Theme.textSecondary
                }

                Text {
                    anchors.left: parent.left
                    anchors.leftMargin: 42
                    anchors.right: parent.right
                    anchors.rightMargin: 12
                    anchors.verticalCenter: parent.verticalCenter
                    text: PowerService.batteryLabel
                    textFormat: Text.PlainText
                    color: Theme.textPrimary
                    font.family: Typography.uiFamily
                    font.pixelSize: Typography.body
                    font.weight: Typography.weightMedium
                    elide: Text.ElideRight
                }
            }

            // Power profile
            Column {
                visible: PowerService.profilesAvailable && root.confirmAction.length === 0
                width: parent.width
                spacing: 6

                SectionHeader {
                    text: "Power profile"
                    level: "meta"
                }

                SegmentedControl {
                    width: parent.width
                    options: root.profileOptions
                    currentValue: PowerService.profileKey
                    label: "Power profile"
                    onSelected: (value) => PowerService.setProfile(value)
                }
            }

            // Action list
            Column {
                visible: root.confirmAction.length === 0
                width: parent.width
                spacing: 2

                Repeater {
                    model: root.actions

                    ListRow {
                        id: actionRow
                        required property var modelData
                        width: contentColumn.width
                        icon: modelData.icon
                        title: modelData.title
                        subtitle: modelData.subtitle
                        enabled: modelData.enabled
                        onClicked: root.begin(modelData.action)
                    }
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

            // Confirmation view
            Column {
                visible: root.confirmAction.length > 0
                width: parent.width
                spacing: 12

                Text {
                    width: parent.width
                    text: root.confirmTitle
                    textFormat: Text.PlainText
                    color: Theme.textPrimary
                    font.family: Typography.uiFamily
                    font.pixelSize: Typography.title
                    font.weight: Typography.weightSemiBold
                    wrapMode: Text.WordWrap
                }

                Text {
                    width: parent.width
                    text: root.confirmBody
                    textFormat: Text.PlainText
                    color: Theme.textSecondary
                    font.family: Typography.uiFamily
                    font.pixelSize: Typography.body
                    lineHeight: Typography.bodyLine
                    wrapMode: Text.WordWrap
                }

                Row {
                    width: parent.width
                    spacing: 8

                    TextButton {
                        width: (parent.width - 8) / 2
                        text: "Cancel"
                        variant: "secondary"
                        enabled: !PowerService.busy
                        onClicked: root.confirmAction = ""
                    }

                    TextButton {
                        width: (parent.width - 8) / 2
                        text: PowerService.busy ? "Working…" : root.confirmButtonText
                        icon: root.confirmAction === "poweroff" ? "power" : ""
                        variant: "danger"
                        enabled: !PowerService.busy
                        onClicked: root.runConfirmed()
                    }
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
    }
}
