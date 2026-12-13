/*****************************************************************************
 * Copyright (C) 2021-2026 VLC authors and VideoLAN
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

import VLC.MainInterface
import VLC.Widgets as Widgets
import VLC.Style
import VLC.Player
import VLC.Playlist
import VLC.Util

T.Control {
    id: root

    property bool paintOnly: false

    readonly property ColorContext colorContext: ColorContext {
        id: theme
        colorSet: ColorContext.ButtonAccent
        enabled: root.enabled || root.paintOnly
        focused: root.activeFocus
        hovered: root.cursorInside
        pressed: mouseArea.pressed && cursorInside
    }

    property bool _keyOkPressed: false
    property alias cursorInside: mouseArea.containsMouse

    implicitWidth: Math.max(VLCStyle.playButton_width, implicitBackgroundWidth + leftInset + rightInset)
    implicitHeight: Math.max(VLCStyle.playButton_height, implicitBackgroundHeight + topInset + bottomInset)

    scale: (_keyOkPressed || (mouseArea.pressed && cursorInside)) ? 0.96 : 1.00

    Accessible.role: Accessible.Button
    Accessible.name: qsTr("Play/Pause")
    AccessibleCompat.id: "playButton"
    Accessible.checkable: true
    Accessible.checked: Player.playingState !== Player.PLAYING_STATE_PAUSED
                        && Player.playingState !== Player.PLAYING_STATE_STOPPED
    Accessible.onPressAction: MainPlaylistController.togglePlayPause()
    Accessible.onToggleAction: MainPlaylistController.togglePlayPause()

    T.ToolTip.visible: hovered || visualFocus
    T.ToolTip.delay: VLCStyle.delayToolTipAppear
    T.ToolTip.text: root.Accessible.name

    Keys.onPressed: (event) => {
        if (KeyHelper.matchOk(event)) {
            if (!event.isAutoRepeat)
                _keyOkPressed = true
            event.accepted = true
        }
        Navigation.defaultKeyAction(event)
    }

    Keys.onReleased: (event) => {
        if (KeyHelper.matchOk(event)) {
            if (!event.isAutoRepeat) {
                _keyOkPressed = false
                if (Player.playingState !== Player.PLAYING_STATE_STOPPED)
                    MainPlaylistController.togglePlayPause()
                else
                    MainPlaylistController.play()
            }
            event.accepted = true
        }
    }

    MouseArea {
        id: mouseArea
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        enabled: !root.paintOnly

        onPressed: root.forceActiveFocus(Qt.MouseFocusReason)
        onClicked: (mouse) => {
            MainPlaylistController.togglePlayPause()
            mouse.accepted = true
        }
        onPressAndHold: (mouse) => {
            MainPlaylistController.stop()
            mouse.accepted = true
        }
    }

    contentItem: T.Label {
        text: {
            const st = Player.playingState
            if (!root.paintOnly
                    && st !== Player.PLAYING_STATE_PAUSED
                    && st !== Player.PLAYING_STATE_STOPPED)
                return VLCIcons.pause_filled
            return VLCIcons.play_filled
        }

        color: theme.fg.primary
        font.pixelSize: VLCStyle.dp(15, VLCStyle.scale)
        font.family: VLCIcons.fontFamily
        verticalAlignment: Text.AlignVCenter
        horizontalAlignment: Text.AlignHCenter
        Accessible.ignored: true
    }

    background: Rectangle {
        id: innerRectangle
        implicitWidth: VLCStyle.playButton_width
        implicitHeight: VLCStyle.playButton_height
        radius: VLCStyle.playButton_radius

        color: {
            if (mouseArea.pressed || _keyOkPressed)
                return theme.bg.primary.darker(1.12)
            if (root.cursorInside)
                return theme.bg.primary.lighter(1.1)
            return theme.bg.primary
        }

        border.width: root.visualFocus ? VLCStyle.dp(2, VLCStyle.scale) : 0
        border.color: theme.visualFocus

        Widgets.RoundedRectangleShadow {
            visible: root.cursorInside
            blurRadius: VLCStyle.dp(10, VLCStyle.scale)
            yOffset: VLCStyle.dp(3, VLCStyle.scale)
            color: Qt.alpha(theme.accent, 0.35)
        }
    }
}
