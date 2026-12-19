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

import QtCore
import QtQuick
import QtQuick.Controls.Material
import QtQuick.Layouts

import akaflieg_freiburg.enroute

// Instrument bar at the top of the moving map: six data fields that the user
// can choose by tapping them, and below them the next waypoint of the route,
// the destination and notes on the route. Replaces the navigation bar at the
// bottom and the remaining-route bar at the top of the map.
Rectangle {
    id: bar

    // Space at the top to keep free, for the status bar
    property real topInset: SafeInsets.top

    // Remaining route info shown in this item
    readonly property var rri: Navigator.remainingRouteInfo
    readonly property bool onRoute: bar.rri.status === RemainingRouteInfo.OnRoute

    // Colors of the bar. It is dark in day and night mode alike, so that the
    // numbers stand out against the map.
    readonly property color barColor: Global.chromeColor
    readonly property color lineColor: Global.chromeLineColor
    readonly property color labelColor: Global.chromeMutedTextColor
    readonly property color valueColor: Global.chromeTextColor
    readonly property color routeColor: "#e05ad0"
    // Fields are tiles, a little lighter than the bar, with labels brighter than
    // the muted text elsewhere, so they read at a glance
    readonly property color tileColor: "#272d37"
    readonly property color tileLabelColor: "#b8c0cc"

    readonly property real fontSize: dummy.font.pixelSize

    // Fields that can be shown, and how. "route" marks values that belong to the
    // route; they are shown in the route color.
    readonly property var fieldDefinitions: ({
        "GS":   {label: "GS",       name: qsTr("Ground speed"),                  route: false},
        "ALT":  {label: "ALT",      name: qsTr("True altitude above sea level"), route: false},
        "AGL":  {label: "AGL",      name: qsTr("True altitude above ground"),    route: false},
        "FL":   {label: "P.ALT",    name: qsTr("Flight level"),                  route: false},
        "TRK":  {label: "TRK",      name: qsTr("True track"),                    route: false},
        "DTK":  {label: "DTK",      name: qsTr("True course to next waypoint"),  route: true},
        "DIS":  {label: "DIS",      name: qsTr("Distance to next waypoint"),     route: true},
        "ETE":  {label: "ETE",      name: qsTr("Time to next waypoint"),         route: true},
        "ETA":  {label: "ETA",      name: qsTr("Arrival at next waypoint (UTC)"), route: true},
        "DDIS": {label: "DEST DIS", name: qsTr("Distance to destination"),       route: true},
        "DETE": {label: "DEST ETE", name: qsTr("Time to destination"),           route: true},
        "DETA": {label: "DEST ETA", name: qsTr("Arrival at destination (UTC)"),  route: true},
        "UTC":  {label: "UTC",      name: qsTr("Time (UTC)"),                    route: false}
    })
    readonly property var fieldOrder: ["GS", "ALT", "AGL", "FL", "TRK", "DTK", "DIS", "ETE", "ETA", "DDIS", "DETE", "DETA", "UTC"]

    // The fields shown, as a comma-separated list of keys of fieldDefinitions
    property string fields: "GS,ALT,TRK,DTK,DIS,ETE"
    Settings {
        category: "InstrumentBar"
        property alias fields: bar.fields
    }
    readonly property var fieldList: {
        const list = bar.fields.split(",").filter(f => f in bar.fieldDefinitions)
        const defaults = ["GS", "ALT", "TRK", "DTK", "DIS", "ETE"]
        while (list.length < 6)
            list.push(defaults[list.length])
        return list.slice(0, 6)
    }

    // Splits a string such as "112 kt" into the number and the unit, so that
    // the unit can be shown smaller
    function splitUnit(text: string) : var {
        const i = text.lastIndexOf(" ")
        if ((i <= 0) || !/[0-9]/.test(text.charAt(0)))
            return {value: text, unit: ""}
        return {value: text.substring(0, i), unit: text.substring(i+1)}
    }

    // Text of a field. Reads all the data it depends on, so that a binding to
    // it updates when the data changes.
    function fieldText(key: string) : string {
        const info = PositionProvider.positionInfo
        const ac = Navigator.aircraft
        switch (key) {
        case "GS":
            return ac.horizontalSpeedToString(info.groundSpeed())
        case "ALT":
            return ac.verticalDistanceToString(info.trueAltitudeAMSL())
        case "AGL":
            return ac.verticalDistanceToString(info.trueAltitudeAGL())
        case "FL": {
            const palt = PositionProvider.pressureAltitude
            if (!palt.isFinite() || palt.isNegative())
                return "-"
            return "FL" + ("000" + Math.round(palt.toFeet()/100.0)).slice(-3)
        }
        case "TRK": {
            const tt = info.trueTrack()
            return tt.isFinite() ? Math.round(tt.toDEG()) + "°" : "-"
        }
        case "DTK": {
            const tc = bar.rri.nextWP_TC
            return (bar.onRoute && tc.isFinite()) ? Math.round(tc.toDEG()) + "°" : "-"
        }
        case "DIS":
            return bar.onRoute ? ac.horizontalDistanceToString(bar.rri.nextWP_DIST) : "-"
        case "ETE":
            return bar.onRoute ? bar.rri.nextWP_ETE.toHoursAndMinutes() : "-"
        case "ETA":
            return bar.onRoute ? bar.rri.nextWP_ETAAsUTCString : "-"
        case "DDIS":
            return (bar.onRoute && bar.rri.finalWP.isValid) ? ac.horizontalDistanceToString(bar.rri.finalWP_DIST) : "-"
        case "DETE":
            return (bar.onRoute && bar.rri.finalWP.isValid) ? bar.rri.finalWP_ETE.toHoursAndMinutes() : "-"
        case "DETA":
            return (bar.onRoute && bar.rri.finalWP.isValid) ? bar.rri.finalWP_ETAAsUTCString : "-"
        case "UTC":
            return Clock.timeAsUTCString
        }
        return "-"
    }

    // Note shown below the fields when there is no next waypoint to show
    readonly property string routeNote: {
        switch (bar.rri.status) {
        case RemainingRouteInfo.PositionUnknown:
            return qsTr("Position unknown.")
        case RemainingRouteInfo.OffRoute:
            return qsTr("More than %1 off route.").arg(Navigator.aircraft.horizontalDistanceToString(staticLeg.nearThreshold))
        case RemainingRouteInfo.NearDestination:
            return qsTr("Near destination.")
        }
        return bar.rri.note
    }
    property leg staticLeg

    color: bar.barColor
    implicitHeight: col.implicitHeight + bar.topInset

    // Dummy control, used to glean the font size
    Control {
        id: dummy
        visible: false
    }

    ColumnLayout {
        id: col

        anchors.fill: parent
        // Slightly into the inset: the status bar icons do not fill it
        anchors.topMargin: Math.max(0, bar.topInset - 0.4*bar.fontSize)
        anchors.leftMargin: SafeInsets.left
        anchors.rightMargin: SafeInsets.right
        spacing: 0

        NotificationArea {
            Layout.fillWidth: true
            Layout.maximumWidth: 40*bar.fontSize
            Layout.alignment: Qt.AlignHCenter
            Layout.topMargin: visible ? 0.2*bar.fontSize : 0
            Layout.bottomMargin: visible ? 0.2*bar.fontSize : 0
        }

        GridLayout {
            id: grid

            Layout.fillWidth: true
            Layout.leftMargin: 0.35*bar.fontSize
            Layout.rightMargin: 0.35*bar.fontSize
            Layout.topMargin: 0.1*bar.fontSize
            // The line below has its own leading above the text: a small margin
            // here gives it equal space above and below
            Layout.bottomMargin: (bar.onRoute || (bar.routeNote !== "")) ? 0 : 0.3*bar.fontSize

            // One row of six fields where there is room, otherwise two rows of three
            columns: (bar.width > 36*bar.fontSize) ? 6 : 3
            rowSpacing: 0.3*bar.fontSize
            columnSpacing: 0.3*bar.fontSize

            Repeater {
                model: bar.fieldList

                delegate: Rectangle {
                    id: field

                    required property string modelData
                    required property int index

                    readonly property var definition: bar.fieldDefinitions[field.modelData]
                    readonly property var parts: bar.splitUnit(bar.fieldText(field.modelData))

                    Layout.fillWidth: true
                    Layout.preferredWidth: 1 // equal widths
                    implicitHeight: fieldColumn.implicitHeight + 0.6*bar.fontSize

                    radius: 0.5*bar.fontSize
                    color: fieldTap.pressed ? Qt.lighter(bar.tileColor, 1.3) : bar.tileColor

                    // Route fields are marked by a thin magenta line at the top
                    Rectangle {
                        visible: field.definition.route
                        anchors { top: parent.top; horizontalCenter: parent.horizontalCenter }
                        width: 0.5*parent.width
                        height: 2
                        radius: 1
                        color: bar.routeColor
                    }

                    Column {
                        id: fieldColumn

                        anchors.centerIn: parent
                        spacing: 0

                        Label {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: field.definition.label
                            color: bar.tileLabelColor
                            font.pixelSize: 0.85*bar.fontSize
                            font.weight: Font.Bold
                            font.letterSpacing: 1
                        }
                        Row {
                            anchors.horizontalCenter: parent.horizontalCenter
                            spacing: 0.2*bar.fontSize

                            Label {
                                id: valueLabel
                                text: field.parts.value
                                color: field.definition.route ? bar.routeColor : bar.valueColor
                                font.pixelSize: 1.45*bar.fontSize
                                font.weight: Font.Bold
                                // Digits of equal width, so that the numbers do not jitter
                                font.features: { "tnum": 1 }
                            }
                            Label {
                                anchors.baseline: valueLabel.baseline
                                visible: text !== ""
                                text: field.parts.unit
                                color: bar.tileLabelColor
                                font.pixelSize: 0.8*bar.fontSize
                                font.weight: Font.Medium
                            }
                        }
                    }

                    TapHandler {
                        id: fieldTap

                        onTapped: {
                            PlatformAdaptor.vibrateBrief()
                            fieldMenu.fieldIndex = field.index
                            fieldMenu.popup(field, 0, field.height)
                        }
                    }
                }
            }
        }

        // Next waypoint and destination, or a note on the route
        RowLayout {
            Layout.fillWidth: true
            Layout.leftMargin: 0.6*bar.fontSize
            Layout.rightMargin: 0.6*bar.fontSize
            // The text has more leading above than below: pull it up a bit, so
            // that it sits halfway between the fields and the map
            Layout.topMargin: -0.15*bar.fontSize
            Layout.bottomMargin: 0.15*bar.fontSize

            visible: bar.onRoute

            Label {
                Layout.fillWidth: true
                elide: Text.ElideRight
                text: "<font color='%1'>→</font> %2".arg(bar.routeColor).arg(bar.rri.nextWP.shortName)
                textFormat: Text.StyledText
                color: bar.valueColor
                font.weight: Font.DemiBold
            }
            Label {
                visible: bar.rri.finalWP.isValid
                elide: Text.ElideLeft
                Layout.maximumWidth: 0.6*bar.width
                text: qsTr("Destination %1 · %2 · %3")
                    .arg(bar.rri.finalWP.shortName)
                    .arg(Navigator.aircraft.horizontalDistanceToString(bar.rri.finalWP_DIST))
                    .arg(bar.rri.finalWP_ETE.toHoursAndMinutes())
                color: bar.tileLabelColor
                font.pixelSize: 0.85*bar.fontSize
            }
        }

        Label {
            Layout.fillWidth: true
            Layout.leftMargin: 0.6*bar.fontSize
            Layout.rightMargin: 0.6*bar.fontSize
            Layout.topMargin: 0
            Layout.bottomMargin: 0.2*bar.fontSize

            visible: !bar.onRoute && (bar.routeNote !== "")
            text: bar.routeNote
            wrapMode: Text.Wrap
            horizontalAlignment: Text.AlignHCenter
            color: bar.valueColor
            font.pixelSize: 0.9*bar.fontSize
        }
    }

    // Menu to choose what a field shows
    AutoSizingMenu {
        id: fieldMenu

        property int fieldIndex: -1

        Instantiator {
            model: bar.fieldOrder
            delegate: CheckDelegate {
                required property string modelData

                checked: (fieldMenu.fieldIndex >= 0) && (bar.fieldList[fieldMenu.fieldIndex] === modelData)
                text: "%1 – %2".arg(bar.fieldDefinitions[modelData].label).arg(bar.fieldDefinitions[modelData].name)

                onClicked: {
                    PlatformAdaptor.vibrateBrief()
                    const list = bar.fieldList.slice()
                    list[fieldMenu.fieldIndex] = modelData
                    bar.fields = list.join(",")
                    fieldMenu.close()
                }
            }

            onObjectAdded: (index, object) => fieldMenu.insertItem(index, object)
            onObjectRemoved: (index, object) => fieldMenu.removeItem(object)
        }
    }
}
