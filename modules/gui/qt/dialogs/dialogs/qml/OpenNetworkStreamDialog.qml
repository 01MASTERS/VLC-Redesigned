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
import VLC.Playlist
import VLC.Util

T.Popup {
    id: root

    modal: true
    dim: true
    focus: true
    closePolicy: T.Popup.CloseOnEscape | T.Popup.CloseOnPressOutside

    width: Math.min(parent ? parent.width * 0.72 : 560, VLCStyle.dp(540, VLCStyle.scale))
    height: Math.min(parent ? parent.height * 0.78 : 420, VLCStyle.dp(340, VLCStyle.scale))
    anchors.centerIn: parent
    padding: 0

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
        urlField.text = ""
        nameField.text = ""
        saveToPlaylistCheck.checked = true
        open()
        urlField.forceActiveFocus()
    }

    T.Overlay.modal: Rectangle { color: Qt.rgba(0, 0, 0, 0.65) }

    background: Rectangle {
        radius: VLCStyle.dialog_radius
        color: theme.palette.isDark ? "#141416" : "#F7F7F9"
        border.width: 1
        border.color: theme.palette.isDark ? Qt.rgba(1, 1, 1, 0.14) : Qt.rgba(0, 0, 0, 0.14)
    }

    contentItem: ColumnLayout {
        anchors.fill: parent
        anchors.margins: VLCStyle.dp(20, VLCStyle.scale)
        spacing: VLCStyle.dp(12, VLCStyle.scale)

        RowLayout {
            Layout.fillWidth: true
            spacing: VLCStyle.dp(10, VLCStyle.scale)

            Image {
                Layout.preferredWidth: VLCStyle.dp(20, VLCStyle.scale)
                Layout.preferredHeight: VLCStyle.dp(20, VLCStyle.scale)
                sourceSize: Qt.size(VLCStyle.dp(40, VLCStyle.scale), VLCStyle.dp(40, VLCStyle.scale))
                source: SVGColorImage.colorize("qrc:///twotone/open_network.svg")
                            .color1(theme.fg.primary)
                            .accent(theme.accent)
                            .uri()
            }

            T.Label {
                Layout.fillWidth: true
                text: qsTr("Open Network Stream")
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

        T.Label {
            text: qsTr("Network URL (HTTP, HTTPS, RTSP, HLS, MMS, RTMP)")
            color: theme.fg.secondary
            font.pixelSize: VLCStyle.fontSize_small
        }

        Widgets.TextFieldExt {
            id: urlField
            Layout.fillWidth: true
            implicitHeight: VLCStyle.dp(34, VLCStyle.scale)
            radius: VLCStyle.button_radius
            placeholderText: "https://example.com/stream.m3u8"
            onAccepted: playNowBtn.clicked()
        }

        T.Label {
            text: qsTr("Stream Name / Playlist Group (optional)")
            color: theme.fg.secondary
            font.pixelSize: VLCStyle.fontSize_small
        }

        Widgets.TextFieldExt {
            id: nameField
            Layout.fillWidth: true
            implicitHeight: VLCStyle.dp(34, VLCStyle.scale)
            radius: VLCStyle.button_radius
            placeholderText: qsTr("e.g. Live News, IPTV, Radio")
        }

        Widgets.CheckBoxExt {
            id: saveToPlaylistCheck
            checked: true
            text: qsTr("Save to Network Stream Playlists")
        }

        Item { Layout.fillHeight: true }

        RowLayout {
            Layout.fillWidth: true
            spacing: VLCStyle.dp(8, VLCStyle.scale)

            Widgets.ButtonExt {
                text: qsTr("Advanced Capture...")
                onClicked: {
                    root.close()
                    DialogsProvider.openNetDialog()
                }
            }

            Item { Layout.fillWidth: true }

            Widgets.ButtonExt {
                text: qsTr("Cancel")
                onClicked: root.close()
            }

            Widgets.ButtonExt {
                id: enqueueBtn
                enabled: urlField.text.trim() !== ""
                text: qsTr("Enqueue")
                onClicked: {
                    const u = urlField.text.trim()
                    if (saveToPlaylistCheck.checked)
                        Redesign.addStreamPlaylist(nameField.text.trim() || u, [u])
                    MainPlaylistController.append([u], false)
                    root.close()
                }
            }

            T.Button {
                id: playNowBtn
                enabled: urlField.text.trim() !== ""
                padding: 0
                leftPadding: VLCStyle.dp(16, VLCStyle.scale)
                rightPadding: VLCStyle.dp(16, VLCStyle.scale)
                implicitWidth: Math.max(VLCStyle.dp(80, VLCStyle.scale), implicitContentWidth + leftPadding + rightPadding)
                implicitHeight: VLCStyle.dp(34, VLCStyle.scale)
                background: Rectangle { radius: VLCStyle.button_radius; color: parent.enabled ? theme.accent : Qt.rgba(1, 1, 1, 0.15) }
                contentItem: T.Label { text: qsTr("Play"); color: "#FFFFFF"; font.weight: Font.DemiBold; horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter }
                onClicked: {
                    const u = urlField.text.trim()
                    if (saveToPlaylistCheck.checked)
                        Redesign.addStreamPlaylist(nameField.text.trim() || u, [u])
                    MainPlaylistController.append([u], true)
                    root.close()
                }
            }
        }
    }
}
