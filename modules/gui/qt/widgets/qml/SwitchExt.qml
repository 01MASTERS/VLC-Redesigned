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

import VLC.Style

// Rectangular [ON][#] / [#][OFF] switch
T.Switch {
    id: control

    implicitWidth: VLCStyle.dp(44, VLCStyle.scale)
    implicitHeight: VLCStyle.dp(20, VLCStyle.scale)
    hoverEnabled: true

    readonly property ColorContext colorContext: ColorContext {
        id: theme
        colorSet: ColorContext.ButtonStandard
        enabled: control.enabled
        hovered: control.hovered
        focused: control.visualFocus
    }

    indicator: Rectangle {
        anchors.fill: parent
        radius: VLCStyle.dp(3, VLCStyle.scale)
        opacity: control.enabled ? 1.0 : 0.45
        color: control.checked ? Qt.alpha(theme.accent, 0.25) : Qt.alpha(theme.fg.primary, 0.08)
        border.width: control.visualFocus ? 1 : 0
        border.color: theme.visualFocus

        T.Label {
            x: control.checked ? 0 : parent.width - width
            width: parent.width - thumb.width
            height: parent.height
            text: control.checked ? qsTr("ON") : qsTr("OFF")
            color: control.checked ? theme.accent : theme.fg.secondary
            font.pixelSize: VLCStyle.dp(9, VLCStyle.scale)
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
            Accessible.ignored: true
        }

        Rectangle {
            id: thumb
            x: control.checked ? parent.width - width : 0
            width: VLCStyle.dp(18, VLCStyle.scale)
            height: parent.height
            radius: parent.radius
            color: control.checked ? theme.accent : Qt.alpha(theme.fg.primary, 0.4)

            Behavior on x {
                NumberAnimation { duration: VLCStyle.duration_short; easing.type: Easing.OutCubic }
            }
        }
    }
}
