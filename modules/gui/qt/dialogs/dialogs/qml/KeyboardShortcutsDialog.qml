/*****************************************************************************
 * Copyright (C) 2026 VLC authors and VideoLAN
 *
 * This program is free software; you can redistribute it and/or modify
 * it under the terms of the GNU General Public License as published by
 * the Free Software Foundation; either version 2 of the License, or
 * ( at your option ) any later version.
 *
 * This program is distributed in the hope that it will be useful,
 * but WITHOUT ANY WARRANTY; without even the implied warranty of
 * MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE. See the
 * GNU General Public License for more details.
 *
 * You should have received a copy of the GNU General Public License
 * along with this program; if not, write to the Free Software
 * Foundation, Inc., 51 Franklin Street, Fifth Floor, Boston MA 02110-1301, USA.
 *****************************************************************************/

import QtQuick
import QtQuick.Templates as T
import QtQuick.Layouts

import VLC.MainInterface
import VLC.Style
import VLC.Widgets as Widgets
import VLC.Util

T.Popup {
    id: root

    modal: true
    dim: true
    focus: true
    closePolicy: capturingRow !== "" ? T.Popup.NoAutoClose : (T.Popup.CloseOnEscape | T.Popup.CloseOnPressOutside)

    width: Math.min(parent ? parent.width * 0.86 : 860, VLCStyle.dp(860, VLCStyle.scale))
    height: Math.min(parent ? parent.height * 0.86 : 620, VLCStyle.dp(620, VLCStyle.scale))
    anchors.centerIn: parent
    padding: 0

    property string searchQuery: ""
    property string fieldFilter: "all"
    property int hotkeyRev: 0
    property string capturingRow: ""
    property bool capturingGlobal: false

    readonly property ColorContext colorContext: ColorContext {
        id: theme
        colorSet: ColorContext.Window
    }

    Shortcut {
        sequence: "Escape"
        context: Qt.ApplicationShortcut
        enabled: root.visible && root.capturingRow === ""
        onActivated: root.close()
    }

    function openClean() {
        searchQuery = ""
        searchInput.text = ""
        capturingRow = ""
        hotkeyRev += 1
        open()
    }

    Connections {
        target: Redesign
        function onHotkeysChanged() { root.hotkeyRev += 1 }
    }

    T.Overlay.modal: Rectangle { color: Qt.rgba(0, 0, 0, 0.68) }

    background: Rectangle {
        radius: VLCStyle.dialog_radius
        color: theme.palette.isDark ? "#131316" : "#F8F8FA"
        border.width: 1
        border.color: theme.palette.isDark ? Qt.rgba(1, 1, 1, 0.14) : Qt.rgba(0, 0, 0, 0.14)
    }

    // Active key capture overlay listener
    Item {
        id: keyCaptureTrap
        focus: root.capturingRow !== ""
        Keys.onPressed: (event) => {
            if (root.capturingRow === "")
                return
            event.accepted = true
            if (event.key === Qt.Key_Escape) {
                root.capturingRow = ""
                return
            }
            // Ignore bare modifier presses
            if (event.key === Qt.Key_Control || event.key === Qt.Key_Shift
                    || event.key === Qt.Key_Alt || event.key === Qt.Key_Meta)
                return

            const seq = Redesign.formatKeyEvent(event.key, event.modifiers)
            if (seq !== "")
                Redesign.setHotkeyBinding(root.capturingRow, seq, root.capturingGlobal)
            root.capturingRow = ""
        }
    }

    contentItem: ColumnLayout {
        anchors.fill: parent
        anchors.margins: VLCStyle.dp(20, VLCStyle.scale)
        spacing: VLCStyle.dp(12, VLCStyle.scale)

        // Title Row
        RowLayout {
            Layout.fillWidth: true
            spacing: VLCStyle.dp(10, VLCStyle.scale)

            Image {
                Layout.preferredWidth: VLCStyle.dp(20, VLCStyle.scale)
                Layout.preferredHeight: VLCStyle.dp(20, VLCStyle.scale)
                sourceSize: Qt.size(VLCStyle.dp(40, VLCStyle.scale), VLCStyle.dp(40, VLCStyle.scale))
                source: SVGColorImage.colorize("qrc:///twotone/shortcuts.svg")
                            .color1(theme.fg.primary)
                            .accent(theme.accent)
                            .uri()
            }

            T.Label {
                Layout.fillWidth: true
                text: qsTr("Keyboard Shortcuts")
                color: theme.fg.primary
                font.pixelSize: VLCStyle.fontSize_large
                font.weight: Font.DemiBold
            }

            T.Button {
                implicitWidth: VLCStyle.dp(28, VLCStyle.scale)
                implicitHeight: VLCStyle.dp(28, VLCStyle.scale)
                padding: 0
                background: Rectangle { radius: VLCStyle.button_radius; color: parent.hovered ? Qt.rgba(1, 1, 1, 0.1) : "transparent" }
                contentItem: Widgets.IconLabel { text: VLCIcons.close; color: theme.fg.secondary; horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter }
                onClicked: root.close()
            }
        }

        // Search & Filter Row
        RowLayout {
            Layout.fillWidth: true
            spacing: VLCStyle.dp(8, VLCStyle.scale)

            Widgets.TextFieldExt {
                id: searchInput
                Layout.fillWidth: true
                implicitHeight: VLCStyle.dp(34, VLCStyle.scale)
                radius: VLCStyle.button_radius
                placeholderText: qsTr("Search actions, keys, or global shortcuts...")
                onTextChanged: root.searchQuery = text
            }

            Widgets.ComboBoxExt {
                implicitWidth: VLCStyle.dp(160, VLCStyle.scale)
                model: [qsTr("All Columns"), qsTr("Action Name"), qsTr("Hotkey"), qsTr("Global Hotkey")]
                onActivated: (idx) => {
                    root.fieldFilter = ["all", "action", "hotkey", "global"][idx]
                }
            }
        }

        // Table Header
        RowLayout {
            Layout.fillWidth: true
            Layout.leftMargin: VLCStyle.dp(10, VLCStyle.scale)
            Layout.rightMargin: VLCStyle.dp(10, VLCStyle.scale)
            spacing: VLCStyle.dp(10, VLCStyle.scale)

            T.Label { Layout.preferredWidth: VLCStyle.dp(110, VLCStyle.scale); text: qsTr("Category"); color: theme.fg.secondary; font.pixelSize: VLCStyle.fontSize_small; font.weight: Font.Bold }
            T.Label { Layout.fillWidth: true; text: qsTr("Action"); color: theme.fg.secondary; font.pixelSize: VLCStyle.fontSize_small; font.weight: Font.Bold }
            T.Label { Layout.preferredWidth: VLCStyle.dp(150, VLCStyle.scale); text: qsTr("Hotkey"); color: theme.fg.secondary; font.pixelSize: VLCStyle.fontSize_small; font.weight: Font.Bold }
            T.Label { Layout.preferredWidth: VLCStyle.dp(150, VLCStyle.scale); text: qsTr("Global Hotkey"); color: theme.fg.secondary; font.pixelSize: VLCStyle.fontSize_small; font.weight: Font.Bold }
        }

        // Hotkeys Table List
        ListView {
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            spacing: VLCStyle.dp(4, VLCStyle.scale)
            model: {
                void(root.hotkeyRev)
                return Redesign.hotkeyEntries(root.searchQuery, root.fieldFilter)
            }

            delegate: Rectangle {
                required property var modelData
                width: parent ? parent.width : 0
                height: VLCStyle.dp(42, VLCStyle.scale)
                radius: VLCStyle.button_radius
                color: theme.palette.isDark ? Qt.rgba(1, 1, 1, 0.04) : Qt.rgba(0, 0, 0, 0.03)

                readonly property bool isCapLocal: root.capturingRow === modelData.configName && !root.capturingGlobal
                readonly property bool isCapGlobal: root.capturingRow === modelData.configName && root.capturingGlobal

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: VLCStyle.dp(10, VLCStyle.scale)
                    anchors.rightMargin: VLCStyle.dp(10, VLCStyle.scale)
                    spacing: VLCStyle.dp(10, VLCStyle.scale)

                    T.Label {
                        Layout.preferredWidth: VLCStyle.dp(110, VLCStyle.scale)
                        text: modelData.category || ""
                        color: theme.accent
                        font.pixelSize: VLCStyle.fontSize_small
                        elide: Text.ElideRight
                    }

                    T.Label {
                        Layout.fillWidth: true
                        text: modelData.action || ""
                        color: theme.fg.primary
                        font.pixelSize: VLCStyle.fontSize_small
                        elide: Text.ElideRight
                    }

                    // Local Hotkey Capture Chip
                    T.Button {
                        Layout.preferredWidth: VLCStyle.dp(150, VLCStyle.scale)
                        implicitHeight: VLCStyle.dp(28, VLCStyle.scale)
                        padding: 0
                        background: Rectangle {
                            radius: VLCStyle.dp(5, VLCStyle.scale)
                            color: isCapLocal
                                   ? Qt.rgba(theme.accent.r, theme.accent.g, theme.accent.b, 0.28)
                                   : (theme.palette.isDark ? Qt.rgba(1, 1, 1, 0.08) : Qt.rgba(0, 0, 0, 0.06))
                            border.width: isCapLocal ? 1 : 0
                            border.color: theme.accent
                        }
                        contentItem: T.Label {
                            text: isCapLocal ? qsTr("Press key... (Esc)") : (modelData.hotkey !== "" ? modelData.hotkey : qsTr("Unset"))
                            color: isCapLocal ? theme.accent : (modelData.hotkey !== "" ? theme.fg.primary : theme.fg.secondary)
                            font.pixelSize: VLCStyle.fontSize_small
                            horizontalAlignment: Text.AlignHCenter
                            verticalAlignment: Text.AlignVCenter
                            elide: Text.ElideRight
                        }
                        onClicked: {
                            root.capturingRow = modelData.configName
                            root.capturingGlobal = false
                            keyCaptureTrap.forceActiveFocus()
                        }
                    }

                    // Global Hotkey Capture Chip
                    T.Button {
                        Layout.preferredWidth: VLCStyle.dp(150, VLCStyle.scale)
                        implicitHeight: VLCStyle.dp(28, VLCStyle.scale)
                        padding: 0
                        background: Rectangle {
                            radius: VLCStyle.dp(5, VLCStyle.scale)
                            color: isCapGlobal
                                   ? Qt.rgba(theme.accent.r, theme.accent.g, theme.accent.b, 0.28)
                                   : (theme.palette.isDark ? Qt.rgba(1, 1, 1, 0.08) : Qt.rgba(0, 0, 0, 0.06))
                            border.width: isCapGlobal ? 1 : 0
                            border.color: theme.accent
                        }
                        contentItem: T.Label {
                            text: isCapGlobal ? qsTr("Press key... (Esc)") : (modelData.globalHotkey !== "" ? modelData.globalHotkey : qsTr("Unset"))
                            color: isCapGlobal ? theme.accent : (modelData.globalHotkey !== "" ? theme.fg.primary : theme.fg.secondary)
                            font.pixelSize: VLCStyle.fontSize_small
                            horizontalAlignment: Text.AlignHCenter
                            verticalAlignment: Text.AlignVCenter
                            elide: Text.ElideRight
                        }
                        onClicked: {
                            root.capturingRow = modelData.configName
                            root.capturingGlobal = true
                            keyCaptureTrap.forceActiveFocus()
                        }
                    }
                }
            }
        }

        RowLayout {
            Layout.fillWidth: true
            T.Label {
                Layout.fillWidth: true
                text: qsTr("Click any binding chip and press a key combination to remap.")
                color: theme.fg.secondary
                font.pixelSize: VLCStyle.fontSize_small
            }
            T.Button {
                padding: 0
                leftPadding: VLCStyle.dp(18, VLCStyle.scale)
                rightPadding: VLCStyle.dp(18, VLCStyle.scale)
                implicitWidth: Math.max(VLCStyle.dp(80, VLCStyle.scale), implicitContentWidth + leftPadding + rightPadding)
                implicitHeight: VLCStyle.dp(34, VLCStyle.scale)
                background: Rectangle { radius: VLCStyle.button_radius; color: theme.accent }
                contentItem: T.Label { text: qsTr("Done"); color: "#FFFFFF"; font.weight: Font.DemiBold; horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter }
                onClicked: root.close()
            }
        }
    }
}
