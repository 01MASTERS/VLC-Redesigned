/*****************************************************************************
 * Copyright (C) 2020 VLC authors and VideoLAN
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
import QtQuick.Layouts
import QtQuick.Templates as T

import VLC.MainInterface
import VLC.Player
import VLC.Style
import VLC.Widgets as Widgets
import VLC.Util

FocusScope {
    id: resumePanel

    property int maxWidth: VLCStyle.dp(520, VLCStyle.scale)

    implicitHeight: pillContainer.implicitHeight
    implicitWidth: Math.min(maxWidth > 0 ? maxWidth : VLCStyle.dp(520, VLCStyle.scale), pillContainer.implicitWidth)

    baselineOffset: pillLabel.baselineOffset

    visible: false
    enabled: visible

    Accessible.role: Accessible.Dialog
    Accessible.name: qsTr("Resume dialog")

    signal hidden()

    function showResumePanel() {
        resumePanel.visible = true
        continueBtn.forceActiveFocus()
        resumeTimeout.start()
    }

    function hideResumePanel() {
        resumeTimeout.stop()
        resumePanel.visible = false
        Player.acknowledgeRestoreCallback()
        hidden()
    }

    Timer {
        id: resumeTimeout
        interval: 12000
        onTriggered: {
            resumePanel.visible = false
            hidden()
        }
    }

    Connections {
        target: Player
        function onCanRestorePlaybackChanged() {
            if (Player.canRestorePlayback) {
                showResumePanel()
            } else {
                hideResumePanel()
            }
        }
    }

    readonly property ColorContext colorContext: ColorContext {
        id: theme
        colorSet: ColorContext.Window
    }

    Component.onCompleted: {
        if (Player.canRestorePlayback) {
            showResumePanel()
        }
    }

    Navigation.cancelAction: function() {
        hideResumePanel()
    }

    Rectangle {
        id: pillContainer
        anchors.centerIn: parent
        implicitWidth: pillRow.implicitWidth + VLCStyle.dp(24, VLCStyle.scale)
        implicitHeight: VLCStyle.dp(42, VLCStyle.scale)
        radius: VLCStyle.dialog_radius
        color: theme.palette.isDark ? Qt.rgba(0.09, 0.09, 0.1, 0.94) : Qt.rgba(0.96, 0.96, 0.97, 0.96)
        border.width: 1
        border.color: theme.palette.isDark ? Qt.rgba(1, 1, 1, 0.14) : Qt.rgba(0, 0, 0, 0.12)

        RowLayout {
            id: pillRow
            anchors.centerIn: parent
            spacing: VLCStyle.dp(12, VLCStyle.scale)

            T.Label {
                id: pillLabel
                text: qsTr("You already watched part of this file")
                color: theme.fg.primary
                font.pixelSize: VLCStyle.fontSize_normal
                font.weight: Font.Medium
                elide: Text.ElideRight
                Layout.maximumWidth: VLCStyle.dp(270, VLCStyle.scale)
            }

            T.Button {
                id: continueBtn
                AccessibleCompat.id: "resumeContinueButton"
                focus: true
                padding: 0
                leftPadding: VLCStyle.dp(14, VLCStyle.scale)
                rightPadding: VLCStyle.dp(14, VLCStyle.scale)
                implicitWidth: implicitContentWidth + leftPadding + rightPadding
                implicitHeight: VLCStyle.dp(28, VLCStyle.scale)
                hoverEnabled: true

                contentItem: T.Label {
                    text: qsTr("Continue Watching")
                    color: "#FFFFFF"
                    font.pixelSize: VLCStyle.fontSize_small
                    font.weight: Font.DemiBold
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                }

                background: Rectangle {
                    radius: VLCStyle.button_radius
                    color: parent.hovered ? Qt.lighter(theme.accent, 1.12) : theme.accent
                }

                onClicked: {
                    Player.restorePlaybackPos()
                    hideResumePanel()
                }

                Navigation.parentItem: resumePanel
                Navigation.rightItem: closeBtn
                Keys.priority: Keys.AfterItem
                Keys.onPressed: (event) => continueBtn.Navigation.defaultKeyAction(event)
            }

            T.Button {
                id: closeBtn
                AccessibleCompat.id: "resumeDismissButton"
                implicitWidth: VLCStyle.dp(24, VLCStyle.scale)
                implicitHeight: VLCStyle.dp(24, VLCStyle.scale)
                padding: 0
                hoverEnabled: true

                contentItem: Widgets.IconLabel {
                    text: VLCIcons.close
                    color: parent.hovered ? theme.fg.primary : theme.fg.secondary
                    font.pixelSize: VLCStyle.dp(12, VLCStyle.scale)
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                }

                background: Rectangle {
                    radius: VLCStyle.button_radius
                    color: parent.hovered ? (theme.palette.isDark ? Qt.rgba(1, 1, 1, 0.12) : Qt.rgba(0, 0, 0, 0.08)) : "transparent"
                }

                onClicked: hideResumePanel()

                Navigation.parentItem: resumePanel
                Navigation.leftItem: continueBtn
                Keys.priority: Keys.AfterItem
                Keys.onPressed: (event) => closeBtn.Navigation.defaultKeyAction(event)
            }
        }
    }
}
