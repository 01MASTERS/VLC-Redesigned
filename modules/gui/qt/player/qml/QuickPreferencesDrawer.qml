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
import VLC.Playlist
import VLC.Dialogs
import VLC.Util

T.Pane {
    id: root

    implicitWidth: VLCStyle.dp(344, VLCStyle.scale)
    implicitHeight: Math.max(implicitBackgroundHeight + topInset + bottomInset,
                             implicitContentHeight + topPadding + bottomPadding)
    padding: VLCStyle.dp(12, VLCStyle.scale)

    readonly property ColorContext colorContext: ColorContext {
        id: theme
        colorSet: ColorContext.Window
    }

    property int eqRev: 0
    property int filterRev: 0
    property int presetRev: 0
    property string newPresetName: ""
    property bool subRelativeSize: Redesign.getConfigInt("freetype-rel-fontsize", 16) > 0
                                   && Number(Redesign.getConfigInt("freetype-fontsize", 0)) === 0

    function bumpFilters() {
        filterRev += 1
        eqRev += 1
    }

    Connections {
        target: Redesign
        function onFilterStateChanged() { root.bumpFilters() }
        function onPresetsChanged() { root.presetRev += 1 }
    }

    component SectionHeader : T.Label {
        Layout.fillWidth: true
        Layout.topMargin: VLCStyle.dp(10, VLCStyle.scale)
        font.pixelSize: VLCStyle.fontSize_small
        font.weight: Font.DemiBold
        color: theme.fg.secondary
    }

    component FilterToggleRow : RowLayout {
        property string title: ""
        property string filterName: ""
        property bool isVideo: false
        property bool enabledState: {
            void(root.filterRev)
            return isVideo ? Redesign.isVideoFilterEnabled(filterName)
                           : Redesign.isAudioFilterEnabled(filterName)
        }

        Layout.fillWidth: true
        spacing: VLCStyle.dp(8, VLCStyle.scale)

        T.Label {
            Layout.fillWidth: true
            text: parent.title
            color: theme.fg.primary
            font.pixelSize: VLCStyle.fontSize_small
            elide: Text.ElideRight
        }

        Widgets.SwitchExt {
            checked: parent.enabledState
            onToggled: {
                if (parent.isVideo)
                    Redesign.setVideoFilterEnabled(parent.filterName, checked)
                else
                    Redesign.setAudioFilterEnabled(parent.filterName, checked)
                root.bumpFilters()
            }
        }
    }

    component CompactSliderRow : ColumnLayout {
        property string label: ""
        property real fromVal: 0
        property real toVal: 100
        property real currentVal: 0
        property real stepVal: 1
        property string suffix: ""
        signal valueEdited(real val)

        Layout.fillWidth: true
        spacing: VLCStyle.dp(2, VLCStyle.scale)

        RowLayout {
            Layout.fillWidth: true
            T.Label {
                Layout.fillWidth: true
                text: parent.parent.label
                color: theme.fg.primary
                font.pixelSize: VLCStyle.fontSize_small
            }
            T.Label {
                text: Number(slider.value).toFixed(parent.parent.stepVal < 1 ? 2 : 0) + parent.parent.suffix
                color: theme.fg.secondary
                font.pixelSize: VLCStyle.fontSize_small
            }
        }

        Controls.Slider {
            id: slider
            Layout.fillWidth: true
            from: parent.fromVal
            to: parent.toVal
            stepSize: parent.stepVal
            value: parent.currentVal
            onMoved: parent.valueEdited(value)
        }
    }

    background: Rectangle {
        color: theme.palette.isDark ? Qt.rgba(0.08, 0.08, 0.09, 0.94) : Qt.rgba(0.96, 0.96, 0.97, 0.96)
        border.width: 1
        border.color: theme.palette.isDark ? Qt.rgba(1, 1, 1, 0.1) : Qt.rgba(0, 0, 0, 0.1)
    }

    contentItem: ColumnLayout {
        spacing: VLCStyle.dp(10, VLCStyle.scale)

        // Header Row: Title + Close
        RowLayout {
            Layout.fillWidth: true
            spacing: VLCStyle.dp(8, VLCStyle.scale)

            Image {
                Layout.preferredWidth: VLCStyle.dp(18, VLCStyle.scale)
                Layout.preferredHeight: VLCStyle.dp(18, VLCStyle.scale)
                sourceSize: Qt.size(width * 2, height * 2)
                source: SVGColorImage.colorize("qrc:///twotone/quick_prefs.svg")
                            .color1(theme.fg.primary)
                            .accent(theme.accent)
                            .uri()
            }

                T.Label {
                    Layout.fillWidth: true
                    text: qsTr("Quick Preferences")
                    color: theme.fg.primary
                    font.pixelSize: VLCStyle.fontSize_normal
                    font.weight: Font.DemiBold
                }

                T.Button {
                    implicitWidth: VLCStyle.dp(26, VLCStyle.scale)
                    implicitHeight: VLCStyle.dp(26, VLCStyle.scale)
                    padding: 0
                    hoverEnabled: true
                    background: Rectangle {
                        radius: VLCStyle.button_radius
                        color: parent.hovered ? (theme.palette.isDark ? Qt.rgba(1, 1, 1, 0.1) : Qt.rgba(0, 0, 0, 0.08)) : "transparent"
                    }
                    contentItem: Widgets.IconLabel {
                        text: VLCIcons.close
                        color: theme.fg.secondary
                        font.pixelSize: VLCStyle.dp(12, VLCStyle.scale)
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                    }
                    onClicked: MainCtx.quickPrefsVisible = false
                }
            }

            // 4-Tab Bar (Playback | Video | Audio | Subtitles)
            Rectangle {
                Layout.fillWidth: true
                implicitHeight: VLCStyle.dp(34, VLCStyle.scale)
                radius: VLCStyle.button_radius
                color: theme.palette.isDark ? Qt.rgba(1, 1, 1, 0.06) : Qt.rgba(0, 0, 0, 0.05)

                RowLayout {
                    anchors.fill: parent
                    anchors.margins: VLCStyle.dp(3, VLCStyle.scale)
                    spacing: VLCStyle.dp(3, VLCStyle.scale)

                    Repeater {
                        model: [
                            { label: qsTr("Playback"), idx: 0 },
                            { label: qsTr("Video"), idx: 1 },
                            { label: qsTr("Audio"), idx: 2 },
                            { label: qsTr("Subtitles"), idx: 3 }
                        ]

                        T.Button {
                            required property var modelData
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            padding: 0
                            hoverEnabled: true
                            readonly property bool activeTab: MainCtx.quickPrefsTab === modelData.idx

                            background: Rectangle {
                                radius: VLCStyle.dp(4, VLCStyle.scale)
                                color: parent.activeTab
                                       ? theme.accent
                                       : (parent.hovered ? (theme.palette.isDark ? Qt.rgba(1, 1, 1, 0.08) : Qt.rgba(0, 0, 0, 0.06)) : "transparent")
                            }

                            contentItem: T.Label {
                                text: parent.modelData.label
                                color: parent.activeTab ? "#FFFFFF" : theme.fg.primary
                                font.pixelSize: VLCStyle.fontSize_small
                                font.weight: parent.activeTab ? Font.DemiBold : Font.Medium
                                horizontalAlignment: Text.AlignHCenter
                                verticalAlignment: Text.AlignVCenter
                                elide: Text.ElideRight
                            }

                            onClicked: MainCtx.quickPrefsTab = modelData.idx
                        }
                    }
                }
            }

            // Tab Content Body
            Controls.ScrollView {
                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true

                contentWidth: availableWidth

                StackLayout {
                    width: parent.width
                    currentIndex: MainCtx.quickPrefsTab

                    // TAB 0: PLAYBACK
                    ColumnLayout {
                        spacing: VLCStyle.dp(8, VLCStyle.scale)

                        SectionHeader { text: qsTr("Playback Speed") }

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: VLCStyle.dp(4, VLCStyle.scale)
                            Repeater {
                                model: [0.5, 0.75, 1.0, 1.25, 1.5, 2.0]
                                T.Button {
                                    required property real modelData
                                    Layout.fillWidth: true
                                    implicitHeight: VLCStyle.dp(28, VLCStyle.scale)
                                    padding: 0
                                    hoverEnabled: true
                                    readonly property bool sel: Math.abs(Player.rate - modelData) < 0.03
                                    background: Rectangle {
                                        radius: VLCStyle.button_radius
                                        color: parent.sel ? theme.accent : (theme.palette.isDark ? Qt.rgba(1, 1, 1, 0.07) : Qt.rgba(0, 0, 0, 0.06))
                                    }
                                    contentItem: T.Label {
                                        text: modelData + "x"
                                        color: parent.sel ? "#FFFFFF" : theme.fg.primary
                                        font.pixelSize: VLCStyle.fontSize_small
                                        horizontalAlignment: Text.AlignHCenter
                                        verticalAlignment: Text.AlignVCenter
                                    }
                                    onClicked: Player.rate = modelData
                                }
                            }
                        }

                        CompactSliderRow {
                            label: qsTr("Custom Speed")
                            fromVal: 0.25
                            toVal: 4.0
                            stepVal: 0.05
                            currentVal: Player.rate
                            suffix: "x"
                            onValueEdited: (v) => Player.rate = v
                        }

                        SectionHeader { text: qsTr("A-B Loop") }

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: VLCStyle.dp(6, VLCStyle.scale)
                            Widgets.ButtonExt {
                                Layout.fillWidth: true
                                implicitHeight: VLCStyle.dp(28, VLCStyle.scale)
                                text: Player.ABloopState !== Player.ABLOOP_STATE_NONE
                                      ? qsTr("A: %1").arg(Player.ABLoopA.formatHMS()) : qsTr("Set A")
                                onClicked: Player.setABLoopState(Player.ABLOOP_STATE_A)
                            }
                            Widgets.ButtonExt {
                                Layout.fillWidth: true
                                implicitHeight: VLCStyle.dp(28, VLCStyle.scale)
                                text: Player.ABloopState === Player.ABLOOP_STATE_B
                                      ? qsTr("B: %1").arg(Player.ABLoopB.formatHMS()) : qsTr("Set B")
                                onClicked: Player.setABLoopState(Player.ABLOOP_STATE_B)
                            }
                            Widgets.ButtonExt {
                                implicitHeight: VLCStyle.dp(28, VLCStyle.scale)
                                text: qsTr("Clear")
                                enabled: Player.ABloopState !== Player.ABLOOP_STATE_NONE
                                onClicked: Player.setABLoopState(Player.ABLOOP_STATE_NONE)
                            }
                        }

                        SectionHeader { text: qsTr("Sleep Timer") }

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: VLCStyle.dp(4, VLCStyle.scale)
                            Repeater {
                                model: [
                                    { label: qsTr("Off"), mins: 0 },
                                    { label: "15m", mins: 15 },
                                    { label: "30m", mins: 30 },
                                    { label: "45m", mins: 45 },
                                    { label: "60m", mins: 60 }
                                ]
                                T.Button {
                                    required property var modelData
                                    Layout.fillWidth: true
                                    implicitHeight: VLCStyle.dp(28, VLCStyle.scale)
                                    padding: 0
                                    readonly property bool active: Redesign.sleepMinutesRemaining === modelData.mins && (modelData.mins > 0 || Redesign.sleepMinutesRemaining === 0)
                                    background: Rectangle {
                                        radius: VLCStyle.button_radius
                                        color: (Redesign.sleepMinutesRemaining > 0 && modelData.mins === Redesign.sleepMinutesRemaining)
                                               ? theme.accent
                                               : (theme.palette.isDark ? Qt.rgba(1, 1, 1, 0.07) : Qt.rgba(0, 0, 0, 0.06))
                                    }
                                    contentItem: T.Label {
                                        text: modelData.label
                                        color: (Redesign.sleepMinutesRemaining > 0 && modelData.mins === Redesign.sleepMinutesRemaining) ? "#FFFFFF" : theme.fg.primary
                                        font.pixelSize: VLCStyle.fontSize_small
                                        horizontalAlignment: Text.AlignHCenter
                                        verticalAlignment: Text.AlignVCenter
                                    }
                                    onClicked: Redesign.setSleepTimerMinutes(modelData.mins)
                                }
                            }
                        }

                        T.Label {
                            visible: Redesign.sleepMinutesRemaining > 0
                            text: qsTr("Playback stops in %1 min").arg(Redesign.sleepMinutesRemaining)
                            color: theme.accent
                            font.pixelSize: VLCStyle.fontSize_small
                        }

                        SectionHeader { text: qsTr("Tools & Decoding") }

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: VLCStyle.dp(6, VLCStyle.scale)
                            Widgets.ButtonExt {
                                Layout.fillWidth: true
                                implicitHeight: VLCStyle.dp(30, VLCStyle.scale)
                                text: qsTr("Next Frame")
                                onClicked: Player.nextFrame()
                            }
                            Widgets.ButtonExt {
                                Layout.fillWidth: true
                                implicitHeight: VLCStyle.dp(30, VLCStyle.scale)
                                text: qsTr("Snapshot")
                                onClicked: Player.snapshot()
                            }
                            Widgets.ButtonExt {
                                Layout.fillWidth: true
                                implicitHeight: VLCStyle.dp(30, VLCStyle.scale)
                                text: Player.recording ? qsTr("Stop Rec") : qsTr("Record")
                                onClicked: Player.recording = !Player.recording
                            }
                        }

                        CompactSliderRow {
                            label: qsTr("Jump Step Size")
                            fromVal: 3
                            toVal: 60
                            stepVal: 1
                            currentVal: Redesign.getConfigInt("short-jump-size", 10)
                            suffix: "s"
                            onValueEdited: (v) => Redesign.setConfigInt("short-jump-size", Math.round(v))
                        }

                        Item { Layout.fillHeight: true }
                    }

                    // TAB 1: VIDEO
                    ColumnLayout {
                        spacing: VLCStyle.dp(8, VLCStyle.scale)

                        SectionHeader { text: qsTr("Picture Geometry") }

                        RowLayout {
                            Layout.fillWidth: true
                            T.Label { Layout.fillWidth: true; text: qsTr("Aspect Ratio"); color: theme.fg.primary; font.pixelSize: VLCStyle.fontSize_small }
                            Widgets.ComboBoxExt {
                                implicitWidth: VLCStyle.dp(135, VLCStyle.scale)
                                model: Player.aspectRatio
                                textRole: "display"
                                onActivated: (idx) => Player.aspectRatio.toggleIndex(idx)
                            }
                        }

                        RowLayout {
                            Layout.fillWidth: true
                            T.Label { Layout.fillWidth: true; text: qsTr("Crop"); color: theme.fg.primary; font.pixelSize: VLCStyle.fontSize_small }
                            Widgets.ComboBoxExt {
                                implicitWidth: VLCStyle.dp(135, VLCStyle.scale)
                                model: Player.crop
                                textRole: "display"
                                onActivated: (idx) => Player.crop.toggleIndex(idx)
                            }
                        }

                        SectionHeader { text: qsTr("Rotate & Flip") }

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: VLCStyle.dp(4, VLCStyle.scale)
                            Repeater {
                                model: [0, 90, 180, 270]
                                T.Button {
                                    required property int modelData
                                    Layout.fillWidth: true
                                    implicitHeight: VLCStyle.dp(28, VLCStyle.scale)
                                    padding: 0
                                    readonly property bool sel: { void(root.filterRev); return Redesign.videoRotateDegrees() === modelData }
                                    background: Rectangle {
                                        radius: VLCStyle.button_radius
                                        color: parent.sel ? theme.accent : (theme.palette.isDark ? Qt.rgba(1, 1, 1, 0.07) : Qt.rgba(0, 0, 0, 0.06))
                                    }
                                    contentItem: T.Label {
                                        text: modelData + "\u00B0"
                                        color: parent.sel ? "#FFFFFF" : theme.fg.primary
                                        font.pixelSize: VLCStyle.fontSize_small
                                        horizontalAlignment: Text.AlignHCenter
                                        verticalAlignment: Text.AlignVCenter
                                    }
                                    onClicked: { Redesign.setVideoRotateDegrees(modelData); root.bumpFilters() }
                                }
                            }
                        }

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: VLCStyle.dp(4, VLCStyle.scale)
                            Repeater {
                                model: [
                                    { label: qsTr("No Flip"), mode: "none" },
                                    { label: qsTr("Flip H"), mode: "horizontal" },
                                    { label: qsTr("Flip V"), mode: "vertical" }
                                ]
                                T.Button {
                                    required property var modelData
                                    Layout.fillWidth: true
                                    implicitHeight: VLCStyle.dp(28, VLCStyle.scale)
                                    padding: 0
                                    readonly property bool sel: { void(root.filterRev); return Redesign.videoFlipMode() === modelData.mode }
                                    background: Rectangle {
                                        radius: VLCStyle.button_radius
                                        color: parent.sel ? theme.accent : (theme.palette.isDark ? Qt.rgba(1, 1, 1, 0.07) : Qt.rgba(0, 0, 0, 0.06))
                                    }
                                    contentItem: T.Label {
                                        text: modelData.label
                                        color: parent.sel ? "#FFFFFF" : theme.fg.primary
                                        font.pixelSize: VLCStyle.fontSize_small
                                        horizontalAlignment: Text.AlignHCenter
                                        verticalAlignment: Text.AlignVCenter
                                    }
                                    onClicked: { Redesign.setVideoFlipMode(modelData.mode); root.bumpFilters() }
                                }
                            }
                        }

                        SectionHeader { text: qsTr("Image Adjustments") }

                        FilterToggleRow {
                            id: adjustToggleRow
                            title: qsTr("Enable Color Adjustments")
                            filterName: "adjust"
                            isVideo: true
                        }

                        CompactSliderRow {
                            enabled: adjustToggleRow.enabledState
                            label: qsTr("Brightness")
                            fromVal: 0; toVal: 2.0; stepVal: 0.05
                            currentVal: Redesign.getConfigFloat("brightness", 1.0)
                            onValueEdited: (v) => Redesign.setConfigFloat("brightness", v, "brightness")
                        }
                        CompactSliderRow {
                            enabled: adjustToggleRow.enabledState
                            label: qsTr("Contrast")
                            fromVal: 0; toVal: 2.0; stepVal: 0.05
                            currentVal: Redesign.getConfigFloat("contrast", 1.0)
                            onValueEdited: (v) => Redesign.setConfigFloat("contrast", v, "contrast")
                        }
                        CompactSliderRow {
                            enabled: adjustToggleRow.enabledState
                            label: qsTr("Saturation")
                            fromVal: 0; toVal: 3.0; stepVal: 0.05
                            currentVal: Redesign.getConfigFloat("saturation", 1.0)
                            onValueEdited: (v) => Redesign.setConfigFloat("saturation", v, "saturation")
                        }
                        CompactSliderRow {
                            enabled: adjustToggleRow.enabledState
                            label: qsTr("Hue")
                            fromVal: -180; toVal: 180; stepVal: 1
                            currentVal: Redesign.getConfigFloat("hue", 0.0)
                            suffix: "\u00B0"
                            onValueEdited: (v) => Redesign.setConfigFloat("hue", v, "hue")
                        }
                        CompactSliderRow {
                            enabled: adjustToggleRow.enabledState
                            label: qsTr("Gamma")
                            fromVal: 0.1; toVal: 4.0; stepVal: 0.05
                            currentVal: Redesign.getConfigFloat("gamma", 1.0)
                            onValueEdited: (v) => Redesign.setConfigFloat("gamma", v, "gamma")
                        }

                        SectionHeader { text: qsTr("Effects") }

                        FilterToggleRow { title: qsTr("Sharpen"); filterName: "sharpen"; isVideo: true }
                        FilterToggleRow { title: qsTr("Sepia Tone"); filterName: "sepia"; isVideo: true }
                        FilterToggleRow { title: qsTr("Film Grain"); filterName: "grain"; isVideo: true }
                        FilterToggleRow { title: qsTr("Motion Blur"); filterName: "motionblur"; isVideo: true }
                        FilterToggleRow { title: qsTr("Anaglyph 3D"); filterName: "anaglyph"; isVideo: true }

                        Item { Layout.fillHeight: true }
                    }

                    // TAB 2: AUDIO
                    ColumnLayout {
                        spacing: VLCStyle.dp(8, VLCStyle.scale)

                        SectionHeader { text: qsTr("Equalizer & Curve") }

                        FilterToggleRow {
                            id: eqToggleRow
                            title: qsTr("Enable Equalizer")
                            filterName: "equalizer"
                            isVideo: false
                        }

                        RowLayout {
                            Layout.fillWidth: true
                            Widgets.ComboBoxExt {
                                Layout.fillWidth: true
                                model: Redesign.eqPresets()
                                textRole: "name"
                                currentIndex: { void(root.eqRev); return Redesign.currentEqPresetIndex() }
                                onActivated: (idx) => {
                                    Redesign.applyEqPreset(idx)
                                    root.bumpFilters()
                                }
                            }
                            Widgets.CheckBoxExt {
                                text: qsTr("2-Pass")
                                checked: { void(root.eqRev); return Redesign.eqTwoPass() }
                                onToggled: { Redesign.setEqTwoPass(checked); root.bumpFilters() }
                            }
                        }

                        // Live Equalizer Curve Canvas + Vertical Sliders
                        Rectangle {
                            Layout.fillWidth: true
                            implicitHeight: VLCStyle.dp(156, VLCStyle.scale)
                            radius: VLCStyle.button_radius
                            color: theme.palette.isDark ? Qt.rgba(1, 1, 1, 0.04) : Qt.rgba(0, 0, 0, 0.03)
                            border.width: 1
                            border.color: theme.palette.isDark ? Qt.rgba(1, 1, 1, 0.08) : Qt.rgba(0, 0, 0, 0.08)

                            property var bands: { void(root.eqRev); return Redesign.eqBands() }

                            Item {
                                anchors.fill: parent
                                anchors.margins: VLCStyle.dp(10, VLCStyle.scale)

                                Rectangle {
                                    anchors.left: parent.left
                                    anchors.right: parent.right
                                    y: parent.height / 2
                                    height: 1
                                    color: Qt.rgba(1, 1, 1, 0.14)
                                }

                                RowLayout {
                                    anchors.fill: parent
                                    spacing: 2

                                    Repeater {
                                        model: parent.parent.parent.bands
                                        Item {
                                            required property real modelData
                                            Layout.fillWidth: true
                                            Layout.fillHeight: true

                                            readonly property real normY: Math.max(0.05, Math.min(0.95, (20.0 - Number(modelData)) / 40.0))

                                            Rectangle {
                                                anchors.horizontalCenter: parent.horizontalCenter
                                                y: Math.min(parent.height * 0.5, parent.height * parent.normY)
                                                width: VLCStyle.dp(6, VLCStyle.scale)
                                                height: Math.max(2, Math.abs(parent.height * parent.normY - parent.height * 0.5))
                                                radius: 3
                                                color: Qt.rgba(theme.accent.r, theme.accent.g, theme.accent.b, 0.28)
                                            }

                                            Rectangle {
                                                anchors.horizontalCenter: parent.horizontalCenter
                                                y: parent.height * parent.normY - height / 2
                                                width: VLCStyle.dp(7, VLCStyle.scale)
                                                height: VLCStyle.dp(7, VLCStyle.scale)
                                                radius: width / 2
                                                color: theme.accent
                                            }
                                        }
                                    }
                                }
                            }

                            RowLayout {
                                anchors.fill: parent
                                anchors.margins: VLCStyle.dp(6, VLCStyle.scale)
                                spacing: 2

                                Repeater {
                                    model: parent.parent.bands
                                    ColumnLayout {
                                        required property real modelData
                                        required property int index
                                        Layout.fillWidth: true
                                        Layout.fillHeight: true
                                        spacing: 2

                                        Controls.Slider {
                                            Layout.fillHeight: true
                                            Layout.alignment: Qt.AlignHCenter
                                            orientation: Qt.Vertical
                                            from: -20
                                            to: 20
                                            stepSize: 0.5
                                            value: Number(modelData)
                                            enabled: eqToggleRow.enabledState
                                            onMoved: {
                                                Redesign.setEqBand(index, value)
                                                root.eqRev += 1
                                            }
                                        }

                                        T.Label {
                                            Layout.alignment: Qt.AlignHCenter
                                            text: ["60", "170", "310", "600", "1K", "3K", "6K", "12K", "14K", "16K"][index] || ""
                                            color: theme.fg.secondary
                                            font.pixelSize: VLCStyle.dp(9, VLCStyle.scale)
                                        }
                                    }
                                }
                            }
                        }

                        CompactSliderRow {
                            enabled: eqToggleRow.enabledState
                            label: qsTr("Preamp")
                            fromVal: -20; toVal: 20; stepVal: 0.5
                            currentVal: { void(root.eqRev); return Redesign.eqPreamp() }
                            suffix: " dB"
                            onValueEdited: (v) => { Redesign.setEqPreamp(v); root.eqRev += 1 }
                        }

                        SectionHeader { text: qsTr("Output & Spatial Effects") }

                        FilterToggleRow { title: qsTr("Compressor"); filterName: "compressor"; isVideo: false }
                        FilterToggleRow { title: qsTr("Spatializer"); filterName: "spatializer"; isVideo: false }
                        FilterToggleRow { title: qsTr("Stereo Widener"); filterName: "stereo_widen"; isVideo: false }
                        FilterToggleRow { title: qsTr("Headphone Virtualizer"); filterName: "headphone"; isVideo: false }
                        FilterToggleRow { title: qsTr("Vocal / Karaoke"); filterName: "karaoke"; isVideo: false }
                        FilterToggleRow { title: qsTr("Pitch Shifter"); filterName: "scaletempo_pitch"; isVideo: false }

                        SectionHeader { text: qsTr("Audio Sync Delay") }

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: VLCStyle.dp(6, VLCStyle.scale)
                            Widgets.ButtonExt { text: "-50 ms"; onClicked: Player.audioDelayMS -= 50 }
                            T.Label {
                                Layout.fillWidth: true
                                horizontalAlignment: Text.AlignHCenter
                                text: Player.audioDelayMS + " ms"
                                color: theme.fg.primary
                                font.pixelSize: VLCStyle.fontSize_small
                            }
                            Widgets.ButtonExt { text: "+50 ms"; onClicked: Player.audioDelayMS += 50 }
                            Widgets.ButtonExt { text: qsTr("Reset"); onClicked: Player.audioDelayMS = 0 }
                        }

                        Item { Layout.fillHeight: true }
                    }

                    // TAB 3: SUBTITLES
                    ColumnLayout {
                        spacing: VLCStyle.dp(8, VLCStyle.scale)

                        SectionHeader { text: qsTr("Sync & Timeline") }

                        RowLayout {
                            Layout.fillWidth: true
                            T.Label {
                                Layout.fillWidth: true
                                text: qsTr("Subtitle Cue Timeline on Seekbar")
                                color: theme.fg.primary
                                font.pixelSize: VLCStyle.fontSize_small
                            }
                            Widgets.SwitchExt {
                                checked: Redesign.subTimelineEnabled
                                onToggled: Redesign.subTimelineEnabled = checked
                            }
                        }

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: VLCStyle.dp(6, VLCStyle.scale)
                            Widgets.ButtonExt {
                                text: "-50 ms"
                                onClicked: {
                                    Player.subtitleDelayMS -= 50
                                    Redesign.markSubtitleTimingModified(Player.subtitleDelayMS !== 0)
                                }
                            }
                            T.Label {
                                Layout.fillWidth: true
                                horizontalAlignment: Text.AlignHCenter
                                text: Player.subtitleDelayMS + " ms"
                                color: theme.fg.primary
                                font.pixelSize: VLCStyle.fontSize_small
                            }
                            Widgets.ButtonExt {
                                text: "+50 ms"
                                onClicked: {
                                    Player.subtitleDelayMS += 50
                                    Redesign.markSubtitleTimingModified(Player.subtitleDelayMS !== 0)
                                }
                            }
                            Widgets.ButtonExt {
                                text: qsTr("Reset")
                                onClicked: {
                                    Player.subtitleDelayMS = 0
                                    Redesign.markSubtitleTimingModified(false)
                                }
                            }
                        }

                        Widgets.ButtonExt {
                            Layout.fillWidth: true
                            implicitHeight: VLCStyle.dp(32, VLCStyle.scale)
                            text: qsTr("+ Add / Pair Batch Subtitles...")
                            onClicked: Redesign.openSubtitlesBatchDialog(0)
                        }

                        SectionHeader { text: qsTr("Subtitle Style Presets") }

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: VLCStyle.dp(6, VLCStyle.scale)
                            Widgets.ComboBoxExt {
                                id: subPresetBox
                                Layout.fillWidth: true
                                model: { void(root.presetRev); return Redesign.subtitlePresets() }
                                textRole: "name"
                                onActivated: (idx) => {
                                    const list = Redesign.subtitlePresets()
                                    if (idx >= 0 && idx < list.length)
                                        Redesign.applySubtitlePreset(list[idx].name)
                                }
                            }
                            Widgets.ButtonExt {
                                text: qsTr("Save Preset")
                                onClicked: {
                                    const name = qsTr("Custom %1").arg(Redesign.subtitlePresets().length + 1)
                                    Redesign.saveSubtitlePreset(name)
                                }
                            }
                        }

                        SectionHeader { text: qsTr("Typography & Appearance") }

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: VLCStyle.dp(6, VLCStyle.scale)
                            T.Label {
                                Layout.fillWidth: true
                                text: qsTr("Size Mode")
                                color: theme.fg.primary
                                font.pixelSize: VLCStyle.fontSize_small
                            }
                            Widgets.ButtonExt {
                                text: qsTr("Relative")
                                checkable: true
                                checked: root.subRelativeSize
                                onClicked: {
                                    root.subRelativeSize = true
                                    Redesign.setConfigInt("freetype-fontsize", 0)
                                    Redesign.setConfigInt("freetype-rel-fontsize", 16)
                                }
                            }
                            Widgets.ButtonExt {
                                text: qsTr("Pixels")
                                checkable: true
                                checked: !root.subRelativeSize
                                onClicked: {
                                    root.subRelativeSize = false
                                    Redesign.setConfigInt("freetype-fontsize", 36)
                                }
                            }
                        }

                        CompactSliderRow {
                            label: root.subRelativeSize ? qsTr("Relative Size") : qsTr("Pixel Size")
                            fromVal: root.subRelativeSize ? 8 : 14
                            toVal: root.subRelativeSize ? 28 : 96
                            stepVal: 1
                            currentVal: root.subRelativeSize
                                        ? Redesign.getConfigInt("freetype-rel-fontsize", 16)
                                        : Redesign.getConfigInt("freetype-fontsize", 36)
                            suffix: root.subRelativeSize ? "" : " px"
                            onValueEdited: (v) => {
                                if (root.subRelativeSize)
                                    Redesign.setConfigInt("freetype-rel-fontsize", Math.round(v))
                                else
                                    Redesign.setConfigInt("freetype-fontsize", Math.round(v))
                            }
                        }

                        CompactSliderRow {
                            label: qsTr("Text Opacity")
                            fromVal: 0; toVal: 255; stepVal: 5
                            currentVal: Redesign.getConfigInt("freetype-opacity", 255)
                            onValueEdited: (v) => Redesign.setConfigInt("freetype-opacity", Math.round(v))
                        }

                        CompactSliderRow {
                            label: qsTr("Background Box Opacity")
                            fromVal: 0; toVal: 255; stepVal: 5
                            currentVal: Redesign.getConfigInt("freetype-background-opacity", 0)
                            onValueEdited: (v) => Redesign.setConfigInt("freetype-background-opacity", Math.round(v))
                        }

                        CompactSliderRow {
                            label: qsTr("Outline Thickness")
                            fromVal: 0; toVal: 6; stepVal: 1
                            currentVal: Redesign.getConfigInt("freetype-outline-thickness", 4)
                            onValueEdited: (v) => Redesign.setConfigInt("freetype-outline-thickness", Math.round(v))
                        }

                        CompactSliderRow {
                            label: qsTr("Bottom Margin")
                            fromVal: 0; toVal: 200; stepVal: 5
                            currentVal: Redesign.getConfigInt("sub-margin", 30)
                            suffix: " px"
                            onValueEdited: (v) => Redesign.setConfigInt("sub-margin", Math.round(v))
                        }

                        Item { Layout.fillHeight: true }
                    }
                }
            }

            // Bottom Action CTA
            T.Button {
                Layout.fillWidth: true
                implicitHeight: VLCStyle.dp(34, VLCStyle.scale)
                hoverEnabled: true

                background: Rectangle {
                    radius: VLCStyle.button_radius
                    color: parent.hovered
                           ? (theme.palette.isDark ? Qt.rgba(1, 1, 1, 0.12) : Qt.rgba(0, 0, 0, 0.09))
                           : (theme.palette.isDark ? Qt.rgba(1, 1, 1, 0.07) : Qt.rgba(0, 0, 0, 0.05))
                }

                contentItem: T.Label {
                    text: qsTr("Open All Settings")
                    color: theme.fg.primary
                    font.pixelSize: VLCStyle.fontSize_small
                    font.weight: Font.DemiBold
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                }

                onClicked: {
                    const cat = (MainCtx.quickPrefsTab === 1) ? 3
                              : (MainCtx.quickPrefsTab === 2) ? 4
                              : (MainCtx.quickPrefsTab === 3) ? 5 : 2
                    MainCtx.quickPrefsVisible = false
                    Redesign.openSettings(cat)
                }
            }
    }
}
