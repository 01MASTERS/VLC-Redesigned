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
import VLC.Dialogs
import VLC.Util

T.Popup {
    id: root

    modal: true
    dim: true
    focus: true
    closePolicy: T.Popup.CloseOnEscape | T.Popup.CloseOnPressOutside

    width: Math.min(parent ? parent.width * 0.92 : 0, VLCStyle.dp(860, VLCStyle.scale))
    height: Math.min(parent ? parent.height * 0.92 : 0, VLCStyle.dp(680, VLCStyle.scale))
    anchors.centerIn: parent
    padding: 0

    property int selectedCategory: 0
    property bool showAdvanced: false
    // bumped to re-read options, which have no change notification
    property int revision: 0
    readonly property string query: searchField.text.trim().toLowerCase()

    readonly property ColorContext colorContext: ColorContext {
        id: theme
        colorSet: ColorContext.Window
    }

    function openCategory(index) {
        selectCategory(index)
        searchField.clear()
        revision++
        open()
    }

    function selectCategory(index) {
        selectedCategory = Helpers.clamp(index, 0, pages.length - 1)
        showAdvanced = false
        rowsView.positionViewAtBeginning()
    }

    onClosed: Redesign.saveConfig()

    // Page rows:
    //   h: heading
    //   t: title, key: VLC option, live: variable updated on the running player
    //   kind: "bool" (default), "choice", "module" (cap), "text", "password", "path", "range" (from, to, step,
    //         suffix, factor), "color", or "custom" with component
    //   help: replaces the help text of the option, adv: only listed under Advanced Options
    readonly property var pages: [
        { section: qsTr("App"), title: qsTr("General"), heading: qsTr("Global Settings"), icon: "general", rows: [
            { h: qsTr("Appearance") },
            { t: qsTr("Theme"), kind: "custom", component: themeControl },
            { t: qsTr("Accent color"), kind: "custom", component: accentControl },
            { t: qsTr("Interface scale"), kind: "custom", component: scaleControl },
            { h: qsTr("Startup") },
            { t: qsTr("Show error dialogs"), key: "qt-error-dialogs" },
            { t: qsTr("Check for updates automatically"), key: "qt-updates-notif" },
            { t: qsTr("Welcome screen"), kind: "custom", component: onboardingControl },
            { h: qsTr("Diagnostics") },
            { t: qsTr("Save a log"), key: "file-logging" },
            { t: qsTr("Log file"), key: "logfile", kind: "text" },
            { t: qsTr("Log details"), key: "log-verbose", kind: "choice" },
            { h: qsTr("Everything else"), adv: true },
            { t: qsTr("All VLC options"), kind: "custom", component: classicControl, adv: true,
              help: qsTr("Opens the classic preferences window, which lists every option of every module.") },
            { t: qsTr("Reset all settings"), kind: "custom", component: resetControl, adv: true }
        ] },
        { section: qsTr("App"), title: qsTr("Interface"), heading: qsTr("Interface Settings"), icon: "interface", rows: [
            { h: qsTr("Window") },
            { t: qsTr("Play video inside main window"), key: "embedded-video" },
            { t: qsTr("Resize window to fit video"), key: "qt-video-autoresize" },
            { t: qsTr("Keep window above other windows"), key: "video-on-top", live: "video-on-top" },
            { t: qsTr("Use the system title bar"), key: "qt-titlebar" },
            { t: qsTr("Show the file name in the title bar"), key: "qt-name-in-title" },
            { t: qsTr("Picture in Picture when leaving the player"), key: "qt-pip-mode" },
            { h: qsTr("Playback Controls") },
            { t: qsTr("Keep the controls outside the video"), kind: "custom", component: pinControl },
            { t: qsTr("Fullscreen button in the title bar"), kind: "custom", component: topFullscreenControl },
            { t: qsTr("Start in compact mode"), key: "qt-minimal-view" },
            { t: qsTr("Hide the controls after"), key: "mouse-hide-timeout", kind: "range", from: 0, to: 10, step: 0.5, factor: 1000, suffix: " s" },
            { t: qsTr("Show controls in fullscreen"), key: "qt-fs-controller" },
            { t: qsTr("Buttons and layout"), kind: "custom", component: customizeControl },
            { h: qsTr("Notifications and System Tray") },
            { t: qsTr("Show the tray icon"), key: "qt-system-tray" },
            { t: qsTr("Notify when the media changes"), key: "qt-notification", kind: "choice" },
            { t: qsTr("Close to the system tray"), key: "qt-close-to-system-tray" },
            { t: qsTr("Pause when minimized"), key: "qt-pause-minimized" }
        ] },
        { section: qsTr("App"), title: qsTr("Privacy"), heading: qsTr("Privacy Settings"), icon: "privacy", rows: [
            { h: qsTr("History") },
            { t: qsTr("Save recently played items"), key: "save-recentplay" },
            { t: qsTr("Remember the playback position"), key: "restore-playback-pos", kind: "choice" },
            { h: qsTr("Network") },
            { t: qsTr("Fetch titles and cover art from the internet"), key: "metadata-network-access" },
            { t: qsTr("Last.fm username"), key: "lastfm-username", kind: "text" },
            { t: qsTr("Last.fm password"), key: "lastfm-password", kind: "password" },
            { t: qsTr("Last.fm submission URL"), key: "scrobbler-url", kind: "text", adv: true }
        ] },
        { section: qsTr("App"), title: qsTr("Controls"), heading: qsTr("Mouse, Keyboard & Remote Controls"), icon: "shortcuts", rows: [
            { h: qsTr("Keyboard Shortcuts") },
            { t: qsTr("Shortcuts"), kind: "custom", component: shortcutsControl },
            { h: qsTr("Skip Amounts") },
            { t: qsTr("Very short skip"), key: "extrashort-jump-size", kind: "text", suffix: " s" },
            { t: qsTr("Short skip"), key: "short-jump-size", kind: "text", suffix: " s" },
            { t: qsTr("Medium skip"), key: "medium-jump-size", kind: "text", suffix: " s" },
            { t: qsTr("Long skip"), key: "long-jump-size", kind: "text", suffix: " s" },
            { h: qsTr("Mouse") },
            { t: qsTr("Scroll wheel"), key: "hotkeys-y-wheel-mode", kind: "choice" },
            { t: qsTr("Horizontal scroll"), key: "hotkeys-x-wheel-mode", kind: "choice" },
            { h: qsTr("Remotes") },
            { t: qsTr("Web remote control password"), key: "http-password", kind: "password" },
            { t: qsTr("Port"), key: "http-port", kind: "text" }
        ] },
        { section: qsTr("Media"), title: qsTr("Playback"), heading: qsTr("Playback Defaults"), icon: "playback", rows: [
            { h: qsTr("Startup") },
            { t: qsTr("Continue where you left off"), key: "restore-playback-pos", kind: "choice" },
            { t: qsTr("Start paused"), key: "start-paused" },
            { t: qsTr("Default speed"), key: "rate", kind: "range", from: 0.25, to: 2, step: 0.05, suffix: "x" },
            { h: qsTr("Seek Bar") },
            { t: qsTr("Show subtitle timeline"), kind: "custom", component: timelineControl },
            { t: qsTr("Show waveform for music"), kind: "custom", component: waveformControl },
            { t: qsTr("Show metadata"), kind: "custom", component: metadataControl },
            { t: qsTr("Fast seeking"), key: "input-fast-seek" },
            { h: qsTr("Order") },
            { t: qsTr("Shuffle"), key: "random" },
            { t: qsTr("Repeat the queue"), key: "loop" },
            { t: qsTr("Repeat the current item"), key: "repeat" },
            { t: qsTr("Stop after each item"), key: "play-and-stop" },
            { t: qsTr("Pause on the last frame"), key: "play-and-pause" },
            { t: qsTr("Quit when the queue ends"), key: "play-and-exit" },
            { h: qsTr("Tracks"), adv: true },
            { t: qsTr("Preferred video quality"), key: "preferred-resolution", kind: "choice", adv: true },
            { t: qsTr("Keep pitch when the speed changes"), key: "audio-time-stretch", adv: true }
        ] },
        { section: qsTr("Media"), title: qsTr("Video"), heading: qsTr("Video Defaults"), icon: "video", rows: [
            { h: qsTr("Output") },
            { t: qsTr("Enable video"), key: "video" },
            { t: qsTr("Start videos in fullscreen"), key: "fullscreen" },
            { t: qsTr("Stop the screensaver during playback"), key: "disable-screensaver" },
            { h: qsTr("Deinterlacing") },
            { t: qsTr("Deinterlacing"), key: "deinterlace", kind: "choice" },
            { t: qsTr("Method"), key: "deinterlace-mode", kind: "choice" },
            { h: qsTr("Framing") },
            { t: qsTr("Aspect ratio"), key: "aspect-ratio", kind: "text", placeholder: "16:9" },
            { t: qsTr("Crop"), key: "crop", kind: "text", placeholder: "4:3" },
            { h: qsTr("Snapshots") },
            { t: qsTr("Save snapshots to"), key: "snapshot-path", kind: "path" },
            { t: qsTr("Format"), key: "snapshot-format", kind: "choice" },
            { h: qsTr("Renderer"), adv: true },
            { t: qsTr("Video output module"), key: "vout", kind: "module", cap: "vout display", adv: true }
        ] },
        { section: qsTr("Media"), title: qsTr("Audio"), heading: qsTr("Audio Defaults"), icon: "audio_waves", rows: [
            { h: qsTr("Output") },
            { t: qsTr("Enable audio"), key: "audio" },
            { t: qsTr("Preferred language"), key: "audio-language", kind: "text", placeholder: qsTr("e.g. en, English") },
            { t: qsTr("Stereo mode"), key: "stereo-mode", kind: "choice", live: "stereo-mode" },
            { h: qsTr("Volume") },
            { t: qsTr("Maximum volume"), key: "qt-max-volume", kind: "range", from: 100, to: 300, step: 5, suffix: " %" },
            { t: qsTr("Remember the last volume"), key: "volume-save" },
            { t: qsTr("Volume step"), key: "volume-step", kind: "text" },
            { h: qsTr("Loudness") },
            { t: qsTr("Replay gain"), key: "audio-replay-gain-mode", kind: "choice" },
            { t: qsTr("Replay gain preamp"), key: "audio-replay-gain-preamp", kind: "range", from: -20, to: 20, step: 0.5, suffix: " dB" },
            { h: qsTr("Effects") },
            { t: qsTr("Equalizer and filters"), kind: "custom", component: audioEffectsControl },
            { h: qsTr("Renderer"), adv: true },
            { t: qsTr("Audio output module"), key: "aout", kind: "module", cap: "audio output", adv: true }
        ] },
        { section: qsTr("Media"), title: qsTr("Subtitles"), heading: qsTr("Subtitle Defaults"), icon: "subtitles_cc", rows: [
            { h: qsTr("Tracks & Languages") },
            { t: qsTr("Enable subtitles"), key: "spu" },
            { t: qsTr("Preferred language"), key: "sub-language", kind: "text", placeholder: qsTr("e.g. en, English") },
            { t: qsTr("Text encoding"), key: "subsdec-encoding", kind: "choice" },
            { h: qsTr("Loading Subtitles") },
            { t: qsTr("Load subtitle files automatically"), key: "sub-autodetect-file" },
            { t: qsTr("File name matching"), key: "sub-autodetect-fuzzy", kind: "choice", choices: [
                { value: 0, text: qsTr("Never load") },
                { value: 1, text: qsTr("Any subtitle file") },
                { value: 2, text: qsTr("Contains the movie name") },
                { value: 3, text: qsTr("Movie name with extra characters") },
                { value: 4, text: qsTr("Exactly the movie name") } ],
              help: qsTr("Which subtitle files in the folder of the video are picked up.") },
            { h: qsTr("Appearance") },
            { t: qsTr("Font size"), kind: "range", key: "sub-text-scale", from: 25, to: 300, step: 5, suffix: " %" },
            { t: qsTr("Font"), key: "freetype-font", kind: "text", placeholder: "Arial" },
            { t: qsTr("Bold"), key: "freetype-bold" },
            { t: qsTr("Text color"), key: "freetype-color", kind: "color" },
            { t: qsTr("Text opacity"), key: "freetype-opacity", kind: "range", from: 0, to: 100, step: 5, factor: 2.55, suffix: " %" },
            { t: qsTr("Outline thickness"), key: "freetype-outline-thickness", kind: "choice" },
            { t: qsTr("Outline color"), key: "freetype-outline-color", kind: "color" },
            { t: qsTr("Shadow opacity"), key: "freetype-shadow-opacity", kind: "range", from: 0, to: 100, step: 5, factor: 2.55, suffix: " %" },
            { t: qsTr("Background color"), key: "freetype-background-color", kind: "color" },
            { t: qsTr("Background opacity"), key: "freetype-background-opacity", kind: "range", from: 0, to: 100, step: 5, factor: 2.55, suffix: " %" },
            { t: qsTr("Vertical offset"), key: "sub-margin", kind: "range", from: 0, to: 200, step: 5, suffix: " px" },
            { h: qsTr("On-Screen Messages") },
            { t: qsTr("On-screen display"), key: "osd" },
            { t: qsTr("Show feedback for shortcuts"), kind: "custom", component: osdControl },
            { t: qsTr("Show filename when a video starts"), key: "video-title-show" },
            { t: qsTr("Show filename for"), key: "video-title-timeout", kind: "range", from: 0.5, to: 10, step: 0.5, factor: 1000, suffix: " s" }
        ] },
        { section: qsTr("Media"), title: qsTr("Library"), heading: qsTr("Playlists, Folders & Files"), icon: "open_folder", rows: [
            { h: qsTr("Opening Files") },
            { t: qsTr("Only allow one VLC window"), key: "one-instance" },
            { t: qsTr("Apply to files opened from the file manager"), key: "one-instance-when-started-from-file" },
            { t: qsTr("Add to the queue instead of replacing it"), key: "playlist-enqueue" },
            { t: qsTr("When opening a folder"), key: "recursive", kind: "choice" },
            { t: qsTr("Show hidden files"), key: "show-hiddenfiles" },
            { h: qsTr("Media Library") },
            { t: qsTr("Use the media library"), key: "media-library" },
            { t: qsTr("Library folders"), kind: "custom", component: foldersControl }
        ] },
        { section: qsTr("System"), title: qsTr("Network"), heading: qsTr("Network Connections & Security"), icon: "open_network", rows: [
            { h: qsTr("Buffering") },
            { t: qsTr("Network streams"), key: "network-caching", kind: "text", suffix: " ms" },
            { t: qsTr("Local files"), key: "file-caching", kind: "text", suffix: " ms" },
            { t: qsTr("Discs"), key: "disc-caching", kind: "text", suffix: " ms" },
            { t: qsTr("Live capture"), key: "live-caching", kind: "text", suffix: " ms" },
            { h: qsTr("Proxy") },
            { t: qsTr("HTTP proxy"), key: "http-proxy", kind: "text", placeholder: qsTr("System proxy") },
            { t: qsTr("HTTP proxy password"), key: "http-proxy-pwd", kind: "password" },
            { h: qsTr("Security") },
            { t: qsTr("Verify certificates against the system trust store"), key: "gnutls-system-trust" },
            { t: qsTr("Cipher preference"), key: "gnutls-priorities", kind: "choice" }
        ] },
        { section: qsTr("System"), title: qsTr("Performance"), heading: qsTr("Performance Settings"), icon: "performance", rows: [
            { h: qsTr("Decoding") },
            { t: qsTr("Hardware-accelerated decoding"), key: "dec-dev", kind: "choice" },
            { t: qsTr("Skip the H.264 loop filter"), key: "avcodec-skiploopfilter", kind: "choice" },
            { t: qsTr("Decoding threads"), key: "avcodec-threads", kind: "text" },
            { h: qsTr("Smooth Playback") },
            { t: qsTr("Drop frames when the system can't keep up"), key: "drop-late-frames" },
            { t: qsTr("High process priority"), key: "high-priority" },
            { h: qsTr("Clock"), adv: true },
            { t: qsTr("Clock synchronization"), key: "clock-master", kind: "choice", adv: true },
            { t: qsTr("Clock jitter"), key: "clock-jitter", kind: "text", suffix: " ms", adv: true },
            { t: qsTr("Clock reference averaging"), key: "cr-average", kind: "text", adv: true }
        ] },
        { section: qsTr("System"), title: qsTr("Recording"), heading: qsTr("Recording, Casting & Streaming Out"), icon: "recording", rows: [
            { h: qsTr("Recording") },
            { t: qsTr("Save recordings to"), key: "input-record-path", kind: "path" },
            { t: qsTr("Record without re-encoding when possible"), key: "input-record-native" },
            { h: qsTr("Casting") },
            { t: qsTr("Cast quality"), key: "sout-chromecast-conversion-quality", kind: "choice" },
            { h: qsTr("Streaming") },
            { t: qsTr("Play locally while streaming"), key: "sout-display" },
            { t: qsTr("Include audio"), key: "sout-audio" },
            { t: qsTr("Include video"), key: "sout-video" },
            { t: qsTr("Include subtitles"), key: "sout-spu" },
            { t: qsTr("Encoding preset"), key: "sout-x264-preset", kind: "choice" },
            { t: qsTr("Tuning"), key: "sout-x264-tune", kind: "choice" }
        ] },
        { section: qsTr("System"), title: qsTr("Extensions"), heading: qsTr("Extensions & Scripts"), icon: "plugins", rows: [
            { h: qsTr("Extensions") },
            { t: qsTr("Installed and available extensions"), kind: "custom", component: extensionsControl },
            { t: qsTr("Load extensions on startup"), key: "qt-autoload-extensions" }
        ].concat(Redesign.extensionEntries().map((e) => ({ t: e.name, kind: "custom", component: installedLabel, help: e.path }))) }
    ]

    readonly property var visibleRows: {
        if (query !== "") {
            // search every page, advanced options included
            const found = []
            for (const page of pages) {
                const hits = page.rows.filter((r) => r.t && (r.t + " " + (r.key ?? "")).toLowerCase().includes(query))
                if (hits.length > 0)
                    found.push({ h: page.title }, ...hits)
            }
            return found
        }
        return pages[selectedCategory].rows.filter((r) => showAdvanced || !r.adv)
    }

    component Combo : Widgets.ComboBoxExt {
        implicitWidth: VLCStyle.dp(230, VLCStyle.scale)
        font.pixelSize: VLCStyle.fontSize_normal
    }
    component Field : Widgets.TextFieldExt {
        implicitWidth: VLCStyle.dp(230, VLCStyle.scale)
        font.pixelSize: VLCStyle.fontSize_normal
    }

    Component { id: themeControl; Widgets.SegmentedControl {
        implicitWidth: VLCStyle.dp(230, VLCStyle.scale)
        model: [{ text: qsTr("Dark"), value: 2 }, { text: qsTr("Light"), value: 1 }, { text: qsTr("System"), value: 0 }]
        value: MainCtx.colorScheme.currentIndex
        onActivated: (index) => MainCtx.colorScheme.currentIndex = index
    } }
    Component { id: accentControl; RowLayout {
        spacing: VLCStyle.dp(6, VLCStyle.scale)
        Repeater {
            model: MainCtx.accentColors
            T.AbstractButton {
                required property var modelData
                required property int index
                implicitWidth: VLCStyle.dp(20, VLCStyle.scale)
                implicitHeight: implicitWidth
                hoverEnabled: true
                activeFocusOnTab: true
                Accessible.role: Accessible.RadioButton
                Accessible.name: modelData.name
                T.ToolTip.visible: hovered
                T.ToolTip.text: modelData.name
                background: Rectangle {
                    radius: VLCStyle.dp(3, VLCStyle.scale)
                    color: modelData.hex
                    border.width: MainCtx.accentColorIndex === index || visualFocus ? 2 : 0
                    border.color: theme.fg.primary
                }
                onClicked: MainCtx.accentColorIndex = index
            }
        }
    } }
    Component { id: scaleControl; Widgets.BarSlider {
        implicitWidth: VLCStyle.dp(230, VLCStyle.scale)
        from: 0.5; to: 2; origin: 1; stepSize: 0.1
        labels: ["0.5x", "2x"]
        value: MainCtx.getIntfUserScaleFactor()
        onPressedChanged: if (!pressed) MainCtx.setIntfUserScaleFactor(value)
    } }
    component Toggle : Widgets.SwitchExt { Accessible.name: parent?.row?.t ?? "" }
    Component { id: pinControl; Toggle { checked: MainCtx.pinVideoControls; onToggled: MainCtx.pinVideoControls = checked } }
    Component { id: timelineControl; Toggle { checked: Redesign.subTimelineEnabled; onToggled: Redesign.subTimelineEnabled = checked } }
    Component { id: waveformControl; Toggle { checked: Redesign.waveformEnabled; onToggled: Redesign.waveformEnabled = checked } }
    Component { id: metadataControl; Toggle { checked: Redesign.showMetadataInPlayer; onToggled: Redesign.showMetadataInPlayer = checked } }
    Component { id: osdControl; Toggle { checked: Redesign.shortcutOsdEnabled; onToggled: Redesign.shortcutOsdEnabled = checked } }
    Component { id: topFullscreenControl; Toggle {
        checked: Redesign.getUiSetting("showTopFullscreen", true).toString() === "true"
        onToggled: Redesign.setUiSetting("showTopFullscreen", checked)
    } }
    Component { id: onboardingControl; Widgets.PanelButton { text: qsTr("Show"); onClicked: { root.close(); MainCtx.firstrunOpen = true } } }
    Component { id: classicControl; Widgets.PanelButton { text: qsTr("Open"); onClicked: { root.close(); Redesign.openClassicPreferences() } } }
    Component { id: resetControl; Widgets.PanelButton {
        property bool armed: false
        text: armed ? qsTr("Click again to reset") : qsTr("Reset")
        onClicked: {
            if (armed) {
                Redesign.resetPreferences()
                root.revision++
            }
            armed = !armed
        }
        onHoveredChanged: if (!hovered) armed = false
    } }
    Component { id: customizeControl; Widgets.PanelButton { text: qsTr("Customize Player"); onClicked: { root.close(); Redesign.openCustomizePlayer() } } }
    Component { id: shortcutsControl; Widgets.PanelButton { text: qsTr("Edit Keyboard Shortcuts"); onClicked: { root.close(); Redesign.openKeyboardShortcuts() } } }
    Component { id: audioEffectsControl; Widgets.PanelButton { text: qsTr("Open Effects"); onClicked: { root.close(); MainCtx.quickPrefsTab = 2; MainCtx.quickPrefsVisible = true } } }
    Component { id: extensionsControl; Widgets.PanelButton { text: qsTr("Find more extensions"); onClicked: { root.close(); Redesign.openVlcExtensionDialog() } } }
    Component { id: installedLabel; T.Label { text: qsTr("Installed"); color: theme.fg.secondary; font.pixelSize: VLCStyle.fontSize_normal } }
    Component { id: foldersControl; Widgets.PanelButton {
        text: qsTr("Add folder")
        onClicked: {
            const folder = Redesign.browseDirectory(qsTr("Add a folder to the library"))
            if (folder !== "")
                Redesign.addMediaLibraryFolder(folder)
        }
    } }

    // Generic controls: `row` is the page row, provided by the Loader
    Component { id: boolControl; Widgets.SwitchExt {
        readonly property var row: parent?.row ?? ({})
        Accessible.name: row.t
        checked: { void(root.revision); return Redesign.getConfigBool(row.key) }
        onToggled: { Redesign.setConfigBool(row.key, checked, row.live ?? ""); root.revision++ }
    } }
    Component { id: choiceControl; Combo {
        readonly property var row: parent?.row ?? ({})
        readonly property var choices: row.kind === "module" ? Redesign.getModuleChoices(row.cap) : (row.choices ?? Redesign.getConfigChoices(row.key))
        readonly property bool numeric: choices.length > 0 && typeof choices[0].value === "number"
        Accessible.name: row.t
        model: choices
        textRole: "text"
        currentIndex: {
            void(root.revision)
            const current = numeric ? Redesign.getConfigInt(row.key) : Redesign.getConfigString(row.key)
            return choices.findIndex((c) => c.value === current)
        }
        onActivated: (index) => {
            if (numeric)
                Redesign.setConfigInt(row.key, choices[index].value, row.live ?? "")
            else
                Redesign.setConfigString(row.key, choices[index].value, row.live ?? "")
            root.revision++
        }
    } }
    Component { id: textControl; RowLayout {
        id: textRow
        readonly property var row: parent?.row ?? ({})
        function setPath(path) { Redesign.setConfigString(row.key, path); root.revision++ }

        Field {
            readonly property string display: { void(root.revision); return Redesign.getConfigText(textRow.row.key) }
            Layout.preferredWidth: VLCStyle.dp(textRow.row.kind === "path" ? 160 : 230, VLCStyle.scale)
            Accessible.name: textRow.row.t
            echoMode: textRow.row.kind === "password" ? TextInput.Password : TextInput.Normal
            placeholderText: textRow.row.placeholder ?? ""
            text: display
            onEditingFinished: if (text !== display) { Redesign.setConfigText(textRow.row.key, text); root.revision++ }
        }
        T.Label {
            visible: text !== ""
            text: textRow.row.suffix ?? ""
            color: theme.fg.secondary
            font.pixelSize: VLCStyle.fontSize_normal
        }
        Widgets.PanelButton {
            visible: textRow.row.kind === "path"
            text: qsTr("Browse")
            onClicked: {
                const folder = Redesign.browseDirectory(textRow.row.t, Redesign.getConfigString(textRow.row.key))
                if (folder !== "")
                    textRow.setPath(folder)
            }
        }
    } }
    Component { id: rangeControl; RowLayout {
        id: rangeRow
        readonly property var row: parent?.row ?? ({})
        readonly property real factor: row.factor ?? 1
        spacing: VLCStyle.dp(8, VLCStyle.scale)

        T.Label {
            text: Number(slider.value.toFixed(2)) + (rangeRow.row.suffix ?? "")
            color: theme.fg.secondary
            font.pixelSize: VLCStyle.fontSize_normal
        }
        Widgets.BarSlider {
            id: slider
            Layout.preferredWidth: VLCStyle.dp(160, VLCStyle.scale)
            Accessible.name: rangeRow.row.t
            from: rangeRow.row.from
            to: rangeRow.row.to
            stepSize: rangeRow.row.step
            value: { void(root.revision); return parseFloat(Redesign.getConfigText(rangeRow.row.key)) / rangeRow.factor }
            onMoved: {
                if (rangeRow.row.key === "sub-text-scale")
                    Redesign.setSubtitleScale(Math.round(value))
                else
                    Redesign.setConfigText(rangeRow.row.key, String(value * rangeRow.factor))
            }
        }
    } }
    Component { id: colorControl; RowLayout {
        id: colorRow
        readonly property var row: parent?.row ?? ({})
        readonly property string hex: { void(root.revision); return "#" + Redesign.getConfigInt(row.key).toString(16).padStart(6, "0").toUpperCase() }

        Field {
            Layout.preferredWidth: VLCStyle.dp(200, VLCStyle.scale)
            Accessible.name: colorRow.row.t
            validator: RegularExpressionValidator { regularExpression: /#[0-9a-fA-F]{6}/ }
            text: colorRow.hex
            onEditingFinished: { Redesign.setConfigInt(colorRow.row.key, parseInt(text.slice(1), 16)); root.revision++ }
        }
        Rectangle {
            Layout.preferredWidth: VLCStyle.dp(22, VLCStyle.scale)
            Layout.preferredHeight: VLCStyle.dp(22, VLCStyle.scale)
            radius: VLCStyle.dp(3, VLCStyle.scale)
            color: colorRow.hex
            border.color: theme.border
        }
    } }

    function controlFor(row) {
        switch (row.kind) {
        case "custom": return row.component
        case "choice":
        case "module": return choiceControl
        case "text":
        case "password":
        case "path": return textControl
        case "range": return rangeControl
        case "color": return colorControl
        default: return boolControl
        }
    }

    // CloseOnEscape is not enough: text fields consume the key
    Shortcut {
        sequence: "Escape"
        enabled: root.opened
        onActivated: root.close()
    }

    T.Overlay.modal: Rectangle { color: Qt.rgba(0, 0, 0, 0.6) }

    background: Rectangle {
        radius: VLCStyle.dialog_radius
        color: theme.bg.primary
        border.width: 1
        border.color: theme.border
    }

    contentItem: ColumnLayout {
        spacing: 0

        RowLayout {
            Layout.fillWidth: true
            Layout.margins: VLCStyle.dp(8, VLCStyle.scale)
            spacing: VLCStyle.dp(16, VLCStyle.scale)

            Widgets.TextFieldExt {
                id: searchField
                Layout.preferredWidth: VLCStyle.dp(164, VLCStyle.scale)
                focus: true
                placeholderText: qsTr("Search")
                font.pixelSize: VLCStyle.fontSize_normal
                Accessible.name: qsTr("Search settings")
            }
            T.Label {
                Layout.fillWidth: true
                text: root.query !== "" ? qsTr("Search results") : root.pages[root.selectedCategory].heading
                color: theme.fg.primary
                font.pixelSize: VLCStyle.fontSize_large
            }
            Widgets.IconToolButton {
                text: VLCIcons.close
                description: qsTr("Close")
                onClicked: root.close()
            }
        }

        RowLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: 0

            Rectangle {
                Layout.preferredWidth: VLCStyle.dp(180, VLCStyle.scale)
                Layout.fillHeight: true
                color: theme.bg.secondary
                bottomLeftRadius: VLCStyle.dialog_radius

                ListView {
                    id: categories
                    anchors.fill: parent
                    anchors.margins: VLCStyle.dp(8, VLCStyle.scale)
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds
                    model: root.pages

                    delegate: Column {
                        id: category
                        required property var modelData
                        required property int index
                        width: ListView.view.width

                        T.Label {
                            visible: category.index === 0 || root.pages[category.index - 1].section !== category.modelData.section
                            topPadding: VLCStyle.dp(category.index === 0 ? 2 : 10, VLCStyle.scale)
                            bottomPadding: VLCStyle.dp(4, VLCStyle.scale)
                            leftPadding: VLCStyle.dp(8, VLCStyle.scale)
                            text: category.modelData.section
                            color: theme.fg.secondary
                            font.pixelSize: VLCStyle.fontSize_small
                        }

                        T.AbstractButton {
                            id: entry
                            width: parent.width
                            height: VLCStyle.dp(30, VLCStyle.scale)
                            hoverEnabled: true
                            activeFocusOnTab: true
                            checked: root.query === "" && root.selectedCategory === category.index
                            Accessible.role: Accessible.PageTab
                            Accessible.name: category.modelData.title
                            onClicked: { searchField.clear(); root.selectCategory(category.index) }

                            background: Rectangle {
                                radius: VLCStyle.button_radius
                                color: Qt.alpha(theme.fg.primary, entry.checked ? 0.1 : entry.hovered ? 0.05 : 0.0)
                                border.width: entry.visualFocus ? 1 : 0
                                border.color: theme.visualFocus
                            }
                            contentItem: RowLayout {
                                spacing: VLCStyle.dp(10, VLCStyle.scale)
                                Image {
                                    Layout.leftMargin: VLCStyle.dp(8, VLCStyle.scale)
                                    Layout.preferredWidth: VLCStyle.dp(16, VLCStyle.scale)
                                    Layout.preferredHeight: VLCStyle.dp(16, VLCStyle.scale)
                                    sourceSize: Qt.size(width * 2, height * 2)
                                    readonly property color opaque: entry.checked ? theme.accent : Qt.tint(theme.bg.primary, theme.fg.secondary)
                                    source: SVGColorImage.colorize("qrc:///twotone/" + category.modelData.icon + ".svg")
                                                .color1(opaque).accent(opaque).uri()
                                }
                                T.Label {
                                    Layout.fillWidth: true
                                    text: category.modelData.title
                                    color: entry.checked ? theme.fg.primary : theme.fg.secondary
                                    font.pixelSize: VLCStyle.fontSize_normal
                                }
                            }
                        }
                    }
                }
            }

            ListView {
                id: rowsView
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.leftMargin: VLCStyle.dp(20, VLCStyle.scale)
                Layout.rightMargin: VLCStyle.dp(10, VLCStyle.scale)
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                // keep the rows alive: a half-typed value must survive scrolling
                cacheBuffer: 10000
                model: root.visibleRows
                T.ScrollBar.vertical: Widgets.ScrollBarExt { }

                delegate: RowLayout {
                    id: settingRow
                    required property var modelData
                    readonly property string title: modelData.t ?? ""
                    readonly property string help: modelData.help ?? (modelData.key ? Redesign.getConfigHelp(modelData.key) : "")

                    width: ListView.view.width - VLCStyle.dp(16, VLCStyle.scale)
                    height: Math.max(implicitHeight, VLCStyle.dp(modelData.h ? 40 : 34, VLCStyle.scale))
                    spacing: VLCStyle.dp(8, VLCStyle.scale)

                    T.Label {
                        Layout.maximumWidth: settingRow.width * 0.55
                        Layout.alignment: settingRow.modelData.h ? Qt.AlignBottom : Qt.AlignVCenter
                        Layout.bottomMargin: settingRow.modelData.h ? VLCStyle.dp(6, VLCStyle.scale) : 0
                        text: settingRow.modelData.h ?? settingRow.title
                        color: settingRow.modelData.h ? theme.fg.primary : theme.fg.secondary
                        font.pixelSize: VLCStyle.fontSize_normal
                        font.weight: settingRow.modelData.h ? Font.DemiBold : Font.Normal
                        wrapMode: Text.WordWrap
                    }
                    Widgets.IconLabel {
                        visible: settingRow.help !== ""
                        text: VLCIcons.info
                        color: Qt.alpha(theme.fg.secondary, infoHover.hovered ? 1.0 : 0.6)
                        font.pixelSize: VLCStyle.dp(14, VLCStyle.scale)
                        HoverHandler { id: infoHover }
                        Widgets.ToolTipExt {
                            visible: infoHover.hovered
                            width: Math.min(implicitWidth, VLCStyle.dp(340, VLCStyle.scale))
                            text: settingRow.help
                        }
                    }
                    Item { Layout.fillWidth: true }
                    Loader {
                        readonly property var row: settingRow.modelData // read by the controls
                        active: !settingRow.modelData.h
                        visible: active
                        sourceComponent: active ? root.controlFor(settingRow.modelData) : null
                    }
                }

                footer: Widgets.PanelButton {
                    readonly property bool available: root.query === "" && root.pages[root.selectedCategory].rows.some((r) => r.adv)
                    width: ListView.view.width - VLCStyle.dp(16, VLCStyle.scale)
                    height: visible ? VLCStyle.dp(34, VLCStyle.scale) : 0
                    visible: available
                    text: root.showAdvanced ? qsTr("Hide Advanced Options") : qsTr("Advanced Options")
                    onClicked: root.showAdvanced = !root.showAdvanced
                }
            }
        }
    }
}
