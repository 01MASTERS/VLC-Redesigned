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
import VLC.Player

QtObject {
    readonly property MLBookmarkModel model: MLBookmarkModel {
        id: bmObj
        player: Player
        ml: MediaLib
    }
    function add() { bmObj.add() }
    function clear() { bmObj.clear() }
    function selectRow(row) { bmObj.selectRow(row) }
    function removeAt(row) { bmObj.removeAt(row) }
    function renameAt(row, name) { bmObj.renameAt(row, name) }
}
