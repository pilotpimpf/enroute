/***************************************************************************
 *   Copyright (C) 2026 by Stefan Kebekus                                  *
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

pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls.Material
import QtQuick.Layouts

import akaflieg_freiburg.enroute
import "../items"

// Page of the "More" tab: everything that is not on a tab of its own, in
// groups. It replaces the drawer of earlier versions. The pages opened from
// here slide in on top of it, without the tab bar; Back returns here.
Page {
    id: morePage

    title: qsTr("More")
    focus: true

    header: StandardHeader {}

    // Open a page on top of this one. Relative URLs are resolved against this
    // file, i.e. against the directory "pages".
    function openPage(url: string, properties: var) {
        PlatformAdaptor.vibrateBrief()
        Global.stackView.push(Qt.resolvedUrl(url), properties)
    }

    // Open an external web site, after the privacy warning unless the user
    // switched that off
    function openExternal(url: string, text: string) {
        PlatformAdaptor.vibrateBrief()
        if (GlobalSettings.alwaysOpenExternalWebsites) {
            Qt.openUrlExternally(url)
            return
        }
        Global.dialogLoader.active = false
        Global.dialogLoader.setSource("../dialogs/PrivacyWarning.qml",
                                      {
                                          openExternally: true,
                                          text: text,
                                          url: url
                                      })
        Global.dialogLoader.active = true
    }

    // Heading above a group
    component GroupLabel: Label {
        Layout.fillWidth: true
        Layout.topMargin: 1.2*morePage.font.pixelSize
        Layout.bottomMargin: 0.4*morePage.font.pixelSize
        leftPadding: 0.6*morePage.font.pixelSize

        font.pixelSize: 0.8*morePage.font.pixelSize
        font.weight: Font.DemiBold
        font.letterSpacing: 1
        font.capitalization: Font.AllUppercase
        color: Global.chromeMutedTextColor
    }

    // Rounded card that holds the entries of a group
    component Group: Rectangle {
        default property alias entries: groupColumn.data

        Layout.fillWidth: true
        implicitHeight: groupColumn.implicitHeight
        radius: 0.6*morePage.font.pixelSize
        color: Global.cardColor
        clip: true

        ColumnLayout {
            id: groupColumn

            anchors.left: parent.left
            anchors.right: parent.right
            spacing: 0
        }
    }

    // Entry of a group. "subtitle" is a second, muted line; "statusColor" an
    // optional dot at the right edge.
    component Entry: ItemDelegate {
        id: entry

        property string subtitle: ""
        property color statusColor: "transparent"

        Layout.fillWidth: true
        leftPadding: morePage.font.pixelSize
        rightPadding: 2.2*morePage.font.pixelSize

        text: (entry.subtitle === "") ? entry.title
                                      : entry.title + `<br><font color="${Global.chromeMutedTextColor}" size="2">` + entry.subtitle + "</font>"
        property string title: ""

        Rectangle {
            anchors.right: parent.right
            anchors.rightMargin: morePage.font.pixelSize
            anchors.verticalCenter: parent.verticalCenter
            width: 0.6*morePage.font.pixelSize
            height: width
            radius: width/2
            color: entry.statusColor
            visible: entry.statusColor.a > 0
        }

        // Line to the entry above
        Rectangle {
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.leftMargin: 3.5*morePage.font.pixelSize
            anchors.right: parent.right
            height: 1
            color: Global.dividerColor
            opacity: 0.12
            visible: entry.y > 0
        }
    }

    DecoratedScrollView {
        anchors.fill: parent
        contentWidth: availableWidth // Disable horizontal scrolling

        ColumnLayout {
            x: 0.75*morePage.font.pixelSize + SafeInsets.left
            width: morePage.width - 1.5*morePage.font.pixelSize - SafeInsets.left - SafeInsets.right
            spacing: 0

            GroupLabel { text: qsTr("Flight") }
            Group {
                Entry {
                    title: qsTr("Aircraft")
                    icon.source: "/icons/material/ic_airplanemode_active.svg"
                    onClicked: morePage.openPage("AircraftPage.qml", {})
                }
                Entry {
                    title: qsTr("Approach Charts")
                    icon.source: "/icons/material/ic_flight_land.svg"
                    visible: !VACLibrary.isEmpty
                    onClicked: morePage.openPage("VAC.qml", {})
                }
                Entry {
                    title: qsTr("Flight Log")
                    icon.source: "/icons/material/ic_flight_log.svg"
                    visible: GlobalSettings.flightLogEnabled
                    onClicked: morePage.openPage("FlightLogPage.qml", {})
                }
            }

            GroupLabel { text: qsTr("Library") }
            Group {
                Entry {
                    title: qsTr("Aircraft")
                    icon.source: "/icons/material/ic_airplanemode_active.svg"
                    onClicked: morePage.openPage("AircraftLibrary.qml", {})
                }
                Entry {
                    title: qsTr("Flight Routes")
                    icon.source: "/icons/material/ic_directions.svg"
                    onClicked: morePage.openPage("FlightRouteLibrary.qml", {})
                }
                Entry {
                    title: qsTr("Maps and Data")
                    subtitle: (Navigator.flightStatus === Navigator.Flight) ? qsTr("Item not available in flight")
                                                                             : (DataManager.mapsAndData.updateSize.isNull() ? "" : qsTr("Updates available"))
                    icon.source: "/icons/material/ic_map.svg"
                    enabled: Navigator.flightStatus !== Navigator.Flight
                    onClicked: morePage.openPage("DataManagerPage.qml", {})
                }
                Entry {
                    title: qsTr("Waypoints")
                    icon.source: "/icons/waypoints/WP.svg"
                    onClicked: morePage.openPage("WaypointLibraryPage.qml", {})
                }
            }

            GroupLabel { text: qsTr("Device") }
            Group {
                Entry {
                    title: qsTr("Settings")
                    icon.source: "/icons/material/ic_settings.svg"
                    onClicked: morePage.openPage("SettingsPage.qml", {})
                }
                Entry {
                    title: qsTr("SatNav Positioning")
                    subtitle: PositionProvider.receivingPositionInfo ? qsTr("Receiving position information.") : qsTr("Not receiving position information.")
                    statusColor: PositionProvider.receivingPositionInfo ? "#3fb950" : "#e5534b"
                    icon.source: "/icons/material/ic_satellite.svg"
                    onClicked: morePage.openPage("Positioning.qml", {})
                }
                Entry {
                    title: qsTr("Traffic Receiver")
                    subtitle: TrafficDataProvider.receivingHeartbeat ? qsTr("Receiving heartbeat.") : qsTr("Not receiving heartbeat.")
                    statusColor: {
                        if (!TrafficDataProvider.receivingHeartbeat)
                            return "#e5534b"
                        if (TrafficDataProvider.currentSourceIsInternetService)
                            return "#d6b63a"
                        return "#3fb950"
                    }
                    icon.source: "/icons/material/ic_airplanemode_active.svg"
                    onClicked: morePage.openPage("TrafficReceiver.qml", {})
                }
                Entry {
                    title: qsTr("Device Sensors")
                    icon.source: "/icons/material/ic_speed.svg"
                    onClicked: morePage.openPage("PressureAltitude.qml", {})
                }
            }

            GroupLabel { text: qsTr("Manual") }
            Group {
                Entry {
                    title: qsTr("Read manual")
                    icon.source: "/icons/material/ic_book.svg"
                    visible: Global.isAndroidOrIos
                    onClicked: morePage.openPage("Manual.qml", {"fileName": "index.html"})
                }
                Entry {
                    title: qsTr("Open in browser")
                    icon.source: "/icons/material/ic_open_in_browser.svg"
                    onClicked: morePage.openExternal("https://akaflieg-freiburg.github.io/enrouteManual",
                                                     qsTr("In order to show the manual, <strong>Enroute Flight Navigation</strong> will ask your system to open an external web site hosted by GitHub."))
                }
                Entry {
                    title: qsTr("Download as ebook")
                    icon.source: "/icons/material/ic_file_download.svg"
                    onClicked: morePage.openExternal("https://akaflieg-freiburg.github.io/enrouteManual/manual.epub",
                                                     qsTr("In order to download the manual, <strong>Enroute Flight Navigation</strong> will ask your system to open an external web site hosted by GitHub."))
                }
                Entry {
                    title: qsTr("Download as PDF")
                    icon.source: "/icons/material/ic_file_download.svg"
                    onClicked: morePage.openExternal("https://akaflieg-freiburg.github.io/enrouteManual/manual.pdf",
                                                     qsTr("In order to download the manual, <strong>Enroute Flight Navigation</strong> will ask your system to open an external web site hosted by GitHub."))
                }
            }

            GroupLabel { text: qsTr("Information") }
            Group {
                Entry {
                    title: qsTr("About Enroute Flight Navigation")
                    subtitle: "v" + PlatformAdaptor.versionNameForDisplay()
                    icon.source: "/icons/material/ic_info_outline.svg"
                    onClicked: morePage.openPage("InfoPage.qml", {})
                }
                Entry {
                    title: qsTr("Map Data Copyright Information")
                    icon.source: "/icons/material/ic_map.svg"
                    onClicked: {
                        PlatformAdaptor.vibrateBrief()
                        Global.dialogLoader.active = false
                        Global.dialogLoader.setSource("../dialogs/LongTextDialog.qml", {title: qsTr("Map Data Copyright Information"),
                                                          text: GeoMapProvider.copyrightNotice,
                                                          standardButtons: Dialog.Ok})
                        Global.dialogLoader.active = true
                    }
                }
                Entry {
                    title: qsTr("Privacy Policy")
                    icon.source: "/icons/material/ic_vpn_key.svg"
                    onClicked: morePage.openPage("PrivacyPage.qml", {})
                }
                Entry {
                    title: qsTr("Participate")
                    icon.source: "/icons/nav_participate.svg"
                    onClicked: morePage.openPage("ParticipatePage.qml", {})
                }
                Entry {
                    title: qsTr("Donate")
                    icon.source: "/icons/material/ic_attach_money.svg"
                    onClicked: {
                        if (Global.isIos) {
                            Qt.openUrlExternally("https://akaflieg-freiburg.github.io/enrouteManual/forward.html#donate")
                            return
                        }
                        morePage.openPage("DonatePage.qml", {})
                    }
                }
                Entry {
                    title: qsTr("Bug Report")
                    icon.source: "/icons/material/ic_bug_report.svg"
                    onClicked: morePage.openPage("BugReportPage.qml", {})
                }
            }

            Group {
                Layout.topMargin: 1.2*morePage.font.pixelSize
                visible: (Qt.platform.os !== "ios") && (Qt.platform.os !== "osx")

                Entry {
                    title: qsTr("Exit")
                    icon.source: "/icons/material/ic_exit_to_app.svg"
                    onClicked: {
                        PlatformAdaptor.vibrateBrief()
                        Global.exitRequested()
                    }
                }
            }

            Item { Layout.preferredHeight: 1.2*morePage.font.pixelSize }
        }
    }
}
