/*****************************************************************************
 * Copyright (C) 2020-2026 VLC authors and VideoLAN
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
import VLC.Style
import VLC.Widgets as Widgets
import VLC.Util

T.Popup {
    id: root

    property string initialTab: "subtitles"
    property string activeTab: initialTab
    property var preferredWidth: VLCStyle.dp(296, VLCStyle.scale)

    width: preferredWidth
    height: Math.min(VLCStyle.dp(370, VLCStyle.scale), Math.max(VLCStyle.dp(250, VLCStyle.scale), mainCol.implicitHeight + padding * 2))
    padding: VLCStyle.dp(10, VLCStyle.scale)

    onAboutToShow: activeTab = initialTab
    onOpened: forceActiveFocus() // or Escape goes to the player

    readonly property ColorContext colorContext: ColorContext {
        id: theme
        colorSet: ColorContext.Window
    }

    background: Rectangle {
        color: theme.bg.primary
        radius: VLCStyle.card_radius
        border.width: VLCStyle.border
        border.color: theme.palette.isDark ? "#282828" : theme.border

        Widgets.RoundedRectangleShadow {
            yOffset: VLCStyle.dp(8, VLCStyle.scale)
            blurRadius: VLCStyle.dp(24, VLCStyle.scale)
            opacity: 0.5
            color: Qt.rgba(0, 0, 0, 0.75)
        }
    }

    component CheckableOptionRow: T.ItemDelegate {
        id: optRow
        property bool isSelected: false
        Layout.fillWidth: true
        implicitHeight: VLCStyle.dp(30, VLCStyle.scale)
        hoverEnabled: true
        padding: 0
        leftPadding: VLCStyle.dp(6, VLCStyle.scale)
        rightPadding: VLCStyle.dp(6, VLCStyle.scale)

        background: Rectangle {
            radius: VLCStyle.button_radius
            color: optRow.hovered ? Qt.alpha(theme.fg.primary, 0.08) : "transparent"
        }

        contentItem: RowLayout {
            spacing: VLCStyle.dp(8, VLCStyle.scale)

            T.Label {
                Layout.preferredWidth: VLCStyle.dp(14, VLCStyle.scale)
                text: optRow.isSelected ? "✓" : ""
                color: theme.accent
                font.pixelSize: VLCStyle.fontSize_normal
                font.bold: true
            }

            T.Label {
                Layout.fillWidth: true
                text: optRow.text
                color: optRow.isSelected ? theme.fg.primary : theme.fg.secondary
                font.pixelSize: VLCStyle.fontSize_normal
                elide: Text.ElideRight
            }
        }
    }

    contentItem: ColumnLayout {
        id: mainCol
        spacing: VLCStyle.dp(8, VLCStyle.scale)

        Widgets.IconTabBar {
            Layout.fillWidth: true
            model: [{ text: qsTr("Video"), icon: "video", value: "video" },
                    { text: qsTr("Audio"), icon: "audio_waves", value: "audio" },
                    { text: qsTr("Subtitles"), icon: "subtitles_cc", value: "subtitles" }]
            value: root.activeTab
            onActivated: (tab) => root.activeTab = tab
        }

        Flickable {
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.preferredHeight: VLCStyle.dp(230, VLCStyle.scale)
            contentHeight: tabContentCol.implicitHeight
            clip: true

            ColumnLayout {
                id: tabContentCol
                width: parent.width
                spacing: VLCStyle.dp(6, VLCStyle.scale)

                // AUDIO TAB
                ColumnLayout {
                    visible: root.activeTab === "audio"
                    Layout.fillWidth: true
                    spacing: VLCStyle.dp(4, VLCStyle.scale)

                    T.Label {
                        text: qsTr("Embedded Tracks")
                        color: Qt.alpha(theme.fg.secondary, 0.7)
                        font.pixelSize: VLCStyle.fontSize_small
                        font.weight: Font.DemiBold
                    }

                    CheckableOptionRow {
                        text: qsTr("None")
                        isSelected: audioRepeater.selectedCount === 0
                        onClicked: {
                            for (let i = 0; i < Player.audioTracks.count; ++i)
                                Player.audioTracks.setData(Player.audioTracks.index(i, 0), false, Qt.CheckStateRole)
                        }
                    }

                    Repeater {
                        id: audioRepeater
                        property int selectedCount: 0
                        model: Player.audioTracks
                        delegate: CheckableOptionRow {
                            required property var model
                            text: model.display
                            isSelected: Boolean(model.checked)
                            onIsSelectedChanged: audioRepeater.selectedCount += isSelected ? 1 : -1
                            Component.onDestruction: if (isSelected) audioRepeater.selectedCount -= 1
                            onClicked: model.checked = !model.checked
                        }
                    }

                    Rectangle {
                        Layout.fillWidth: true
                        Layout.topMargin: VLCStyle.dp(4, VLCStyle.scale)
                        Layout.bottomMargin: VLCStyle.dp(4, VLCStyle.scale)
                        implicitHeight: 1
                        color: theme.palette.isDark ? "#262626" : theme.separator
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        T.Label {
                            Layout.fillWidth: true
                            text: qsTr("Output Device")
                            color: Qt.alpha(theme.fg.secondary, 0.7)
                            font.pixelSize: VLCStyle.fontSize_small
                            font.weight: Font.DemiBold
                        }
                        Widgets.IconToolButton {
                            font.pixelSize: VLCStyle.dp(13, VLCStyle.scale)
                            text: VLCIcons.clear
                            description: qsTr("Refresh devices")
                            onClicked: Player.audioDevices.setData(Player.audioDevices.index(0, 0), true, Qt.CheckStateRole)
                        }
                    }

                    Repeater {
                        model: Player.audioDevices
                        delegate: CheckableOptionRow {
                            required property var model
                            text: model.display
                            isSelected: Boolean(model.checked)
                            onClicked: model.checked = true
                        }
                    }
                }

                // SUBTITLES TAB
                ColumnLayout {
                    visible: root.activeTab === "subtitles"
                    Layout.fillWidth: true
                    spacing: VLCStyle.dp(4, VLCStyle.scale)

                    T.Label {
                        text: qsTr("Embedded Tracks")
                        color: Qt.alpha(theme.fg.secondary, 0.7)
                        font.pixelSize: VLCStyle.fontSize_small
                        font.weight: Font.DemiBold
                    }

                    CheckableOptionRow {
                        text: qsTr("None")
                        isSelected: subtitleRepeater.selectedCount === 0
                        onClicked: {
                            for (let i = 0; i < Player.subtitleTracks.count; ++i)
                                Player.subtitleTracks.setData(Player.subtitleTracks.index(i, 0), false, Qt.CheckStateRole)
                        }
                    }

                    Repeater {
                        id: subtitleRepeater
                        property int selectedCount: 0
                        model: Player.subtitleTracks
                        delegate: CheckableOptionRow {
                            required property var model
                            text: model.display
                            isSelected: Boolean(model.checked)
                            onIsSelectedChanged: subtitleRepeater.selectedCount += isSelected ? 1 : -1
                            Component.onDestruction: if (isSelected) subtitleRepeater.selectedCount -= 1
                            onClicked: model.checked = !model.checked
                        }
                    }

                    Rectangle {
                        Layout.fillWidth: true
                        Layout.topMargin: VLCStyle.dp(4, VLCStyle.scale)
                        Layout.bottomMargin: VLCStyle.dp(4, VLCStyle.scale)
                        implicitHeight: 1
                        color: theme.palette.isDark ? "#262626" : theme.separator
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        T.Label {
                            Layout.fillWidth: true
                            text: qsTr("External Tracks")
                            color: Qt.alpha(theme.fg.secondary, 0.7)
                            font.pixelSize: VLCStyle.fontSize_small
                            font.weight: Font.DemiBold
                        }
                        Widgets.IconToolButton {
                            font.pixelSize: VLCStyle.dp(15, VLCStyle.scale)
                            text: VLCIcons.add
                            description: qsTr("Add Subtitles...")
                            onClicked: {
                                root.close()
                                Redesign.openSubtitlesBatchDialog(0)
                            }
                        }
                    }

                    T.Label {
                        property string paired: Player.isStarted ? Redesign.pairedSubtitleForMedia(Player.url ? Player.url.toString() : "") : ""
                        visible: paired !== ""
                        Layout.fillWidth: true
                        Layout.leftMargin: VLCStyle.dp(6, VLCStyle.scale)
                        text: "✓  " + (paired ? paired.split("/").pop().split("\\").pop() : "")
                        color: theme.fg.primary
                        font.pixelSize: VLCStyle.fontSize_small
                        elide: Text.ElideMiddle
                    }
                }

                // VIDEO TAB
                ColumnLayout {
                    visible: root.activeTab === "video"
                    Layout.fillWidth: true
                    spacing: VLCStyle.dp(4, VLCStyle.scale)

                    T.Label {
                        text: qsTr("Video Tracks")
                        color: Qt.alpha(theme.fg.secondary, 0.7)
                        font.pixelSize: VLCStyle.fontSize_small
                        font.weight: Font.DemiBold
                    }

                    Repeater {
                        model: Player.videoTracks
                        delegate: CheckableOptionRow {
                            required property var model
                            text: model.display
                            isSelected: Boolean(model.checked)
                            onClicked: model.checked = !model.checked
                        }
                    }
                }
            }
        }

        // Bottom "Show Preferences" button matching screenshots 09/10/11
        T.Button {
            Layout.fillWidth: true
            implicitHeight: VLCStyle.dp(32, VLCStyle.scale)
            hoverEnabled: true
            onClicked: {
                if (root.activeTab === "video")
                    MainCtx.quickPrefsTab = 1
                else if (root.activeTab === "audio")
                    MainCtx.quickPrefsTab = 2
                else
                    MainCtx.quickPrefsTab = 3
                MainCtx.quickPrefsVisible = true
                root.close()
            }

            background: Rectangle {
                radius: VLCStyle.button_radius
                color: parent.hovered ? (theme.palette.isDark ? "#252525" : Qt.alpha(theme.fg.primary, 0.08))
                                      : (theme.palette.isDark ? "#1C1C1C" : theme.bg.primary)
                border.width: VLCStyle.border
                border.color: theme.palette.isDark ? "#2C2C2C" : theme.border
            }

            contentItem: T.Label {
                text: qsTr("Show Preferences")
                color: theme.fg.primary
                font.pixelSize: VLCStyle.fontSize_normal
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter
            }
        }
    }
}
