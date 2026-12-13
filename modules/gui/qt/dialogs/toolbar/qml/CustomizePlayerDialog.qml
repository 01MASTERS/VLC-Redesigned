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
import VLC.Player
import VLC.PlayerControls
import VLC.Style
import VLC.Widgets as Widgets
import VLC.Util

T.Popup {
    id: root

    modal: true
    dim: true
    focus: true
    closePolicy: T.Popup.CloseOnEscape | T.Popup.CloseOnPressOutside

    width: Math.min(parent ? parent.width * 0.90 : 940, VLCStyle.dp(940, VLCStyle.scale))
    height: Math.min(parent ? parent.height * 0.88 : 650, VLCStyle.dp(650, VLCStyle.scale))
    anchors.centerIn: parent
    padding: 0

    property int targetIdentifier: PlayerControlbarModel.Videoplayer
    property int profileRev: 0

    readonly property PlayerControlbarModel targetBarModel: {
        if (MainCtx.controlbarProfileModel.currentModel)
            return MainCtx.controlbarProfileModel.currentModel.getModel(targetIdentifier)
        return null
    }

    readonly property ColorContext colorContext: ColorContext {
        id: theme
        colorSet: ColorContext.Window
    }

    Shortcut {
        sequence: "Escape"
        context: Qt.ApplicationShortcut
        enabled: root.visible
        onActivated: root.close()
    }

    function openClean() {
        targetIdentifier = Player.hasVideoOutput ? PlayerControlbarModel.Videoplayer : PlayerControlbarModel.Audioplayer
        profileRev += 1
        open()
    }

    Connections {
        target: Redesign
        function onProfilesChanged() { root.profileRev += 1 }
    }

    T.Overlay.modal: Rectangle { color: Qt.rgba(0, 0, 0, 0.68) }

    background: Rectangle {
        radius: VLCStyle.dialog_radius
        color: theme.palette.isDark ? "#131316" : "#F8F8FA"
        border.width: 1
        border.color: theme.palette.isDark ? Qt.rgba(1, 1, 1, 0.14) : Qt.rgba(0, 0, 0, 0.14)
    }

    contentItem: ColumnLayout {
        anchors.fill: parent
        anchors.margins: VLCStyle.dp(20, VLCStyle.scale)
        spacing: VLCStyle.dp(14, VLCStyle.scale)

        // Title + Profile Selector Bar (Default, Movies, Shows, Music, Work, + New)
        RowLayout {
            Layout.fillWidth: true
            spacing: VLCStyle.dp(10, VLCStyle.scale)

            Image {
                Layout.preferredWidth: VLCStyle.dp(20, VLCStyle.scale)
                Layout.preferredHeight: VLCStyle.dp(20, VLCStyle.scale)
                sourceSize: Qt.size(VLCStyle.dp(40, VLCStyle.scale), VLCStyle.dp(40, VLCStyle.scale))
                source: SVGColorImage.colorize("qrc:///twotone/customize.svg")
                            .color1(theme.fg.primary)
                            .accent(theme.accent)
                            .uri()
            }

            T.Label {
                Layout.fillWidth: true
                text: qsTr("Customize Player Controls & Profiles")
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

        // Profiles Ribbon
        RowLayout {
            Layout.fillWidth: true
            spacing: VLCStyle.dp(6, VLCStyle.scale)

            T.Label {
                text: qsTr("Profile:")
                color: theme.fg.secondary
                font.pixelSize: VLCStyle.fontSize_small
                font.weight: Font.DemiBold
            }

            Repeater {
                model: { void(root.profileRev); return Redesign.playerProfiles() }
                T.Button {
                    required property var modelData
                    padding: 0
                    leftPadding: VLCStyle.dp(12, VLCStyle.scale)
                    rightPadding: VLCStyle.dp(12, VLCStyle.scale)
                    implicitWidth: Math.max(VLCStyle.dp(64, VLCStyle.scale), implicitContentWidth + leftPadding + rightPadding)
                    implicitHeight: VLCStyle.dp(28, VLCStyle.scale)
                    readonly property bool sel: MainCtx.activeProfileName === modelData.name
                    background: Rectangle {
                        radius: VLCStyle.button_radius
                        color: parent.sel ? theme.accent : (theme.palette.isDark ? Qt.rgba(1, 1, 1, 0.08) : Qt.rgba(0, 0, 0, 0.07))
                    }
                    contentItem: T.Label {
                        text: modelData.name
                        color: parent.sel ? "#FFFFFF" : theme.fg.primary
                        font.pixelSize: VLCStyle.fontSize_small
                        font.weight: parent.sel ? Font.DemiBold : Font.Normal
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                    }
                    onClicked: Redesign.applyPlayerProfile(modelData.name)
                }
            }

            Widgets.TextFieldExt {
                id: newProfileInput
                implicitWidth: VLCStyle.dp(135, VLCStyle.scale)
                implicitHeight: VLCStyle.dp(30, VLCStyle.scale)
                radius: VLCStyle.button_radius
                placeholderText: qsTr("New profile...")
            }

            Widgets.ButtonExt {
                enabled: newProfileInput.text.trim() !== ""
                text: qsTr("+ Create")
                onClicked: {
                    Redesign.createPlayerProfile(newProfileInput.text.trim())
                    newProfileInput.text = ""
                }
            }

            Item { Layout.fillWidth: true }

            Widgets.ComboBoxExt {
                implicitWidth: VLCStyle.dp(145, VLCStyle.scale)
                model: [qsTr("Video Player Bar"), qsTr("Audio Player Bar")]
                currentIndex: root.targetIdentifier === PlayerControlbarModel.Audioplayer ? 1 : 0
                onActivated: (idx) => {
                    root.targetIdentifier = idx === 1 ? PlayerControlbarModel.Audioplayer : PlayerControlbarModel.Videoplayer
                }
            }
        }

        // Top Bar Option Toggles
        RowLayout {
            Layout.fillWidth: true
            spacing: VLCStyle.dp(12, VLCStyle.scale)

            Widgets.CheckBoxExt {
                text: qsTr("Show Fullscreen Button in Top Right Window Controls")
                checked: { void(root.profileRev); return Boolean(Redesign.getUiSetting("showTopFullscreen", true)) }
                onToggled: { Redesign.setUiSetting("showTopFullscreen", checked); root.profileRev += 1 }
            }

            Widgets.CheckBoxExt {
                text: qsTr("Subtitle Cue Timeline Overlay on Seekbar")
                checked: Redesign.subTimelineEnabled
                onToggled: Redesign.subTimelineEnabled = checked
            }

            Widgets.CheckBoxExt {
                text: qsTr("Audio Waveform Seekbar")
                checked: Redesign.waveformEnabled
                onToggled: Redesign.waveformEnabled = checked
            }
        }

        // Live Dashed-Border Drop Zones Preview (Left Controls · Seekbar · Right Controls)
        Rectangle {
            Layout.fillWidth: true
            implicitHeight: VLCStyle.dp(116, VLCStyle.scale)
            radius: VLCStyle.card_radius
            color: theme.palette.isDark ? "#0D0D0F" : "#EBEBF0"
            border.width: 1
            border.color: theme.palette.isDark ? Qt.rgba(1, 1, 1, 0.14) : Qt.rgba(0, 0, 0, 0.12)

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: VLCStyle.dp(10, VLCStyle.scale)
                spacing: VLCStyle.dp(6, VLCStyle.scale)

                T.Label {
                    text: qsTr("Bottom Control Bar Drop Zones (drag chips below or click - to remove)")
                    color: theme.fg.secondary
                    font.pixelSize: VLCStyle.fontSize_small
                }

                RowLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    spacing: VLCStyle.dp(10, VLCStyle.scale)

                    // Left DND Drop Zone
                    Rectangle {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        radius: VLCStyle.button_radius
                        color: theme.palette.isDark ? Qt.rgba(1, 1, 1, 0.04) : Qt.rgba(0, 0, 0, 0.03)
                        border.width: 1
                        border.color: theme.accent

                        EditorDNDView {
                            anchors.fill: parent
                            anchors.margins: VLCStyle.dp(4, VLCStyle.scale)
                            orientation: Qt.Horizontal
                            model: root.targetBarModel ? root.targetBarModel.left : null
                        }
                    }

                    // Non-removable Seekbar preview badge
                    Rectangle {
                        Layout.preferredWidth: VLCStyle.dp(180, VLCStyle.scale)
                        Layout.preferredHeight: VLCStyle.dp(14, VLCStyle.scale)
                        Layout.alignment: Qt.AlignVCenter
                        radius: 6
                        color: Qt.rgba(theme.accent.r, theme.accent.g, theme.accent.b, 0.35)
                        T.Label {
                            anchors.centerIn: parent
                            text: qsTr("Seekbar")
                            color: "#FFFFFF"
                            font.pixelSize: VLCStyle.dp(9, VLCStyle.scale)
                            font.weight: Font.Bold
                        }
                    }

                    // Right DND Drop Zone
                    Rectangle {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        radius: VLCStyle.button_radius
                        color: theme.palette.isDark ? Qt.rgba(1, 1, 1, 0.04) : Qt.rgba(0, 0, 0, 0.03)
                        border.width: 1
                        border.color: theme.accent

                        EditorDNDView {
                            anchors.fill: parent
                            anchors.margins: VLCStyle.dp(4, VLCStyle.scale)
                            orientation: Qt.Horizontal
                            model: root.targetBarModel ? root.targetBarModel.right : null
                        }
                    }
                }
            }
        }

        // Control Palette (Drag OR click Add Left / Add Right on any control chip)
        Rectangle {
            Layout.fillWidth: true
            Layout.fillHeight: true
            radius: VLCStyle.card_radius
            color: theme.palette.isDark ? Qt.rgba(1, 1, 1, 0.03) : Qt.rgba(0, 0, 0, 0.02)
            border.width: 1
            border.color: theme.palette.isDark ? Qt.rgba(1, 1, 1, 0.08) : Qt.rgba(0, 0, 0, 0.08)

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: VLCStyle.dp(12, VLCStyle.scale)
                spacing: VLCStyle.dp(8, VLCStyle.scale)

                T.Label {
                    text: qsTr("Available Controls (Drag into a zone above, or click +L / +R)")
                    color: theme.fg.secondary
                    font.pixelSize: VLCStyle.fontSize_small
                }

                GridView {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    clip: true
                    cellWidth: VLCStyle.dp(210, VLCStyle.scale)
                    cellHeight: VLCStyle.dp(46, VLCStyle.scale)
                    model: PlayerControlbarControls.controlList

                    delegate: Item {
                        required property var modelData
                        width: GridView.view.cellWidth - 6
                        height: GridView.view.cellHeight - 6

                        Rectangle {
                            anchors.fill: parent
                            radius: VLCStyle.button_radius
                            color: theme.palette.isDark ? "#1B1B1F" : "#ECECF0"
                            border.width: 1
                            border.color: theme.palette.isDark ? Qt.rgba(1, 1, 1, 0.1) : Qt.rgba(0, 0, 0, 0.1)

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: VLCStyle.dp(10, VLCStyle.scale)
                                anchors.rightMargin: VLCStyle.dp(6, VLCStyle.scale)
                                spacing: VLCStyle.dp(4, VLCStyle.scale)

                                T.Label {
                                    Layout.fillWidth: true
                                    text: modelData.label || ""
                                    color: theme.fg.primary
                                    font.pixelSize: VLCStyle.fontSize_small
                                    elide: Text.ElideRight
                                }

                                Widgets.ButtonExt {
                                    implicitWidth: VLCStyle.dp(28, VLCStyle.scale)
                                    implicitHeight: VLCStyle.dp(26, VLCStyle.scale)
                                    text: "+L"
                                    onClicked: {
                                        if (root.targetBarModel && root.targetBarModel.left)
                                            root.targetBarModel.left.insert(root.targetBarModel.left.count, { "id": modelData.id })
                                    }
                                }

                                Widgets.ButtonExt {
                                    implicitWidth: VLCStyle.dp(28, VLCStyle.scale)
                                    implicitHeight: VLCStyle.dp(26, VLCStyle.scale)
                                    text: "+R"
                                    onClicked: {
                                        if (root.targetBarModel && root.targetBarModel.right)
                                            root.targetBarModel.right.insert(root.targetBarModel.right.count, { "id": modelData.id })
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }

        // Footer
        RowLayout {
            Layout.fillWidth: true
            spacing: VLCStyle.dp(10, VLCStyle.scale)

            Widgets.ButtonExt {
                text: qsTr("Reset Default Layout")
                onClicked: MainCtx.controlbarProfileModel.reload()
            }

            Item { Layout.fillWidth: true }

            T.Button {
                padding: 0
                leftPadding: VLCStyle.dp(18, VLCStyle.scale)
                rightPadding: VLCStyle.dp(18, VLCStyle.scale)
                implicitWidth: Math.max(VLCStyle.dp(108, VLCStyle.scale), implicitContentWidth + leftPadding + rightPadding)
                implicitHeight: VLCStyle.dp(34, VLCStyle.scale)
                background: Rectangle { radius: VLCStyle.button_radius; color: theme.accent }
                contentItem: T.Label { text: qsTr("Save & Done"); color: "#FFFFFF"; font.weight: Font.DemiBold; horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter }
                onClicked: {
                    MainCtx.controlbarProfileModel.save()
                    root.close()
                }
            }
        }
    }
}
