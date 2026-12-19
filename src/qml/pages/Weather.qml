/***************************************************************************
 *   Copyright (C) 2019-2026 by Stefan Kebekus                             *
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
import QtQuick.Templates as T
import QtQuick.Layouts

import akaflieg_freiburg.enroute
import "../items"

//pragma ComponentBehavior: Bound

Page {
    id: page
    title: qsTr("Weather")
    focus: true

    // Receives active focus when the page becomes current (see main.qml), so the
    // station list responds to Return/Enter and Home/End navigation.
    property Item defaultFocusItem: stationList

    Component.onCompleted: WeatherDataProvider.requestUpdate()


    header: PageHeader {

        height: 60 + SafeInsets.top
        leftPadding: SafeInsets.left
        rightPadding: SafeInsets.right
        topPadding: SafeInsets.top

        ToolButton {
            id: backButton

            // A page opened by a tab has no back button: the tab bar switches back
            visible: Global.stackView.currentItem !== Global.tabPage

            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter

            icon.source: "/icons/material/ic_arrow_back.svg"

            onClicked: {
                PlatformAdaptor.vibrateBrief()
                Global.stackView.pop()
            }
        }

        Label {
            id: lbl

            anchors.verticalCenter: parent.verticalCenter

            anchors.left: parent.left
            anchors.leftMargin: backButton.visible ? 72 : 16
            anchors.right: parent.right

            text: (Global.stackView.currentItem as T.Page).title
            elide: Label.ElideRight
            font.pixelSize: 20
            verticalAlignment: Qt.AlignVCenter
        }
    }

    Component {
            id: stationDelegate

            Item {
                id: stationItem
                required property var model
                width: stationList.width
                height: card.height + 0.5*page.font.pixelSize

                // Flight category of the METAR: 0 VFR, 1 MVFR, 2 IFR, 3 LIFR, 4 unknown
                readonly property int category: model.modelData.metar.isValid ? model.modelData.metar.flightCategory : 4
                readonly property string categoryText: ["VFR", "MVFR", "IFR", "LIFR", ""][category]
                readonly property color categoryColor: ["#3fb950", "#d6b63a", "#e5534b", "#c75fd8", "transparent"][category]

                // Emitted on click and when DecoratedListView turns a Return/Enter
                // key press into a click on the highlighted station.
                signal clicked()

                onClicked: {
                    PlatformAdaptor.vibrateBrief()
                    dlgLoader.setSource("../dialogs/MetarTafDialog.qml",
                                        {"weatherStation": model.modelData})
                    var dialog = dlgLoader.item as T.Popup
                    dialog.open()
                }

                // The station as a card, with a strip and a badge in the color
                // of its flight category
                Rectangle {
                    id: card

                    x: 0.75*page.font.pixelSize
                    y: 0.25*page.font.pixelSize
                    width: parent.width - 2*x
                    height: idel.height
                    radius: 0.6*page.font.pixelSize
                    color: Global.cardColor
                    clip: true

                    Rectangle {
                        anchors { left: parent.left; top: parent.top; bottom: parent.bottom }
                        width: 5
                        color: stationItem.categoryColor
                    }

                    Label {
                        anchors { right: parent.right; top: parent.top; margins: 0.6*page.font.pixelSize }
                        visible: stationItem.categoryText !== ""
                        text: stationItem.categoryText
                        font.pixelSize: 0.8*page.font.pixelSize
                        font.weight: Font.Bold
                        color: "white"
                        leftPadding: 0.4*page.font.pixelSize
                        rightPadding: 0.4*page.font.pixelSize
                        topPadding: 0.1*page.font.pixelSize
                        bottomPadding: 0.1*page.font.pixelSize
                        background: Rectangle {
                            radius: 0.3*page.font.pixelSize
                            color: stationItem.categoryColor
                        }
                    }
                }

                WordWrappingItemDelegate {
                    x: card.x
                    y: card.y
                    leftPadding: 16
                    rightPadding: 5*page.font.pixelSize // room for the category badge

                    id: idel
                    text: {
                        var result = stationItem.model.modelData.waypoint.twoLineTitle

                        var wayTo = Navigator.aircraft.describeWay(PositionProvider.positionInfo.coordinate(), stationItem.model.modelData.waypoint.coordinate)
                        if (wayTo !== "")
                            result = result + "<br>" + wayTo

                        if (stationItem.model.modelData.metar.isValid)
                            result = result + "<br>" + stationItem.model.modelData.metar.summary(Navigator.aircraft, Clock.time)

                        return result
                    }
                    icon.source: stationItem.model.modelData.waypoint.icon
                    icon.color: "transparent"

                    width: card.width

                    onClicked: stationItem.clicked()
                }
            }
        }

    ObserverList {
        id: obsList
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.leftMargin: SafeInsets.left
        anchors.rightMargin: SafeInsets.right

        FilterField {
            id: stationFilter

            // Return opens the top hit.
            listView: stationList

            Layout.fillWidth: true
            Layout.leftMargin: font.pixelSize/2.0
            Layout.rightMargin: font.pixelSize/2.0
        }

        DecoratedListView {
            id: stationList

            Layout.fillWidth: true
            Layout.fillHeight: true

            clip: true

            model: Array.from(obsList.observers) // qmllint disable unresolved-type
                        .filter((observer) => Librarian.matches(
                                    observer.waypoint.name + " " + observer.waypoint.ICAOCode,
                                    stationFilter.filter))
            delegate: stationDelegate

            Rectangle {  // No data label
                anchors.fill: parent
                color: Global.pageBackgroundColor
                visible: stationList.count === 0

                Label {
                    anchors.fill: parent

                    leftPadding: font.pixelSize
                    rightPadding: font.pixelSize
                    topPadding: 2*font.pixelSize

                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                    textFormat: Text.StyledText
                    wrapMode: Text.Wrap
                    text: (stationFilter.filter === "")
                          ? qsTr("<h3>Sorry!</h3><p>No METAR/TAF data available. Updates will be requested automatically.</p>")
                          : qsTr("<h3>Sorry!</h3><p>No weather stations match your filter.</p>")
                }
            }

            // Refresh METAR/TAF data on overscroll
            property int refreshFlick: 0
            onFlickStarted: {
                refreshFlick = atYBeginning
            }

            onFlickEnded: {
                if ( atYBeginning && refreshFlick ) {
                    PlatformAdaptor.vibrateBrief()
                    WeatherDataProvider.requestUpdate()
                }
            }

            Connections {
                target: WeatherDataProvider
                function onError (message) {
                    dlgLoader.active = false
                    dlgLoader.setSource("../dialogs/LongTextDialog.qml",
                                        {
                                            standardButtons: Dialog.Ok,
                                            text: qsTr("<p>Failed to update the list of weather stations.</p><p>Reason: %1.</p>").arg(message),
                                            title: qsTr("Update Error")
                                        })
                    dlgLoader.active = true
                }
            }

        }
    }

    footer: Footer {
        visible: (sunLabel.text !== "") || (qnhLabel.text !== "")

        GridLayout {
            anchors.fill: parent
            columns: 2

            Icon {
                visible: qnhLabel.text !== ""
                source: "/icons/material/ic_speed.svg"
            }
            Label {
                id: qnhLabel
                visible: qnhLabel.text !== ""
                Layout.fillWidth: true
                text: {
                    var txt = WeatherDataProvider.QNHInfo
                    if (txt !== "")
                        txt = "QNH: " + txt
                    return txt
                }
            }

            Icon {
                visible: sunLabel.text !== ""
                source: "/icons/material/ic_wb_sunny.svg"
            }
            Label {
                id: sunLabel
                visible: sunLabel.text !== ""
                Layout.fillWidth: true
                text: WeatherDataProvider.sunInfo
            }

            Icon {
                visible: WeatherDataProvider.downloading
                source: "/icons/material/ic_refresh.svg"
            }
            Label {
                visible: WeatherDataProvider.downloading
                Layout.fillWidth: true
                text: qsTr("Downloading data...")
            }
        }
    }

    Loader {
        id: dlgLoader
        onLoaded: (item as T.Popup).open()
    }
} // Page
