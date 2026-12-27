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

import VLC.MainInterface
import VLC.Style
import VLC.Widgets as Widgets
import VLC.Player
import VLC.Util

T.Pane {
    id: root

    implicitWidth: VLCStyle.dp(344, VLCStyle.scale)
    padding: VLCStyle.dp(12, VLCStyle.scale)

    readonly property ColorContext colorContext: ColorContext {
        id: theme
        colorSet: ColorContext.Window
    }

    // bumped to re-read values which have no change notification
    property int revision: 0

    Connections {
        target: Redesign
        function onFilterStateChanged() { root.revision++ }
        function onPresetsChanged() { root.revision++ }
    }

    background: Rectangle { color: theme.bg.primary }

    component Heading : T.Label {
        Layout.fillWidth: true
        Layout.topMargin: VLCStyle.dp(8, VLCStyle.scale)
        color: theme.fg.primary
        font.pixelSize: VLCStyle.fontSize_normal
        font.weight: Font.DemiBold
    }

    component Separator : Rectangle {
        Layout.fillWidth: true
        Layout.topMargin: VLCStyle.dp(6, VLCStyle.scale)
        implicitHeight: 1
        color: theme.border
    }

    component OptionRow : RowLayout {
        id: row
        property string label
        Layout.fillWidth: true
        implicitHeight: VLCStyle.dp(26, VLCStyle.scale)
        spacing: VLCStyle.dp(8, VLCStyle.scale)

        T.Label {
            Layout.fillWidth: true
            text: row.label
            color: theme.fg.secondary
            opacity: row.enabled ? 1.0 : 0.45
            font.pixelSize: VLCStyle.fontSize_normal
            elide: Text.ElideRight
        }
    }

    component ToggleRow : OptionRow {
        id: toggleRow
        property bool checked
        signal toggled(bool checked)
        Widgets.SwitchExt {
            checked: toggleRow.checked
            Accessible.name: toggleRow.label
            onToggled: toggleRow.toggled(checked)
        }
    }

    component FilterRow : ToggleRow {
        property string filter
        property bool video: false
        checked: {
            void(root.revision)
            return video ? Redesign.isVideoFilterEnabled(filter) : Redesign.isAudioFilterEnabled(filter)
        }
        onToggled: (on) => video ? Redesign.setVideoFilterEnabled(filter, on) : Redesign.setAudioFilterEnabled(filter, on)
    }

    // Label, typed value and slider underneath
    component ValueRow : ColumnLayout {
        id: valueRow
        property string label
        property real value
        property real from: 0
        property real to: 1
        property real origin: from
        property real step: 0.05
        property int decimals: 2
        property string suffix
        property var labels: []
        signal edited(real value)

        Layout.fillWidth: true
        spacing: VLCStyle.dp(4, VLCStyle.scale)

        OptionRow {
            label: valueRow.label
            Widgets.TextFieldExt {
                id: field
                readonly property string display: valueRow.value.toFixed(valueRow.decimals) + valueRow.suffix
                Layout.preferredWidth: VLCStyle.dp(84, VLCStyle.scale)
                font.pixelSize: VLCStyle.fontSize_normal
                Accessible.name: valueRow.label
                Binding on text { when: !field.activeFocus; value: field.display }
                onEditingFinished: {
                    const typed = parseFloat(text)
                    if (!isNaN(typed) && text !== display)
                        valueRow.edited(Helpers.clamp(typed, valueRow.from, valueRow.to))
                }
            }
        }

        Widgets.BarSlider {
            Layout.fillWidth: true
            Accessible.name: valueRow.label
            from: valueRow.from
            to: valueRow.to
            origin: valueRow.origin
            stepSize: valueRow.step
            labels: valueRow.labels
            value: valueRow.value
            onMoved: valueRow.edited(value)
        }
    }

    component ConfigValueRow : ValueRow {
        property string key
        property string liveVar
        value: { void(root.revision); return Redesign.getConfigFloat(key) }
        onEdited: (v) => { Redesign.setConfigFloat(key, v, liveVar); root.revision++ }
    }

    component Combo : Widgets.ComboBoxExt {
        Layout.preferredWidth: VLCStyle.dp(150, VLCStyle.scale)
        font.pixelSize: VLCStyle.fontSize_normal
    }

    // A player variable with a fixed list of choices
    component ChoiceRow : OptionRow {
        id: choiceRow
        property VLCVarChoiceModel model
        enabled: model.currentRow >= 0
        Combo {
            model: choiceRow.model
            textRole: "display"
            currentIndex: choiceRow.model.currentRow
            Accessible.name: choiceRow.label
            onActivated: (index) => choiceRow.model.toggleIndex(index)
        }
    }

    component TextRow : OptionRow {
        id: textRow
        property string key
        property string placeholder
        Widgets.TextFieldExt {
            Layout.preferredWidth: VLCStyle.dp(150, VLCStyle.scale)
            font.pixelSize: VLCStyle.fontSize_normal
            placeholderText: textRow.placeholder
            Accessible.name: textRow.label
            text: { void(root.revision); return Redesign.getConfigString(textRow.key) }
            onEditingFinished: Redesign.setConfigString(textRow.key, text)
        }
    }

    component ColorRow : OptionRow {
        id: colorRow
        property string key
        readonly property string hex: {
            void(root.revision)
            return "#" + Redesign.getConfigInt(key).toString(16).padStart(6, "0").toUpperCase()
        }
        Rectangle {
            Layout.preferredWidth: VLCStyle.dp(18, VLCStyle.scale)
            Layout.preferredHeight: VLCStyle.dp(18, VLCStyle.scale)
            radius: VLCStyle.dp(2, VLCStyle.scale)
            color: colorRow.hex
            border.color: theme.border
        }
        Widgets.TextFieldExt {
            Layout.preferredWidth: VLCStyle.dp(84, VLCStyle.scale)
            font.pixelSize: VLCStyle.fontSize_normal
            Accessible.name: colorRow.label
            validator: RegularExpressionValidator { regularExpression: /#[0-9a-fA-F]{6}/ }
            text: colorRow.hex
            onEditingFinished: { Redesign.setConfigInt(colorRow.key, parseInt(text.slice(1), 16)); root.revision++ }
        }
    }

    component PanelButton : Widgets.PanelButton {
        Layout.fillWidth: true
    }

    component Tab : ColumnLayout {
        spacing: VLCStyle.dp(8, VLCStyle.scale)
        Layout.fillWidth: true
    }

    contentItem: ColumnLayout {
        spacing: VLCStyle.dp(8, VLCStyle.scale)

        Widgets.IconTabBar {
            Layout.fillWidth: true
            model: [{ text: qsTr("Playback"), icon: "playback", value: 0 },
                    { text: qsTr("Video"), icon: "video", value: 1 },
                    { text: qsTr("Audio"), icon: "audio_waves", value: 2 },
                    { text: qsTr("Subtitles"), icon: "subtitles_cc", value: 3 }]
            value: MainCtx.quickPrefsTab
            onActivated: (tab) => { MainCtx.quickPrefsTab = tab; flickable.contentY = 0 }
        }

        Flickable {
            id: flickable
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            contentWidth: width
            contentHeight: pages.implicitHeight
            T.ScrollBar.vertical: Widgets.ScrollBarExt { }

            ColumnLayout {
                id: pages
                width: flickable.width - VLCStyle.dp(8, VLCStyle.scale)

                Tab {
                    visible: MainCtx.quickPrefsTab === 0

                    ValueRow {
                        label: qsTr("Speed")
                        from: 0.25; to: 2; origin: 1; step: 0.05
                        suffix: "x"
                        labels: ["0.25", "0.5", "0.75", "1", "1.25", "1.5", "1.75", "2"]
                        value: Player.rate
                        onEdited: (v) => Player.rate = v
                    }

                    Separator { }
                    OptionRow { label: qsTr("Sleep timer") + (Redesign.sleepMinutesRemaining > 0 ? qsTr(" (%1 min left)").arg(Redesign.sleepMinutesRemaining) : "") }
                    Widgets.SegmentedControl {
                        Layout.fillWidth: true
                        model: [{ text: qsTr("Off"), value: 0 }].concat([15, 30, 45, 60, 90].map((m) => ({ text: qsTr("%1m").arg(m), value: m })))
                        value: selected
                        property int selected: 0
                        Binding on selected { when: Redesign.sleepMinutesRemaining === 0; value: 0 }
                        onActivated: (minutes) => { selected = minutes; Redesign.setSleepTimerMinutes(minutes) }
                    }

                    OptionRow { label: qsTr("A-B repeat") }
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: VLCStyle.dp(6, VLCStyle.scale)
                        PanelButton {
                            text: Player.ABloopState !== Player.ABLOOP_STATE_NONE ? "A  " + Player.ABLoopA.formatHMS() : qsTr("Set A")
                            onClicked: Player.setABLoopState(Player.ABLOOP_STATE_A)
                        }
                        PanelButton {
                            text: Player.ABloopState === Player.ABLOOP_STATE_B ? "B  " + Player.ABLoopB.formatHMS() : qsTr("Set B")
                            onClicked: Player.setABLoopState(Player.ABLOOP_STATE_B)
                        }
                        PanelButton {
                            text: qsTr("Clear")
                            enabled: Player.ABloopState !== Player.ABLOOP_STATE_NONE
                            onClicked: Player.setABLoopState(Player.ABLOOP_STATE_NONE)
                        }
                    }

                    Separator { }
                    ToggleRow {
                        label: qsTr("Show subtitle timeline")
                        checked: Redesign.subTimelineEnabled
                        onToggled: (on) => Redesign.subTimelineEnabled = on
                    }
                    ToggleRow {
                        label: qsTr("Show waveform on the seek bar")
                        checked: Redesign.waveformEnabled
                        onToggled: (on) => Redesign.waveformEnabled = on
                    }
                    ToggleRow {
                        label: qsTr("Show metadata")
                        checked: Redesign.showMetadataInPlayer
                        onToggled: (on) => Redesign.showMetadataInPlayer = on
                    }

                    Separator { }
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: VLCStyle.dp(6, VLCStyle.scale)
                        PanelButton { text: qsTr("Next frame"); enabled: Player.hasVideoOutput; onClicked: Player.nextFrame() }
                        PanelButton { text: qsTr("Snapshot"); enabled: Player.hasVideoOutput; onClicked: Player.snapshot() }
                        PanelButton {
                            text: Player.recording ? qsTr("Stop") : qsTr("Record")
                            enabled: Player.isStarted
                            onClicked: Player.recording = !Player.recording
                        }
                    }
                }

                Tab {
                    visible: MainCtx.quickPrefsTab === 1

                    Heading { text: qsTr("Defaults") }
                    OptionRow { label: qsTr("Flip") }
                    Widgets.SegmentedControl {
                        Layout.fillWidth: true
                        model: [{ text: qsTr("None"), value: 0 }, { text: qsTr("Horizontal"), value: 1 }, { text: qsTr("Vertical"), value: 2 }]
                        value: { void(root.revision); return Redesign.videoFlipMode() }
                        onActivated: (mode) => { Redesign.setVideoFlipMode(mode); root.revision++ }
                    }
                    OptionRow { label: qsTr("Rotate") }
                    Widgets.SegmentedControl {
                        Layout.fillWidth: true
                        model: [0, 90, 180, 270].map((d) => ({ text: d + "\u00B0", value: d }))
                        value: { void(root.revision); return Redesign.videoRotateDegrees() }
                        onActivated: (degrees) => { Redesign.setVideoRotateDegrees(degrees); root.revision++ }
                    }
                    ChoiceRow { label: qsTr("Zoom"); model: Player.zoom }
                    ChoiceRow { label: qsTr("Aspect ratio"); model: Player.aspectRatio }
                    ChoiceRow { label: qsTr("Crop"); model: Player.crop }
                    ChoiceRow { label: qsTr("Deinterlace"); model: Player.deinterlace }

                    Separator { }
                    Heading { text: qsTr("Filters") }
                    FilterRow { id: adjust; label: qsTr("Picture adjustments"); filter: "adjust"; video: true }
                    ColumnLayout {
                        visible: adjust.checked
                        Layout.fillWidth: true
                        ConfigValueRow { label: qsTr("Hue"); key: "hue"; liveVar: "hue"; from: -180; to: 180; origin: 0; step: 1; decimals: 0; suffix: "\u00B0" }
                        ConfigValueRow { label: qsTr("Brightness"); key: "brightness"; liveVar: "brightness"; to: 2; origin: 1 }
                        ConfigValueRow { label: qsTr("Contrast"); key: "contrast"; liveVar: "contrast"; to: 2; origin: 1 }
                        ConfigValueRow { label: qsTr("Saturation"); key: "saturation"; liveVar: "saturation"; to: 3; origin: 1 }
                        ConfigValueRow { label: qsTr("Gamma"); key: "gamma"; liveVar: "gamma"; from: 0.01; to: 10; origin: 1 }
                    }
                    FilterRow { label: qsTr("Sharpen"); filter: "sharpen"; video: true }
                    FilterRow { label: qsTr("Sepia"); filter: "sepia"; video: true }
                    FilterRow { label: qsTr("Film grain"); filter: "grain"; video: true }
                    FilterRow { label: qsTr("Motion blur"); filter: "motionblur"; video: true }
                    FilterRow { label: qsTr("Remove banding"); filter: "gradfun"; video: true }
                    FilterRow { label: qsTr("3D to anaglyph"); filter: "anaglyph"; video: true }
                }

                Tab {
                    visible: MainCtx.quickPrefsTab === 2

                    Heading { text: qsTr("Defaults") }
                    TextRow { label: qsTr("Audio language"); key: "audio-language"; placeholder: qsTr("e.g. en, English") }
                    OptionRow {
                        label: qsTr("Stereo mode")
                        Combo {
                            readonly property var choices: Redesign.getConfigChoices("stereo-mode")
                            model: choices
                            textRole: "text"
                            Accessible.name: qsTr("Stereo mode")
                            currentIndex: { void(root.revision); return choices.findIndex((c) => c.value === Redesign.getConfigInt("stereo-mode")) }
                            onActivated: (index) => Redesign.setConfigInt("stereo-mode", choices[index].value, "stereo-mode")
                        }
                    }

                    Separator { }
                    Heading { text: qsTr("Synchronization") }
                    ValueRow {
                        label: qsTr("Audio track delay")
                        from: -10; to: 10; origin: 0; step: 0.05; decimals: 3
                        suffix: " s"
                        labels: ["-10 s", "0 s", "+10 s"]
                        value: Player.audioDelayMS / 1000
                        onEdited: (v) => Player.audioDelayMS = Math.round(v * 1000)
                    }

                    Separator { }
                    Heading { text: qsTr("Filters") }
                    FilterRow { id: equalizer; label: qsTr("Equalizer"); filter: "equalizer" }
                    ColumnLayout {
                        visible: equalizer.checked
                        Layout.fillWidth: true
                        spacing: VLCStyle.dp(6, VLCStyle.scale)

                        Combo {
                            Layout.fillWidth: true
                            model: Redesign.eqPresets()
                            textRole: "name"
                            Accessible.name: qsTr("Equalizer preset")
                            currentIndex: { void(root.revision); return Redesign.currentEqPresetIndex() }
                            onActivated: (index) => Redesign.applyEqPreset(index)
                        }
                        PanelButton {
                            text: bands.visible ? qsTr("Hide bands") : qsTr("Expand settings")
                            onClicked: bands.visible = !bands.visible
                        }
                        ColumnLayout {
                            id: bands
                            visible: false
                            Layout.fillWidth: true
                            ValueRow {
                                label: qsTr("Preamp"); from: -20; to: 20; origin: 0; step: 0.5; decimals: 1; suffix: " dB"
                                value: { void(root.revision); return Redesign.eqPreamp() }
                                onEdited: (v) => Redesign.setEqPreamp(v)
                            }
                            Repeater {
                                model: ["60 Hz", "170 Hz", "310 Hz", "600 Hz", "1 kHz", "3 kHz", "6 kHz", "12 kHz", "14 kHz", "16 kHz"]
                                ValueRow {
                                    required property string modelData
                                    required property int index
                                    label: modelData; from: -20; to: 20; origin: 0; step: 0.5; decimals: 1; suffix: " dB"
                                    value: { void(root.revision); return Number(Redesign.eqBands()[index]) }
                                    onEdited: (v) => Redesign.setEqBand(index, v)
                                }
                            }
                        }
                        ToggleRow {
                            label: qsTr("2 pass")
                            checked: { void(root.revision); return Redesign.eqTwoPass() }
                            onToggled: (on) => Redesign.setEqTwoPass(on)
                        }
                    }
                    FilterRow { label: qsTr("Compressor"); filter: "compressor" }
                    FilterRow { label: qsTr("Volume normalizer"); filter: "normvol" }
                    FilterRow { label: qsTr("Spatializer"); filter: "spatializer" }
                    FilterRow { label: qsTr("Stereo widener"); filter: "stereo_widen" }
                    FilterRow { label: qsTr("Headphone surround"); filter: "headphone" }
                    FilterRow { label: qsTr("Karaoke (remove vocals)"); filter: "karaoke" }
                    FilterRow { id: pitch; label: qsTr("Adjust pitch"); filter: "scaletempo_pitch" }
                    ConfigValueRow {
                        visible: pitch.checked
                        label: qsTr("Pitch"); key: "pitch-shift"; liveVar: "pitch-shift"
                        from: -12; to: 12; origin: 0; step: 0.25; suffix: " st"
                    }
                }

                Tab {
                    visible: MainCtx.quickPrefsTab === 3

                    Heading { text: qsTr("Defaults") }
                    TextRow { label: qsTr("Subtitle language"); key: "sub-language"; placeholder: qsTr("e.g. en, English") }
                    PanelButton { text: qsTr("Add subtitles"); onClicked: Redesign.openSubtitlesBatchDialog(0) }

                    Separator { }
                    Heading { text: qsTr("Synchronization") }
                    ValueRow {
                        label: qsTr("Subtitle track delay")
                        from: -10; to: 10; origin: 0; step: 0.05; decimals: 3
                        suffix: " s"
                        labels: ["-10 s", "0 s", "+10 s"]
                        value: Player.subtitleDelayMS / 1000
                        onEdited: (v) => {
                            Player.subtitleDelayMS = Math.round(v * 1000)
                            Redesign.markSubtitleTimingModified(Player.subtitleDelayMS !== 0)
                        }
                    }
                    ValueRow {
                        label: qsTr("Subtitle speed")
                        from: 0.5; to: 2; origin: 1; step: 0.01; decimals: 3
                        suffix: "x"
                        value: Player.subtitleFPS
                        onEdited: (v) => Player.subtitleFPS = v
                    }
                    ToggleRow {
                        label: qsTr("Show subtitle timeline")
                        checked: Redesign.subTimelineEnabled
                        onToggled: (on) => Redesign.subTimelineEnabled = on
                    }

                    Separator { }
                    Heading { text: qsTr("Appearance") }
                    ValueRow {
                        label: qsTr("Font size")
                        from: 25; to: 300; origin: 100; step: 5; decimals: 0
                        suffix: " %"
                        value: { void(root.revision); return Redesign.getConfigInt("sub-text-scale", 100) }
                        onEdited: (v) => { Redesign.setSubtitleScale(Math.round(v)); root.revision++ }
                    }
                    T.Label {
                        Layout.fillWidth: true
                        Layout.topMargin: VLCStyle.dp(6, VLCStyle.scale)
                        text: qsTr("Size changes right away. The options below apply from the next file you open.")
                        color: theme.fg.secondary
                        font.pixelSize: VLCStyle.fontSize_small
                        wrapMode: Text.WordWrap
                    }
                    TextRow { label: qsTr("Font"); key: "freetype-font"; placeholder: "Arial" }
                    ColorRow { label: qsTr("Text color"); key: "freetype-color" }
                    ColorRow { label: qsTr("Outline color"); key: "freetype-outline-color" }
                    OptionRow { label: qsTr("Outline thickness") }
                    Widgets.SegmentedControl {
                        Layout.fillWidth: true
                        model: Redesign.getConfigChoices("freetype-outline-thickness")
                        value: { void(root.revision); return Redesign.getConfigInt("freetype-outline-thickness") }
                        onActivated: (v) => { Redesign.setConfigInt("freetype-outline-thickness", v); root.revision++ }
                    }
                    ValueRow {
                        label: qsTr("Background opacity")
                        to: 100; step: 5; decimals: 0; suffix: " %"
                        value: { void(root.revision); return Redesign.getConfigInt("freetype-background-opacity") / 2.55 }
                        onEdited: (v) => { Redesign.setConfigInt("freetype-background-opacity", Math.round(v * 2.55)); root.revision++ }
                    }
                    ValueRow {
                        label: qsTr("Vertical offset")
                        to: 200; step: 5; decimals: 0; suffix: " px"
                        value: { void(root.revision); return Redesign.getConfigInt("sub-margin") }
                        onEdited: (v) => { Redesign.setConfigInt("sub-margin", Math.round(v)); root.revision++ }
                    }

                    Separator { }
                    Heading { text: qsTr("Preset") }
                    Combo {
                        id: presets
                        Layout.fillWidth: true
                        model: { void(root.revision); return Redesign.subtitlePresets() }
                        textRole: "name"
                        Accessible.name: qsTr("Subtitle preset")
                        currentIndex: {
                            void(root.revision)
                            return Redesign.subtitlePresets().findIndex((p) => p.name === Redesign.getUiSetting("activeSubtitlePreset", ""))
                        }
                        onActivated: (index) => Redesign.applySubtitlePreset(Redesign.subtitlePresets()[index].name)
                    }
                    RowLayout {
                        Layout.fillWidth: true
                        Widgets.TextFieldExt {
                            id: presetName
                            Layout.fillWidth: true
                            font.pixelSize: VLCStyle.fontSize_normal
                            placeholderText: qsTr("New preset name, e.g. the show")
                            onAccepted: savePreset.clicked()
                        }
                        Widgets.PanelButton {
                            id: savePreset
                            text: qsTr("Save")
                            enabled: presetName.text.trim() !== ""
                            onClicked: { Redesign.saveSubtitlePreset(presetName.text); presetName.clear() }
                        }
                    }
                }
            }
        }

        PanelButton {
            text: qsTr("Open Advanced Settings")
            onClicked: {
                MainCtx.quickPrefsVisible = false
                // Playback, Video, Audio, Subtitles follow each other in the settings
                Redesign.openSettings(4 + MainCtx.quickPrefsTab)
            }
        }
    }

    Keys.onEscapePressed: MainCtx.quickPrefsVisible = false
}
