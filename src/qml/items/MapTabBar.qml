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

// Tab bar at the bottom of the moving map. The tabs open the pages used most in
// flight; "More" opens the drawer with everything else. It also keeps the map
// clear of the system navigation bar.
Rectangle {
    id: tabBar

    // Whether to show the tabs. Without them, the bar only covers the system
    // navigation bar.
    property bool showTabs: true

    color: Global.chromeColor
    implicitHeight: (tabBar.showTabs ? row.implicitHeight + 1 : 0) + SafeInsets.bottom

    // Line between the map and the tabs
    Rectangle {
        visible: tabBar.showTabs
        anchors { left: parent.left; right: parent.right; top: parent.top }
        height: 1
        color: Global.chromeLineColor
    }

    RowLayout {
        id: row

        visible: tabBar.showTabs
        anchors { left: parent.left; right: parent.right; top: parent.top; topMargin: 1 }
        anchors.leftMargin: SafeInsets.left
        anchors.rightMargin: SafeInsets.right
        spacing: 0

        Repeater {
            model: [
                {text: qsTr("Map"),     icon: "/icons/material/ic_map.svg",         page: ""},
                {text: qsTr("Route"),   icon: "/icons/material/ic_directions.svg",  page: "../pages/FlightRouteEditor.qml"},
                {text: qsTr("Nearby"),  icon: "/icons/material/ic_flight_land.svg", page: "../pages/Nearby.qml"},
                {text: qsTr("Weather"), icon: "/icons/material/ic_cloud_queue.svg", page: "../pages/Weather.qml"},
                {text: qsTr("More"),    icon: "/icons/material/ic_more_horiz.svg",  page: "more"}
            ]

            delegate: ToolButton {
                id: tab

                required property var modelData
                required property int index

                // The map is the page that the bar sits on
                readonly property bool current: tab.index === 0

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
                    const page = tab.modelData.page
                    if (page === "")
                        return
                    if (page === "more") {
                        Global.drawer.open()
                        return
                    }
                    Global.stackView.pop()
                    Global.stackView.push(page)
                }
            }
        }
    }
}
