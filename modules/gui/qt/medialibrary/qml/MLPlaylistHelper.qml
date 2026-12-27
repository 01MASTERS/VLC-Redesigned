/*****************************************************************************
 * Copyright (C) 2026 VLC authors and VideoLAN
 *
 * This program is free software; you can redistribute it and/or modify
 * it under the terms of the GNU General Public License as published by
 * the Free Software Foundation; either version 2 of the License, or
 * ( at your option ) any later version.
 *****************************************************************************/
import QtQuick
import VLC.MediaLibrary

QtObject {
    readonly property MLPlaylistListModel model: MLPlaylistListModel {
        id: plObj
        ml: MediaLib
    }
    function createPlaylist(name, items) { plObj.create(name, items) }
    function playId(itemId) { MediaLib.addAndPlay(itemId) }
}
