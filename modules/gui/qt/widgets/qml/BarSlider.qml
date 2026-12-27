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

// Thick slider sharing the look of the seek bar, optionally labelled underneath
T.Slider {
    id: control

    property var labels: []
    // where the fill starts, e.g. 0 for a -10..+10 slider
    property real origin: from

    readonly property ColorContext colorContext: ColorContext {
        id: theme
        colorSet: ColorContext.Slider
        enabled: control.enabled
        focused: control.visualFocus
        hovered: control.hovered
    }

    readonly property int _barHeight: VLCStyle.dp(12, VLCStyle.scale)

    implicitWidth: VLCStyle.dp(180, VLCStyle.scale)
    implicitHeight: _barHeight + VLCStyle.dp(4, VLCStyle.scale) + (labels.length > 0 ? VLCStyle.dp(16, VLCStyle.scale) : 0)
    opacity: enabled ? 1.0 : 0.45

    handle: Rectangle {
        x: control.visualPosition * (control.width - width)
        width: VLCStyle.dp(6, VLCStyle.scale)
        height: control._barHeight + VLCStyle.dp(4, VLCStyle.scale)
        radius: VLCStyle.dp(2, VLCStyle.scale)
        color: theme.accent
        border.width: control.visualFocus ? 1 : 0
        border.color: theme.fg.primary
    }

    background: Item {
        Rectangle {
            id: track
            y: VLCStyle.dp(2, VLCStyle.scale)
            width: parent.width
            height: control._barHeight
            radius: VLCStyle.dp(2, VLCStyle.scale)
            color: theme.palette?.isDark ? "#000000" : Qt.rgba(0, 0, 0, 0.14)

            Rectangle {
                readonly property real start: (control.origin - control.from) / (control.to - control.from) * parent.width
                readonly property real end: control.position * parent.width
                x: Math.min(start, end)
                width: Math.abs(end - start)
                height: parent.height
                radius: parent.radius
                color: Qt.alpha(theme.accent, theme.palette?.isDark ? 0.25 : 0.45)
            }
        }

        Repeater {
            model: control.labels
            T.Label {
                required property string modelData
                required property int index
                readonly property real center: index / Math.max(1, control.labels.length - 1) * control.width
                x: Math.max(0, Math.min(control.width - width, center - width / 2))
                anchors.top: track.bottom
                anchors.topMargin: VLCStyle.dp(4, VLCStyle.scale)
                text: modelData
                color: theme.fg.secondary
                font.pixelSize: VLCStyle.dp(9, VLCStyle.scale)
            }
        }
    }
}
