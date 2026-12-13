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
import QtQuick.Controls.Basic as Controls
import QtQuick.Templates as T
import QtQuick.Layouts

import VLC.MainInterface
import VLC.Style
import VLC.Widgets as Widgets
import VLC.Player
import VLC.Util

T.Popup {
    id: root

    modal: true
    dim: true
    focus: true
    closePolicy: T.Popup.CloseOnEscape | T.Popup.CloseOnPressOutside

    width: Math.min(parent ? parent.width * 0.90 : 980, VLCStyle.dp(980, VLCStyle.scale))
    height: Math.min(parent ? parent.height * 0.88 : 660, VLCStyle.dp(660, VLCStyle.scale))
    anchors.centerIn: parent
    padding: 0

    property int selectedCategory: 0
    property string searchQuery: ""
    property int rev: 0
    property bool showAdvancedInterface: false
    property bool showAdvancedSubtitles: false
    property bool showAdvancedCodecs: false

    readonly property var categories: [
        { section: qsTr("App"), title: qsTr("Interface"), idx: 0 },
        { section: qsTr("App"), title: qsTr("Hotkeys"), idx: 1 },
        { section: qsTr("Media"), title: qsTr("Playback"), idx: 2 },
        { section: qsTr("Media"), title: qsTr("Video"), idx: 3 },
        { section: qsTr("Media"), title: qsTr("Audio"), idx: 4 },
        { section: qsTr("Media"), title: qsTr("Subtitles & OSD"), idx: 5 },
        { section: qsTr("Media"), title: qsTr("Media Library"), idx: 6 },
        { section: qsTr("Media"), title: qsTr("Stream / Network"), idx: 7 },
        { section: qsTr("Media"), title: qsTr("Recording & Captures"), idx: 8 },
        { section: qsTr("System"), title: qsTr("Input / Codecs"), idx: 9 },
        { section: qsTr("System"), title: qsTr("Privacy"), idx: 10 },
        { section: qsTr("System"), title: qsTr("Plugins & Extensions"), idx: 11 },
        { section: qsTr("System"), title: qsTr("Developer"), idx: 12 }
    ]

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

    function openCategory(idx) {
        selectedCategory = Math.max(0, Math.min(idx, categories.length - 1))
        searchQuery = ""
        searchField.text = ""
        rev += 1
        open()
        forceActiveFocus()
    }

    function matchesSearch(title, subtitle) {
        const q = searchQuery.trim().toLowerCase()
        if (q === "")
            return true
        return String(title).toLowerCase().indexOf(q) !== -1
            || String(subtitle).toLowerCase().indexOf(q) !== -1
    }

    component InfoBadge : T.Button {
        property string tip: ""
        visible: tip !== ""
        implicitWidth: VLCStyle.dp(18, VLCStyle.scale)
        implicitHeight: VLCStyle.dp(18, VLCStyle.scale)
        padding: 0
        hoverEnabled: true
        T.ToolTip.visible: hovered
        T.ToolTip.delay: 150
        T.ToolTip.text: tip
        background: Rectangle {
            radius: 9
            color: parent.hovered ? Qt.rgba(theme.accent.r, theme.accent.g, theme.accent.b, 0.28)
                                  : (theme.palette.isDark ? Qt.rgba(1, 1, 1, 0.1) : Qt.rgba(0, 0, 0, 0.08))
        }
        contentItem: T.Label {
            text: "i"
            color: theme.fg.secondary
            font.pixelSize: VLCStyle.dp(10, VLCStyle.scale)
            font.weight: Font.Bold
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
        }
    }

    component SettingRow : Rectangle {
        id: sRow
        property string title: ""
        property string subtitle: ""
        property string infoTip: ""
        default property alias controlContent: controlSlot.data

        visible: root.matchesSearch(title, subtitle) || root.matchesSearch(root.categories[root.selectedCategory].title, "")
        Layout.fillWidth: true
        implicitHeight: Math.max(VLCStyle.dp(54, VLCStyle.scale), innerRow.implicitHeight + VLCStyle.dp(18, VLCStyle.scale))
        radius: VLCStyle.card_radius
        color: theme.palette.isDark ? "#19191C" : "#EFEFF3"
        border.width: 1
        border.color: theme.palette.isDark ? Qt.rgba(1, 1, 1, 0.07) : Qt.rgba(0, 0, 0, 0.07)

        RowLayout {
            id: innerRow
            anchors.fill: parent
            anchors.leftMargin: VLCStyle.dp(14, VLCStyle.scale)
            anchors.rightMargin: VLCStyle.dp(14, VLCStyle.scale)
            anchors.topMargin: VLCStyle.dp(8, VLCStyle.scale)
            anchors.bottomMargin: VLCStyle.dp(8, VLCStyle.scale)
            spacing: VLCStyle.dp(12, VLCStyle.scale)

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 2

                RowLayout {
                    spacing: VLCStyle.dp(6, VLCStyle.scale)
                    T.Label {
                        text: sRow.title
                        color: theme.fg.primary
                        font.pixelSize: VLCStyle.fontSize_normal
                        font.weight: Font.Medium
                    }
                    InfoBadge { tip: sRow.infoTip }
                }

                T.Label {
                    visible: sRow.subtitle !== ""
                    Layout.fillWidth: true
                    text: sRow.subtitle
                    color: theme.fg.secondary
                    font.pixelSize: VLCStyle.fontSize_small
                    wrapMode: Text.WordWrap
                }
            }

            RowLayout {
                id: controlSlot
                spacing: VLCStyle.dp(8, VLCStyle.scale)
            }
        }
    }

    component ConfigSwitchRow : SettingRow {
        id: switchRow
        property string configKey: ""
        property bool fallback: false
        property bool valueState: { void(root.rev); return Redesign.getConfigBool(configKey, fallback) }
        Widgets.SwitchExt {
            checked: switchRow.valueState
            onToggled: {
                Redesign.setConfigBool(switchRow.configKey, checked)
                root.rev += 1
            }
        }
    }

    component ConfigComboRow : SettingRow {
        id: comboRow
        property string configKey: ""
        property var choices: []
        property string strFallback: ""
        property bool isInt: false
        Widgets.ComboBoxExt {
            implicitWidth: VLCStyle.dp(200, VLCStyle.scale)
            model: comboRow.choices
            textRole: "text"
            currentIndex: {
                void(root.rev)
                const cur = comboRow.isInt
                            ? String(Redesign.getConfigInt(comboRow.configKey, parseInt(comboRow.strFallback || "0")))
                            : Redesign.getConfigString(comboRow.configKey, comboRow.strFallback)
                const list = comboRow.choices || []
                for (let i = 0; i < list.length; ++i) {
                    if (String(list[i].value) === cur)
                        return i
                }
                return 0
            }
            onActivated: (idx) => {
                const list = comboRow.choices || []
                if (idx >= 0 && idx < list.length) {
                    if (comboRow.isInt)
                        Redesign.setConfigInt(comboRow.configKey, Number(list[idx].value))
                    else
                        Redesign.setConfigString(comboRow.configKey, String(list[idx].value))
                    root.rev += 1
                }
            }
        }
    }

    T.Overlay.modal: Rectangle { color: Qt.rgba(0, 0, 0, 0.68) }

    background: Rectangle {
        radius: VLCStyle.dialog_radius
        color: theme.palette.isDark ? "#111113" : "#F8F8FA"
        border.width: 1
        border.color: theme.palette.isDark ? Qt.rgba(1, 1, 1, 0.14) : Qt.rgba(0, 0, 0, 0.14)
    }

    contentItem: RowLayout {
        anchors.fill: parent
        spacing: 0

        // LEFT NAVIGATION RAIL (13 Categorized Tabs + Inline Search)
        Item {
            Layout.preferredWidth: VLCStyle.dp(236, VLCStyle.scale)
            Layout.fillHeight: true

            Rectangle {
                anchors.fill: parent
                radius: VLCStyle.dialog_radius
                color: theme.palette.isDark ? "#151518" : "#EFEFF4"
            }

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: VLCStyle.dp(12, VLCStyle.scale)
                spacing: VLCStyle.dp(8, VLCStyle.scale)

                RowLayout {
                    Layout.fillWidth: true
                    spacing: VLCStyle.dp(8, VLCStyle.scale)

                    Image {
                        Layout.preferredWidth: VLCStyle.dp(18, VLCStyle.scale)
                        Layout.preferredHeight: VLCStyle.dp(18, VLCStyle.scale)
                        sourceSize: Qt.size(width * 2, height * 2)
                        source: SVGColorImage.colorize("qrc:///twotone/settings.svg")
                                    .color1(theme.fg.primary)
                                    .accent(theme.accent)
                                    .uri()
                    }
                    T.Label {
                        Layout.fillWidth: true
                        text: qsTr("Settings")
                        color: theme.fg.primary
                        font.pixelSize: VLCStyle.fontSize_large
                        font.weight: Font.DemiBold
                    }
                }

                Widgets.TextFieldExt {
                    id: searchField
                    Layout.fillWidth: true
                    implicitHeight: VLCStyle.dp(34, VLCStyle.scale)
                    radius: VLCStyle.button_radius
                    placeholderText: qsTr("Search settings...")
                    onTextChanged: root.searchQuery = text
                }

                ListView {
                    id: catList
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    clip: true
                    spacing: VLCStyle.dp(2, VLCStyle.scale)
                    model: root.categories

                    delegate: Item {
                        required property var modelData
                        required property int index
                        width: catList.width
                        implicitHeight: catDelegateCol.implicitHeight
                        height: implicitHeight

                        readonly property bool showHeader: index === 0
                                                           || root.categories[index - 1].section !== modelData.section

                        ColumnLayout {
                            id: catDelegateCol
                            width: parent.width
                            spacing: 2

                            T.Label {
                                visible: showHeader
                                Layout.topMargin: index === 0 ? 4 : 10
                                Layout.leftMargin: VLCStyle.dp(8, VLCStyle.scale)
                                Layout.bottomMargin: 2
                                text: modelData.section.toUpperCase()
                                color: theme.fg.secondary
                                font.pixelSize: VLCStyle.dp(10, VLCStyle.scale)
                                font.weight: Font.Bold
                            }

                            T.Button {
                                Layout.fillWidth: true
                                implicitHeight: VLCStyle.dp(32, VLCStyle.scale)
                                leftPadding: VLCStyle.dp(10, VLCStyle.scale)
                                padding: 0
                                hoverEnabled: true
                                readonly property bool sel: root.selectedCategory === modelData.idx

                                background: Rectangle {
                                    radius: VLCStyle.button_radius
                                    color: parent.sel
                                           ? Qt.rgba(theme.accent.r, theme.accent.g, theme.accent.b, 0.2)
                                           : (parent.hovered ? (theme.palette.isDark ? Qt.rgba(1, 1, 1, 0.07) : Qt.rgba(0, 0, 0, 0.05)) : "transparent")
                                    border.width: parent.sel ? 1 : 0
                                    border.color: parent.sel ? theme.accent : "transparent"
                                }

                                contentItem: T.Label {
                                    text: modelData.title
                                    color: parent.sel ? theme.accent : theme.fg.primary
                                    font.pixelSize: VLCStyle.fontSize_small
                                    font.weight: parent.sel ? Font.DemiBold : Font.Normal
                                    verticalAlignment: Text.AlignVCenter
                                    elide: Text.ElideRight
                                }

                                onClicked: root.selectedCategory = modelData.idx
                            }
                        }
                    }
                }
            }
        }

        // Divider
        Rectangle {
            Layout.preferredWidth: 1
            Layout.fillHeight: true
            color: theme.palette.isDark ? Qt.rgba(1, 1, 1, 0.08) : Qt.rgba(0, 0, 0, 0.08)
        }

        // RIGHT SETTINGS PANE
        ColumnLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.margins: VLCStyle.dp(18, VLCStyle.scale)
            spacing: VLCStyle.dp(12, VLCStyle.scale)

            RowLayout {
                Layout.fillWidth: true
                T.Label {
                    Layout.fillWidth: true
                    text: root.categories[root.selectedCategory].title
                    color: theme.fg.primary
                    font.pixelSize: VLCStyle.fontSize_xxlarge
                    font.weight: Font.DemiBold
                }

                T.Button {
                    implicitWidth: VLCStyle.dp(28, VLCStyle.scale)
                    implicitHeight: VLCStyle.dp(28, VLCStyle.scale)
                    padding: 0
                    hoverEnabled: true
                    background: Rectangle { radius: VLCStyle.button_radius; color: parent.hovered ? Qt.rgba(1, 1, 1, 0.1) : "transparent" }
                    contentItem: Widgets.IconLabel { text: VLCIcons.close; color: theme.fg.secondary; horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter }
                    onClicked: root.close()
                }
            }

            Controls.ScrollView {
                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true
                contentWidth: availableWidth

                StackLayout {
                    width: parent.width
                    currentIndex: root.selectedCategory

                    // 0: INTERFACE
                    ColumnLayout {
                        spacing: VLCStyle.dp(10, VLCStyle.scale)

                        SettingRow {
                            title: qsTr("Theme Appearance")
                            subtitle: qsTr("Switch between Dark, Light, or follow your OS theme")
                            RowLayout {
                                spacing: VLCStyle.dp(6, VLCStyle.scale)
                                Repeater {
                                    model: [
                                        { label: qsTr("Dark"), idx: 2 },
                                        { label: qsTr("Light"), idx: 1 },
                                        { label: qsTr("System"), idx: 0 }
                                    ]
                                    T.Button {
                                        required property var modelData
                                        padding: 0
                                        leftPadding: VLCStyle.dp(12, VLCStyle.scale)
                                        rightPadding: VLCStyle.dp(12, VLCStyle.scale)
                                        implicitWidth: Math.max(VLCStyle.dp(56, VLCStyle.scale), implicitContentWidth + leftPadding + rightPadding)
                                        implicitHeight: VLCStyle.dp(30, VLCStyle.scale)
                                        readonly property bool sel: MainCtx.colorScheme.currentIndex === modelData.idx
                                        background: Rectangle {
                                            radius: VLCStyle.button_radius
                                            color: parent.sel ? theme.accent : (theme.palette.isDark ? Qt.rgba(1, 1, 1, 0.08) : Qt.rgba(0, 0, 0, 0.07))
                                        }
                                        contentItem: T.Label {
                                            text: modelData.label
                                            color: parent.sel ? "#FFFFFF" : theme.fg.primary
                                            font.pixelSize: VLCStyle.fontSize_small
                                            font.weight: parent.sel ? Font.DemiBold : Font.Normal
                                            horizontalAlignment: Text.AlignHCenter
                                            verticalAlignment: Text.AlignVCenter
                                        }
                                        onClicked: MainCtx.colorScheme.currentIndex = modelData.idx
                                    }
                                }
                            }
                        }

                        SettingRow {
                            title: qsTr("Accent Color")
                            subtitle: qsTr("Personalize play buttons, progress bar, active tabs, and focus rings")
                            RowLayout {
                                spacing: VLCStyle.dp(6, VLCStyle.scale)
                                Repeater {
                                    model: MainCtx.accentColors
                                    T.Button {
                                        required property var modelData
                                        required property int index
                                        implicitWidth: VLCStyle.dp(24, VLCStyle.scale)
                                        implicitHeight: VLCStyle.dp(24, VLCStyle.scale)
                                        padding: 0
                                        T.ToolTip.visible: hovered
                                        T.ToolTip.text: modelData.name
                                        background: Rectangle {
                                            radius: width / 2
                                            color: modelData.hex
                                            border.width: MainCtx.accentColorIndex === index ? 3 : 1
                                            border.color: MainCtx.accentColorIndex === index ? "#FFFFFF" : Qt.rgba(0, 0, 0, 0.25)
                                        }
                                        onClicked: MainCtx.accentColorIndex = index
                                    }
                                }
                            }
                        }

                        SettingRow {
                            title: qsTr("Player Controls Layout & Customization")
                            subtitle: qsTr("Rearrange buttons or manage Profiles via Drag & Drop")
                            Widgets.ButtonExt {
                                text: qsTr("Customize Player...")
                                onClicked: { root.close(); Redesign.openCustomizePlayer() }
                            }
                        }

                        SettingRow {
                            title: qsTr("Shortcut OSD Feedback")
                            subtitle: qsTr("Show pressed shortcut hints in top-right corner during playback")
                            Widgets.SwitchExt { checked: Redesign.shortcutOsdEnabled; onToggled: Redesign.shortcutOsdEnabled = checked }
                        }

                        SettingRow {
                            title: qsTr("Show Track Metadata in Player")
                            subtitle: qsTr("Display title and artist/album beneath artwork in Audio Player")
                            Widgets.SwitchExt { checked: Redesign.showMetadataInPlayer; onToggled: Redesign.showMetadataInPlayer = checked }
                        }

                        Widgets.ButtonExt {
                            text: (root.showAdvancedInterface ? "\u25BC " : "\u25B6 ") + qsTr("Advanced Options")
                            onClicked: root.showAdvancedInterface = !root.showAdvancedInterface
                        }

                        ColumnLayout {
                            visible: root.showAdvancedInterface
                            Layout.fillWidth: true
                            spacing: VLCStyle.dp(8, VLCStyle.scale)

                            SettingRow {
                                title: qsTr("Pin Bottom Control Bar")
                                subtitle: qsTr("Keep player controls docked cleanly below the video surface")
                                Widgets.SwitchExt { checked: MainCtx.pinVideoControls; onToggled: MainCtx.pinVideoControls = checked }
                            }

                            SettingRow {
                                title: qsTr("Show Fullscreen Button in Top Window Bar")
                                subtitle: qsTr("Render an extra fullscreen shortcut between Maximize and Close")
                                Widgets.SwitchExt {
                                    checked: { void(root.rev); return Boolean(Redesign.getUiSetting("showTopFullscreen", true)) }
                                    onToggled: { Redesign.setUiSetting("showTopFullscreen", checked); root.rev += 1 }
                                }
                            }

                            ConfigSwitchRow {
                                title: qsTr("System Window Titlebar (Disable Custom Header)")
                                subtitle: qsTr("Use native OS borders instead of VLC's sleek Client Side Decorations")
                                configKey: "qt-titlebar"
                                fallback: false
                            }
                        }
                    }

                    // 1: HOTKEYS
                    ColumnLayout {
                        spacing: VLCStyle.dp(10, VLCStyle.scale)

                        SettingRow {
                            title: qsTr("Keyboard Shortcuts & Global Hotkeys")
                            subtitle: qsTr("Search, remap, or clear playback and window shortcuts")
                            T.Button {
                                padding: 0
                                leftPadding: VLCStyle.dp(14, VLCStyle.scale)
                                rightPadding: VLCStyle.dp(14, VLCStyle.scale)
                                implicitWidth: implicitContentWidth + leftPadding + rightPadding
                                implicitHeight: VLCStyle.dp(34, VLCStyle.scale)
                                background: Rectangle { radius: VLCStyle.button_radius; color: theme.accent }
                                contentItem: T.Label { text: qsTr("Open Keyboard Shortcuts..."); color: "#FFFFFF"; font.weight: Font.DemiBold; horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter }
                                onClicked: { root.close(); Redesign.openKeyboardShortcuts() }
                            }
                        }

                        SettingRow {
                            title: qsTr("Enable Global Application Hotkeys")
                            subtitle: qsTr("Respond to window-wide VLC shortcuts outside text inputs")
                            Widgets.SwitchExt { checked: MainCtx.useGlobalShortcuts; onToggled: MainCtx.useGlobalShortcuts = checked }
                        }
                    }

                    // 2: PLAYBACK
                    ColumnLayout {
                        spacing: VLCStyle.dp(10, VLCStyle.scale)

                        SettingRow {
                            title: qsTr("Subtitle Cue Timeline Markers on Seekbar")
                            subtitle: qsTr("Highlight spoken dialogue intervals on the progress bar")
                            infoTip: qsTr("Reads loaded SRT/VTT subtitles locally and draws subtle timeline ticks above the seekbar.")
                            Widgets.SwitchExt { checked: Redesign.subTimelineEnabled; onToggled: Redesign.subTimelineEnabled = checked }
                        }

                        SettingRow {
                            title: qsTr("Audio Waveform Seekbar")
                            subtitle: qsTr("Display interactive acoustic waveform bars instead of flat track bar for music")
                            Widgets.SwitchExt { checked: Redesign.waveformEnabled; onToggled: Redesign.waveformEnabled = checked }
                        }

                        ConfigComboRow {
                            title: qsTr("Continue Playback Prompt")
                            subtitle: qsTr("Control resume behavior when opening partially watched media")
                            configKey: "qt-continue"
                            choices: Redesign.getConfigChoices("qt-continue")
                            strFallback: "1"
                            isInt: true
                        }

                        ConfigSwitchRow {
                            title: qsTr("Pause on Last Frame of Video")
                            subtitle: qsTr("Hold final video frame instead of immediately returning to Library")
                            configKey: "play-and-pause"
                        }
                    }

                    // 3: VIDEO
                    ColumnLayout {
                        spacing: VLCStyle.dp(10, VLCStyle.scale)

                        ConfigComboRow {
                            title: qsTr("Video Output Module")
                            subtitle: qsTr("Backend renderer used for video compositing and GPU scaling")
                            infoTip: qsTr("Automatic uses Direct3D11 on Windows for best HDR and power efficiency.")
                            configKey: "vout"
                            choices: Redesign.getModuleChoices("vout display")
                        }

                        ConfigComboRow {
                            title: qsTr("Deinterlacing Mode")
                            configKey: "deinterlace"
                            isInt: true
                            choices: Redesign.getConfigChoices("deinterlace")
                            strFallback: "-1"
                        }

                        ConfigSwitchRow {
                            title: qsTr("Always on Top During Playback")
                            configKey: "video-on-top"
                        }

                        SettingRow {
                            title: qsTr("Video Snapshots Format")
                            subtitle: qsTr("Image format used when taking frames with Shift+S or Quick Preferences")
                            Widgets.ComboBoxExt {
                                model: ["png", "jpg", "tiff"]
                                currentIndex: Math.max(0, ["png", "jpg", "tiff"].indexOf(Redesign.getConfigString("snapshot-format", "png")))
                                onActivated: (idx) => Redesign.setConfigString("snapshot-format", ["png", "jpg", "tiff"][idx])
                            }
                        }
                    }

                    // 4: AUDIO
                    ColumnLayout {
                        spacing: VLCStyle.dp(10, VLCStyle.scale)

                        ConfigComboRow {
                            title: qsTr("Audio Output Module")
                            subtitle: qsTr("Audio driver backend (WASAPI, DirectSound, MMDevice)")
                            configKey: "aout"
                            choices: Redesign.getModuleChoices("audio output")
                        }

                        SettingRow {
                            title: qsTr("Test Audio Output")
                            subtitle: qsTr("Preview active equalizer & speaker output routing")
                            Widgets.ButtonExt {
                                text: qsTr("Open Audio Quick Prefs")
                                onClicked: { root.close(); MainCtx.quickPrefsTab = 2; MainCtx.quickPrefsVisible = true }
                            }
                        }

                        SettingRow {
                            title: qsTr("Enable Audio Equalizer")
                            Widgets.SwitchExt {
                                checked: { void(root.rev); return Redesign.isAudioFilterEnabled("equalizer") }
                                onToggled: { Redesign.setAudioFilterEnabled("equalizer", checked); root.rev += 1 }
                            }
                        }

                        SettingRow {
                            title: qsTr("Equalizer Preset")
                            Widgets.ComboBoxExt {
                                implicitWidth: VLCStyle.dp(200, VLCStyle.scale)
                                model: Redesign.eqPresets()
                                textRole: "name"
                                currentIndex: Redesign.currentEqPresetIndex()
                                onActivated: (idx) => { Redesign.applyEqPreset(idx); root.rev += 1 }
                            }
                        }

                        ConfigComboRow {
                            title: qsTr("ReplayGain Normalization Mode")
                            subtitle: qsTr("Balance loudness consistently across albums or tracks")
                            configKey: "audio-replay-gain-mode"
                            choices: Redesign.getConfigChoices("audio-replay-gain-mode")
                            strFallback: "none"
                        }
                    }

                    // 5: SUBTITLES & OSD
                    ColumnLayout {
                        spacing: VLCStyle.dp(10, VLCStyle.scale)

                        ConfigSwitchRow {
                            title: qsTr("On-Screen Display (OSD)")
                            subtitle: qsTr("Render clean overlay status text over video playback")
                            configKey: "osd"
                            fallback: true
                        }

                        SettingRow {
                            title: qsTr("Subtitle Auto-Detection Strictness")
                            subtitle: qsTr("Choose how loosely VLC matches .srt/.ass filenames in the same folder")
                            infoTip: qsTr("Replaces cryptic numbers (0-4) with clear matching rules for local subtitle auto-loading.")
                            Widgets.ComboBoxExt {
                                implicitWidth: VLCStyle.dp(230, VLCStyle.scale)
                                model: [
                                    qsTr("0 - Disabled (manual only)"),
                                    qsTr("1 - Exact video filename"),
                                    qsTr("2 - Video name contained in subtitle"),
                                    qsTr("3 - Matching movie title / words"),
                                    qsTr("4 - Any subtitle in folder")
                                ]
                                currentIndex: Math.max(0, Math.min(4, Redesign.getConfigInt("sub-autodetect-fuzzy", 3)))
                                onActivated: (idx) => Redesign.setConfigInt("sub-autodetect-fuzzy", idx)
                            }
                        }

                        SettingRow {
                            title: qsTr("Font Size (Relative vs Pixels)")
                            subtitle: qsTr("Relative scales automatically with window resolution")
                            RowLayout {
                                spacing: VLCStyle.dp(6, VLCStyle.scale)
                                Widgets.ButtonExt {
                                    text: qsTr("Default (16)")
                                    onClicked: { Redesign.setConfigInt("freetype-rel-fontsize", 16); Redesign.setConfigInt("freetype-fontsize", 0); root.rev += 1 }
                                }
                                Widgets.ButtonExt {
                                    text: qsTr("Larger (12)")
                                    onClicked: { Redesign.setConfigInt("freetype-rel-fontsize", 12); Redesign.setConfigInt("freetype-fontsize", 0); root.rev += 1 }
                                }
                            }
                        }

                        Widgets.ButtonExt {
                            text: (root.showAdvancedSubtitles ? "\u25BC " : "\u25B6 ") + qsTr("Advanced Options")
                            onClicked: root.showAdvancedSubtitles = !root.showAdvancedSubtitles
                        }

                        ColumnLayout {
                            visible: root.showAdvancedSubtitles
                            Layout.fillWidth: true
                            spacing: VLCStyle.dp(8, VLCStyle.scale)

                            ConfigComboRow {
                                title: qsTr("Subtitle Text Encoding")
                                configKey: "subsdec-encoding"
                                choices: Redesign.getConfigChoices("subsdec-encoding")
                            }

                            SettingRow {
                                title: qsTr("Batch Subtitle Pairing Manager")
                                subtitle: qsTr("Pair folders of videos or search OpenSubtitles interactively")
                                Widgets.ButtonExt {
                                    text: qsTr("Open Batch Subtitles...")
                                    onClicked: { root.close(); Redesign.openSubtitlesBatchDialog(1) }
                                }
                            }
                        }
                    }

                    // 6: MEDIA LIBRARY
                    ColumnLayout {
                        spacing: VLCStyle.dp(10, VLCStyle.scale)

                        SettingRow {
                            title: qsTr("Manage Monitored Folders")
                            subtitle: qsTr("Add folders to VLC's Media Library database")
                            Widgets.ButtonExt {
                                text: qsTr("Add Library Folder...")
                                onClicked: {
                                    const dir = Redesign.browseDirectory(qsTr("Add Media Folder"), "")
                                    if (dir !== "")
                                        Redesign.addMediaLibraryFolder(dir)
                                }
                            }
                        }

                        ConfigSwitchRow {
                            title: qsTr("Save Recently Played Media")
                            subtitle: qsTr("Keep history for Continue Watching & Listen Again shelves")
                            configKey: "save-recentplay"
                            fallback: true
                        }
                    }

                    // 7: STREAM / NETWORK
                    ColumnLayout {
                        spacing: VLCStyle.dp(10, VLCStyle.scale)

                        SettingRow {
                            title: qsTr("Network Caching Buffer")
                            subtitle: qsTr("Increase if remote streams stutter on slow networks (default 1000 ms)")
                            infoTip: qsTr("Controls how many milliseconds of audio/video frames VLC buffers ahead from HTTP/RTSP/HLS sources.")
                            RowLayout {
                                Controls.Slider {
                                    from: 100; to: 5000; stepSize: 100
                                    value: Redesign.getConfigInt("network-caching", 1000)
                                    onMoved: Redesign.setConfigInt("network-caching", Math.round(value))
                                }
                                T.Label {
                                    text: Redesign.getConfigInt("network-caching", 1000) + " ms"
                                    color: theme.fg.primary
                                }
                            }
                        }

                        SettingRow {
                            title: qsTr("Saved Network Stream Playlists")
                            Widgets.ButtonExt {
                                text: qsTr("+ Add Network Stream")
                                onClicked: { root.close(); Redesign.openNetworkStreamDialog() }
                            }
                        }
                    }

                    // 8: RECORDING & CAPTURES
                    ColumnLayout {
                        spacing: VLCStyle.dp(10, VLCStyle.scale)

                        SettingRow {
                            title: qsTr("Record Directory")
                            subtitle: Redesign.getConfigString("input-record-path", "") || qsTr("Default Videos folder")
                            Widgets.ButtonExt {
                                text: qsTr("Browse...")
                                onClicked: {
                                    const dir = Redesign.browseDirectory(qsTr("Select Record Folder"), "")
                                    if (dir !== "") { Redesign.setConfigString("input-record-path", dir); root.rev += 1 }
                                }
                            }
                        }

                        SettingRow {
                            title: qsTr("Snapshot Save Folder")
                            subtitle: Redesign.getConfigString("snapshot-path", "") || qsTr("Default Pictures folder")
                            Widgets.ButtonExt {
                                text: qsTr("Browse...")
                                onClicked: {
                                    const dir = Redesign.browseDirectory(qsTr("Select Snapshot Folder"), "")
                                    if (dir !== "") { Redesign.setConfigString("snapshot-path", dir); root.rev += 1 }
                                }
                            }
                        }
                    }

                    // 9: INPUT / CODECS
                    ColumnLayout {
                        spacing: VLCStyle.dp(10, VLCStyle.scale)

                        ConfigComboRow {
                            title: qsTr("Hardware-Accelerated Decoding")
                            subtitle: qsTr("Offload HEVC/AV1/H.264 video decoding to your GPU")
                            infoTip: qsTr("Leave Automatic or D3D11VA on Windows for lowest CPU usage and 4K/8K smoothness.")
                            configKey: "avcodec-hw"
                            choices: Redesign.getModuleChoices("hw decoder")
                        }

                        ConfigSwitchRow {
                            title: qsTr("Fast Seeking")
                            subtitle: qsTr("Jump immediately to nearest keyframe when scrubbing rapidly")
                            configKey: "input-fast-seek"
                        }

                        Widgets.ButtonExt {
                            text: (root.showAdvancedCodecs ? "\u25BC " : "\u25B6 ") + qsTr("Advanced Options")
                            onClicked: root.showAdvancedCodecs = !root.showAdvancedCodecs
                        }

                        ColumnLayout {
                            visible: root.showAdvancedCodecs
                            Layout.fillWidth: true
                            spacing: VLCStyle.dp(8, VLCStyle.scale)

                            SettingRow {
                                title: qsTr("FFmpeg Decoding Threads (0 = Auto)")
                                Widgets.SpinBoxExt {
                                    from: 0; to: 32
                                    value: Redesign.getConfigInt("avcodec-threads", 0)
                                    onValueModified: Redesign.setConfigInt("avcodec-threads", value)
                                }
                            }
                        }
                    }

                    // 10: PRIVACY
                    ColumnLayout {
                        spacing: VLCStyle.dp(10, VLCStyle.scale)

                        ConfigSwitchRow {
                            title: qsTr("Allow Metadata Network Access")
                            subtitle: qsTr("Fetch album art and media tags from online databases when playing unidentified files")
                            infoTip: qsTr("Disable this if you only want purely offline local playback without external requests.")
                            configKey: "metadata-network-access"
                            fallback: false
                        }

                        ConfigSwitchRow {
                            title: qsTr("Remember Recently Played Files")
                            configKey: "save-recentplay"
                            fallback: true
                        }
                    }

                    // 11: PLUGINS & EXTENSIONS
                    ColumnLayout {
                        spacing: VLCStyle.dp(10, VLCStyle.scale)

                        SettingRow {
                            title: qsTr("Installed Lua Extensions & Addons")
                            subtitle: qsTr("Manage active scripts and plugins in VLC's extension loader")
                            Widgets.ButtonExt {
                                text: qsTr("Open Plugins Manager...")
                                onClicked: { root.close(); Redesign.openVlcExtensionDialog() }
                            }
                        }

                        Repeater {
                            model: Redesign.extensionEntries()
                            SettingRow {
                                required property var modelData
                                title: modelData.name || qsTr("Extension")
                                subtitle: modelData.path || ""
                                T.Label { text: qsTr("Installed"); color: theme.accent; font.pixelSize: VLCStyle.fontSize_small }
                            }
                        }
                    }

                    // 12: DEVELOPER
                    ColumnLayout {
                        spacing: VLCStyle.dp(10, VLCStyle.scale)

                        SettingRow {
                            title: qsTr("Developer Mode")
                            subtitle: qsTr("Surface verbose diagnostics, Qt debugging, and direct classic config access")
                            Widgets.SwitchExt { checked: Redesign.developerMode; onToggled: Redesign.developerMode = checked }
                        }

                        SettingRow {
                            title: qsTr("Legacy All-Settings Inspector")
                            subtitle: qsTr("Open the traditional Qt tree-view Preferences window for specialized demuxer/muxer knobs")
                            Widgets.ButtonExt {
                                text: qsTr("Open Classic Preferences")
                                onClicked: { root.close(); Redesign.openClassicPreferences() }
                            }
                        }

                        SettingRow {
                            title: qsTr("Run First-Run Onboarding Walkthrough")
                            Widgets.ButtonExt {
                                text: qsTr("Show Onboarding")
                                onClicked: { root.close(); MainCtx.firstrunOpen = true }
                            }
                        }
                    }
                }
            }

            // Bottom Footer Buttons
            RowLayout {
                Layout.fillWidth: true
                spacing: VLCStyle.dp(10, VLCStyle.scale)

                Widgets.ButtonExt {
                    text: qsTr("Reset All Preferences")
                    onClicked: { Redesign.resetPreferences(); root.rev += 1 }
                }

                Item { Layout.fillWidth: true }

                T.Button {
                    padding: 0
                    leftPadding: VLCStyle.dp(18, VLCStyle.scale)
                    rightPadding: VLCStyle.dp(18, VLCStyle.scale)
                    implicitWidth: Math.max(VLCStyle.dp(110, VLCStyle.scale), implicitContentWidth + leftPadding + rightPadding)
                    implicitHeight: VLCStyle.dp(34, VLCStyle.scale)
                    background: Rectangle { radius: VLCStyle.button_radius; color: theme.accent }
                    contentItem: T.Label { text: qsTr("Save & Close"); color: "#FFFFFF"; font.weight: Font.DemiBold; horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter }
                    onClicked: { Redesign.saveConfig(); root.close() }
                }
            }
        }
    }
}
