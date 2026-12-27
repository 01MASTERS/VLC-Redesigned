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
import VLC.Util

T.ToolButton {
    id: extdSettingsBtn

    property bool paintOnly: false

    Accessible.name: qsTr("Quick Preferences")
    AccessibleCompat.id: "extendedSettingsButton"

    checked: MainCtx.quickPrefsVisible
    enabled: !paintOnly
    flat: true
    padding: 0
    implicitWidth: VLCStyle.dp(28, VLCStyle.scale)
    implicitHeight: VLCStyle.dp(28, VLCStyle.scale)

    T.ToolTip.visible: hovered || visualFocus
    T.ToolTip.delay: VLCStyle.delayToolTipAppear
    T.ToolTip.text: qsTr("Quick Preferences")

    readonly property ColorContext colorContext: ColorContext {
        id: theme
        colorSet: ColorContext.ToolButton
        enabled: extdSettingsBtn.enabled || extdSettingsBtn.paintOnly
        hovered: extdSettingsBtn.hovered
        focused: extdSettingsBtn.visualFocus
        pressed: extdSettingsBtn.down
    }

    onClicked: MainCtx.quickPrefsVisible = !MainCtx.quickPrefsVisible

    background: Widgets.AnimatedBackground {
        radius: VLCStyle.button_radius
        border.color: extdSettingsBtn.visualFocus ? theme.visualFocus : "transparent"
        color: extdSettingsBtn.hovered || extdSettingsBtn.checked
               ? Qt.alpha(theme.fg.primary, 0.1) : "transparent"
    }

    contentItem: Item {
        Image {
            anchors.centerIn: parent
            opacity: MainCtx.quickPrefsVisible ? 1.0 : theme.fg.primary.a // SVG colors have no alpha
            width: VLCStyle.dp(18, VLCStyle.scale)
            height: VLCStyle.dp(18, VLCStyle.scale)
            sourceSize: Qt.size(width * 2, height * 2)
            source: SVGColorImage.colorize("qrc:///twotone/quick_prefs.svg")
                        .color1(MainCtx.quickPrefsVisible ? theme.accent : theme.fg.primary)
                        .uri()
        }
    }
}
