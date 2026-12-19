/***************************************************************************
 *   Copyright (C) 2026 by the contributors to Enroute Flight Navigation   *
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

pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls.Material
import QtQuick.Layouts

import akaflieg_freiburg.enroute

// Tab bar at the bottom of the window. The tabs switch between the map and the
// pages used most in flight, without animation, and the bar stays in place;
// "More" lists everything else. It also keeps the content
// clear of the system navigation bar.
Rectangle {
    id: tabBar

    // Index of the highlighted tab: the map whenever it is the only page
    readonly property int currentTab: ((Global.stackView !== null) && (Global.stackView.depth > 1)) ? Global.currentTab : 0

    color: Global.chromeColor
    implicitHeight: row.implicitHeight + 1 + SafeInsets.bottom

    // Line between the content and the tabs
    Rectangle {
        anchors { left: parent.left; right: parent.right; top: parent.top }
        height: 1
        color: Global.chromeLineColor
    }

    RowLayout {
        id: row

        anchors { left: parent.left; right: parent.right; top: parent.top; topMargin: 1 }
        anchors.leftMargin: SafeInsets.left
        anchors.rightMargin: SafeInsets.right
        spacing: 0

        Repeater {
            model: [
                {text: qsTr("Map"),     icon: "/icons/material/ic_map.svg"},
                {text: qsTr("Route"),   icon: "/icons/material/ic_directions.svg"},
                {text: qsTr("Nearby"),  icon: "/icons/material/ic_flight_land.svg"},
                {text: qsTr("Weather"), icon: "/icons/material/ic_cloud_queue.svg"},
                {text: qsTr("More"),    icon: "/icons/material/ic_more_horiz.svg"}
            ]

            delegate: ToolButton {
                id: tab

                required property var modelData
                required property int index

                readonly property bool current: tab.index === tabBar.currentTab

                Layout.fillWidth: true
                Layout.preferredWidth: 1 // equal widths

                display: AbstractButton.TextUnderIcon
                text: tab.modelData.text
                icon.source: tab.modelData.icon
                icon.color: tab.current ? Global.chromeAccentColor : Global.chromeMutedTextColor
                icon.width: 22
                icon.height: 22
                font.pixelSize: 11
                font.capitalization: Font.MixedCase
                Material.foreground: tab.current ? Global.chromeAccentColor : Global.chromeMutedTextColor

                onClicked: {
                    PlatformAdaptor.vibrateBrief()
                    // Nothing to do on the page of the current tab itself
                    if (tab.current && (Global.stackView.currentItem === Global.tabPage))
                        return
                    Global.openTab(tab.index)
                }
            }
        }
    }
}
