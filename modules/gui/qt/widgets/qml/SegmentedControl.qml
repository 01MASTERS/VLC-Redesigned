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

import VLC.Style

// Joined row of mutually exclusive choices: model is [{ text, value }]
Rectangle {
    id: root

    property var model: []
    property var value

    signal activated(var value)

    readonly property ColorContext colorContext: ColorContext {
        id: theme
        colorSet: ColorContext.Window
    }

    implicitWidth: row.implicitWidth
    implicitHeight: VLCStyle.dp(26, VLCStyle.scale)
    radius: VLCStyle.dp(3, VLCStyle.scale)
    color: Qt.alpha(theme.fg.primary, 0.08)
    opacity: enabled ? 1.0 : 0.45

    RowLayout {
        id: row
        anchors.fill: parent
        spacing: 1

        Repeater {
            model: root.model
            T.AbstractButton {
                id: segment
                required property var modelData

                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.preferredWidth: 1 // equal widths
                Layout.minimumWidth: label.implicitWidth + VLCStyle.dp(12, VLCStyle.scale)
                hoverEnabled: true
                activeFocusOnTab: true
                checked: root.value === modelData.value
                Accessible.role: Accessible.RadioButton
                Accessible.name: modelData.text
                Accessible.checked: checked
                onClicked: root.activated(modelData.value)

                background: Rectangle {
                    radius: root.radius
                    color: segment.checked ? Qt.alpha(theme.accent, 0.25)
                                           : Qt.alpha(theme.fg.primary, segment.hovered ? 0.08 : 0.0)
                    border.width: segment.visualFocus ? 1 : 0
                    border.color: theme.visualFocus
                }

                contentItem: T.Label {
                    id: label
                    text: segment.modelData.text
                    color: segment.checked ? theme.accent : theme.fg.secondary
                    font.pixelSize: VLCStyle.fontSize_small
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                }
            }
        }
    }
}
