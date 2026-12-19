/***************************************************************************
 *   Copyright (C) 2023-2026 by Stefan Kebekus                             *
 *   stefan.kebekus@gmail.com                                              *
 *                                                                         *
 *   This program is free software; you can redistribute it and/or modify  *
 *   it under the terms of the GNU General Public License as published by  *
 *   the Free Software Foundation; either version 3 of the License, or     *
 *   (at your option) any later version.                                   *
 *                                                                         *
 *   This program is distributed in the hope that it will be useful,       *
 *   but WITHOUT ANY WARRANTY; without even the implied warranty of        *
 *   MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the         *
 *   GNU General Public License for more details.                          *
 *                                                                         *
 *   You should have received a copy of the GNU General Public License     *
 *   along with this program; if not, write to the                         *
 *   Free Software Foundation, Inc.,                                       *
 *   59 Temple Place - Suite 330, Boston, MA  02111-1307, USA.             *
 ***************************************************************************/

import QtQuick.Controls.Material

import akaflieg_freiburg.enroute


// Button on the moving map: a dark, slightly see-through square with rounded
// corners, like the instrument bar and the tab bar
RoundButton {
    // A square of 2.4em. Layouts size their items by the implicit size, so
    // that is what is set here. Only the side insets of the Material style
    // remain: buttons in a column sit close together, the column sets the gap.
    topInset: 0
    bottomInset: 0
    padding: 0
    implicitHeight: 2.4*font.pixelSize
    implicitWidth: 2.4*font.pixelSize + leftInset + rightInset

    radius: 0.6*font.pixelSize

    icon.height: 1.6*font.pixelSize
    icon.width: 1.6*font.pixelSize
    icon.color: Global.chromeTextColor

    Material.background: Global.chromeTranslucentColor
    Material.elevation: 2
}
