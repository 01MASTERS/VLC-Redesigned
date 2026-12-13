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

T.Switch {
    id: control

    implicitWidth: VLCStyle.dp(38, VLCStyle.scale)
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
        x: control.leftPadding
        y: (control.height - height) / 2
        width: VLCStyle.dp(38, VLCStyle.scale)
        height: VLCStyle.dp(20, VLCStyle.scale)
        radius: height / 2
        opacity: control.enabled ? 1.0 : 0.45

        color: control.checked
               ? theme.accent
               : (theme.palette.isDark ? Qt.rgba(1, 1, 1, 0.2) : Qt.rgba(0, 0, 0, 0.2))
        border.width: control.visualFocus ? 2 : 1
        border.color: control.visualFocus ? theme.visualFocus
                                          : (control.checked ? theme.accent : (theme.palette.isDark ? Qt.rgba(1, 1, 1, 0.14) : Qt.rgba(0, 0, 0, 0.14)))

        Behavior on color {
            ColorAnimation { duration: 120 }
        }

        Rectangle {
            id: thumb
            x: control.checked ? (parent.width - width - 3) : 3
            y: (parent.height - height) / 2
            width: parent.height - 6
            height: parent.height - 6
            radius: height / 2
            color: "#FFFFFF"

            Behavior on x {
                NumberAnimation { duration: 120; easing.type: Easing.OutCubic }
            }
        }
    }
}
