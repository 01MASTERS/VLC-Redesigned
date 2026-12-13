/*****************************************************************************
 * Copyright (C) 2020 VLC authors and VideoLAN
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
import QtQml.Models
import QtQml
import QtQuick.Templates as T
import QtQuick.Layouts

import VLC.MainInterface
import VLC.Widgets as Widgets
import VLC.Util
import VLC.Style
import VLC.Network
import VLC.Playlist

Widgets.PageLoader {
    id: root

    pageModel: [{
            displayText: qsTr("Streams"),
            default: true,
            name: "streams",
            component: streamPlaylistsComponent
        }, {
            displayText: qsTr("Services"),
            name: "services",
            url: "qrc:///qt/qml/VLC/Network/ServicesHomeDisplay.qml"
        }, {
            displayText: qsTr("URL"),
            name: "url",
            url: "qrc:///qt/qml/VLC/Network/DiscoverUrlDisplay.qml"
        }
    ]

    property int displayMarginBeginning: 0
    property int displayMarginEnd: 0

    property bool enableBeginningFade: true
    property bool enableEndFade: true

    Accessible.role: Accessible.Client
    Accessible.name: qsTr("Discover view")

    onCurrentItemChanged: {
        if (currentItem) {
            if (currentItem.displayMarginBeginning !== undefined)
                currentItem.displayMarginBeginning = Qt.binding(() => { return root.displayMarginBeginning })

            if (currentItem.displayMarginEnd !== undefined)
                currentItem.displayMarginEnd = Qt.binding(() => { return root.displayMarginEnd })

            if (currentItem.enableBeginningFade !== undefined)
                currentItem.enableBeginningFade = Qt.binding(() => { return root.enableBeginningFade })

            if (currentItem.enableEndFade !== undefined)
                currentItem.enableEndFade = Qt.binding(() => { return root.enableEndFade })
        }
    }

    function loadIndex(index) {
        const pageName = root.pageModel[index].name
        if (root.isDefaulLoadedForPath([pageName]))
            return
        History.push([...root.pagePrefix, pageName])
    }

    Component {
        id: streamPlaylistsComponent

        Widgets.PageExt {
            id: streamsPage
            title: qsTr("Network Streams")
            hasGridListMode: false

            readonly property ColorContext colorContext: ColorContext {
                id: sTheme
                colorSet: ColorContext.View
            }

            property int streamsRev: 0
            Connections {
                target: Redesign
                function onStreamPlaylistsChanged() { streamsPage.streamsRev += 1 }
            }

            contentItem: ColumnLayout {
                anchors.fill: parent
                anchors.margins: VLCStyle.margin_large
                spacing: VLCStyle.dp(14, VLCStyle.scale)

                RowLayout {
                    Layout.fillWidth: true
                    spacing: VLCStyle.dp(10, VLCStyle.scale)

                    T.Label {
                        Layout.fillWidth: true
                        text: qsTr("Saved Stream Playlists & Live Channels")
                        color: sTheme.fg.primary
                        font.pixelSize: VLCStyle.fontSize_xlarge
                        font.weight: Font.DemiBold
                    }

                    T.Button {
                        padding: 0
                        leftPadding: VLCStyle.dp(14, VLCStyle.scale)
                        rightPadding: VLCStyle.dp(14, VLCStyle.scale)
                        implicitWidth: implicitContentWidth + leftPadding + rightPadding
                        implicitHeight: VLCStyle.dp(34, VLCStyle.scale)
                        background: Rectangle { radius: VLCStyle.button_radius; color: sTheme.accent }
                        contentItem: T.Label {
                            text: qsTr("+ Add Network Stream")
                            color: "#FFFFFF"
                            font.weight: Font.DemiBold
                            horizontalAlignment: Text.AlignHCenter
                            verticalAlignment: Text.AlignVCenter
                        }
                        onClicked: Redesign.openNetworkStreamDialog()
                    }
                }

                ListView {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    clip: true
                    spacing: VLCStyle.dp(8, VLCStyle.scale)
                    model: { void(streamsPage.streamsRev); return Redesign.savedStreamPlaylists() }

                    delegate: Rectangle {
                        required property var modelData
                        required property int index
                        width: parent ? parent.width : 0
                        height: VLCStyle.dp(60, VLCStyle.scale)
                        radius: VLCStyle.card_radius
                        color: sTheme.palette.isDark ? "#18181B" : "#EFEFF2"
                        border.width: 1
                        border.color: sTheme.palette.isDark ? Qt.rgba(1, 1, 1, 0.08) : Qt.rgba(0, 0, 0, 0.08)

                        RowLayout {
                            anchors.fill: parent
                            anchors.margins: VLCStyle.dp(12, VLCStyle.scale)
                            spacing: VLCStyle.dp(12, VLCStyle.scale)

                            Image {
                                Layout.preferredWidth: VLCStyle.dp(24, VLCStyle.scale)
                                Layout.preferredHeight: VLCStyle.dp(24, VLCStyle.scale)
                                sourceSize: Qt.size(VLCStyle.dp(48, VLCStyle.scale), VLCStyle.dp(48, VLCStyle.scale))
                                source: SVGColorImage.colorize("qrc:///twotone/open_network.svg")
                                            .color1(sTheme.fg.primary)
                                            .accent(sTheme.accent)
                                            .uri()
                            }

                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 2
                                T.Label {
                                    Layout.fillWidth: true
                                    text: modelData.name || qsTr("Stream Playlist")
                                    color: sTheme.fg.primary
                                    font.pixelSize: VLCStyle.fontSize_normal
                                    font.weight: Font.DemiBold
                                    elide: Text.ElideRight
                                }
                                T.Label {
                                    Layout.fillWidth: true
                                    text: (modelData.urls && modelData.urls.length > 0) ? modelData.urls[0] : qsTr("Empty stream list")
                                    color: sTheme.fg.secondary
                                    font.pixelSize: VLCStyle.fontSize_small
                                    elide: Text.ElideRight
                                }
                            }

                            T.Button {
                                enabled: modelData.urls && modelData.urls.length > 0
                                padding: 0
                                leftPadding: VLCStyle.dp(12, VLCStyle.scale)
                                rightPadding: VLCStyle.dp(12, VLCStyle.scale)
                                implicitWidth: Math.max(VLCStyle.dp(64, VLCStyle.scale), implicitContentWidth + leftPadding + rightPadding)
                                implicitHeight: VLCStyle.dp(30, VLCStyle.scale)
                                background: Rectangle { radius: VLCStyle.button_radius; color: parent.enabled ? sTheme.accent : Qt.rgba(1, 1, 1, 0.1) }
                                contentItem: T.Label { text: qsTr("Play"); color: "#FFFFFF"; font.weight: Font.DemiBold; horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter }
                                onClicked: MainPlaylistController.append(modelData.urls, true)
                            }

                            Widgets.ButtonExt {
                                implicitHeight: VLCStyle.dp(30, VLCStyle.scale)
                                text: qsTr("Remove")
                                onClicked: Redesign.removeStreamPlaylist(index)
                            }
                        }
                    }

                    T.Label {
                        anchors.centerIn: parent
                        visible: parent.count === 0
                        text: qsTr("No saved stream playlists yet. Click \"+ Add Network Stream\" to save IPTV, radio, or live streams.")
                        color: sTheme.fg.secondary
                        font.pixelSize: VLCStyle.fontSize_normal
                        wrapMode: Text.WordWrap
                        width: Math.min(parent.width * 0.7, 460)
                        horizontalAlignment: Text.AlignHCenter
                    }
                }
            }
        }
    }
}
