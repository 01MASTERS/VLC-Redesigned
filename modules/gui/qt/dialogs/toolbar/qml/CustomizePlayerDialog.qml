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
    padding: VLCStyle.dp(20, VLCStyle.scale)

    property int profileRev: 0

    readonly property ColorContext colorContext: ColorContext {
        id: theme
        colorSet: ColorContext.Window
    }

    Shortcut {
        sequence: "Escape"
        context: Qt.WindowShortcut
        enabled: root.visible
        onActivated: root.close()
    }

    function openClean() {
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
        color: theme.bg.primary
        border.width: 1
        border.color: theme.border
    }

    contentItem: ColumnLayout {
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
                        color: parent.sel ? "#111111" : theme.fg.primary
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

            Widgets.PanelButton {
                enabled: newProfileInput.text.trim() !== ""
                text: qsTr("+ Create")
                onClicked: {
                    Redesign.createPlayerProfile(newProfileInput.text.trim())
                    newProfileInput.text = ""
                }
            }

            Item { Layout.fillWidth: true }
        }

        // Top Bar Option Toggles
        RowLayout {
            Layout.fillWidth: true
            spacing: VLCStyle.dp(12, VLCStyle.scale)

            Widgets.CheckBoxExt {
                text: qsTr("Show Fullscreen Button in Top Right Window Controls")
                checked: { void(root.profileRev); return Redesign.getUiSetting("showTopFullscreen", true).toString() === "true" }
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

        T.Label {
            Layout.fillWidth: true
            text: qsTr("Drag buttons into the bar to add them, inside it to rearrange them, and out of it to remove them.")
            color: theme.fg.secondary
            font.pixelSize: VLCStyle.fontSize_small
            wrapMode: Text.WordWrap
        }

        ToolbarEditor {
            Layout.fillWidth: true
            Layout.fillHeight: true
        }

        // Footer
        RowLayout {
            Layout.fillWidth: true
            spacing: VLCStyle.dp(10, VLCStyle.scale)

            Widgets.PanelButton {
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
                contentItem: T.Label { text: qsTr("Save & Done"); color: "#111111"; font.weight: Font.DemiBold; horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter }
                onClicked: {
                    MainCtx.controlbarProfileModel.save()
                    root.close()
                }
            }
        }
    }
}
