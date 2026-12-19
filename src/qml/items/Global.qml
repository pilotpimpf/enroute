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

pragma Singleton

import QtCore
import QtQuick
import QtQuick.Controls.Material

import akaflieg_freiburg.enroute

Item {
    id: global

    // Objects from main.qml that are needed all over the user interface.
    // They are set from main.qml when the objects have been created.
    property ApplicationWindow appWindow
    property Loader dialogLoader
    property DialogLoader textDialogLoader
    property StackView stackView
    property Toast toast

    // Emitted to exit the app; main.qml asks first while in flight
    signal exitRequested()

    // Tab bar at the bottom of the window (MapTabBar in main.qml). The tabs
    // replace the page above the map without animation. tabPage is the page a
    // tab opened, currentTab the index of its tab. The bar shows on the map
    // (unless it shows an approach chart, a page of its own with a back button)
    // and on the page a tab opened, not on pages opened from there.
    readonly property var tabPages: ["", "../pages/FlightRouteEditor.qml", "../pages/Nearby.qml",
        "../pages/Weather.qml", "../pages/MorePage.qml"]
    property Item tabPage
    property int currentTab: 0
    readonly property bool tabBarVisible: (stackView !== null)
                                          && (((stackView.depth === 1) && !currentVAC.isValid)
                                              || ((stackView.depth === 2) && (tabPage !== null)
                                                  && (stackView.currentItem === tabPage)))

    // Switch to the tab with the given index: back to the map, then open the
    // tab's page on top of it, both without the sliding transition of the
    // stack view
    function openTab(index: int) {
        stackView.pop(null, StackView.Immediate)
        tabPage = null
        currentTab = index
        if (tabPages[index] === "")
            return
        tabPage = stackView.push(Qt.resolvedUrl(tabPages[index]), {}, StackView.Immediate)
    }

    // Platform flags. The platform does not change at run time.
    readonly property bool isAndroid: Qt.platform.os === "android"
    readonly property bool isIos: Qt.platform.os === "ios"
    readonly property bool isAndroidOrIos: isAndroid || isIos
    readonly property bool isDesktop: !isAndroidOrIos

    // Open the manual page pageUrl (relative to the manual root). On Android
    // and iOS this uses the in-app viewer (Manual.qml), as does "Read manual"
    // in the main menu; the desktop platforms use the external browser.
    function openManual(pageUrl) {
        if (global.isAndroidOrIos) {
            stackView.push(Qt.resolvedUrl("../pages/Manual.qml"), {"fileName": pageUrl})
            return
        }
        Qt.openUrlExternally("https://akaflieg-freiburg.github.io/enrouteManual/"+pageUrl)
    }
    property vac currentVAC
    property vac defaultVAC

    // Message of the side view that the user dismissed, until the app restarts.
    // Kept here, because MapPage reloads the side view when settings change.
    property string dismissedSideviewError

    //
    // Colors of the app's chrome
    //
    // Headers, the drawer, the instrument bar and the tab bar are dark slate in
    // day and night mode alike. Toasts use a lighter slate, so that they stand
    // out against the dark map and the dark chrome.
    readonly property color chromeColor: "#1d2129"
    readonly property color chromeTranslucentColor: "#e61d2129" // chromeColor at 90% opacity, for buttons on the map
    readonly property color chromeScaleColor: "#991d2129" // chromeColor at 60% opacity, for the map scales
    readonly property color chromeLineColor: "#2a2f37"
    readonly property color chromeTextColor: "white"
    readonly property color chromeMutedTextColor: "#8a93a3"
    readonly property color chromeAccentColor: "#4da3ff"
    readonly property color toastColor: "#2b3240"
    readonly property color dimColor: "#a0000000" // behind modal dialogs and the drawer
    readonly property color cardColor: GlobalSettings.nightMode ? "#232831" : "#eef1f5" // list entries shown as cards

    //
    // GUI Warnings
    //
    property bool warnNOTAMLocation: true
    property bool warnMETARPerformance: true
    property bool showMETARPerformanceExplanation: true
    Settings {
        category: "GUIWarnings"
        property alias warnNOTAMLocation: global.warnNOTAMLocation
        property alias warnMETARPerformance: global.warnMETARPerformance
        property alias showMETARPerformanceExplanation: global.showMETARPerformanceExplanation
    }

    //
    // Parameters for the moving map display
    //

    property int mapBearingPolicy: 0
    readonly property int mapBearingPolicyRect: {
        // Rectified version, always returns sane values
        if (!mapBearingPolicy || (mapBearingPolicy < 0) || (mapBearingPolicy > 2)) {
            return MFM.NUp
        }
        return mapBearingPolicy
    }
    onMapBearingPolicyChanged: {
        if (mapBearingPolicy != MFM.UserDefinedBearingUp)
        {
            mapBearingRevertPolicy = mapBearingPolicy
        }

        if (toast) {
            if (global.mapBearingPolicy === MFM.NUp) {
                toast.doToast(qsTr("Map Mode: North Up"))
            } else if (Global.mapBearingPolicy === MFM.TTUp) {
                toast.doToast(qsTr("Map Mode: Track Up"))
            } else {
                toast.doToast(qsTr("Map Mode: User Defined Direction Up"))
            }
        }
    }
    property int mapBearingRevertPolicy: 0
    readonly property int mapBearingRevertPolicyRect: {
        // Rectified version, always returns sane values
        if (!mapBearingRevertPolicy || (mapBearingRevertPolicy < 0) || (mapBearingRevertPolicy > 2)) {
            return MFM.NUp
        }
        return mapBearingRevertPolicy
    }
    property bool followGPS: true
    property real mapZoomLevelMax: 17
    property real mapZoomLevelMin: 7.0001 // When setting 7 precisely, MapBox is looking for tiles of zoom 6, which we do not have…
    property real mapZoomLevel: 12
    readonly property real mapZoomLevelRect: {
        // Rectified version, always returns sane values
        if (!mapZoomLevel || !isFinite(mapZoomLevel) || (mapZoomLevel < mapZoomLevelMin) || (mapZoomLevel > mapZoomLevelMax)) {
            return 12
        }
        return mapZoomLevel
    }
    property real mapBearing: 0
    readonly property real mapBearingRect: {
        // Rectified version, always returns sane values
        if (!mapBearing || !isFinite(mapBearing) || (mapBearing < 0) || (mapBearing > 360)) {
            return 0
        }
        return mapBearing
    }
    property var mapCenter
    readonly property var mapCenterRect: {
        // Rectified version, always returns sane values
        if (!mapCenter || !mapCenter.isValid) {
            return PositionProvider.lastValidCoordinate
        }
        return mapCenter
    }
    // Preferred height of the sideview below the moving map. The SplitView
    // clamps it, so any value is safe.
    property real sideViewHeight: 0
    Settings {
        category: "MovingMap"
        property alias sideViewHeight: global.sideViewHeight
        property alias mapBearingPolicy: global.mapBearingPolicy
        property alias mapBearingRevertPolicy: global.mapBearingRevertPolicy
        property alias mapFollowGPSPolicy: global.followGPS
        property alias mapZoomLevel: global.mapZoomLevel
        property alias mapBearing: global.mapBearing
        property alias mapCenter: global.mapCenter
    }

    //
    // Aviation map color palette
    //
    // Shared by the moving map (FlightMap) and by dialogs that render airspace
    // color legends (e.g. WaypointDescription). The saturated day colors glare on
    // the dark night base map and on dark-themed dialogs, so night mode uses
    // muted, desaturated hues. "airspaceNeutral" is the near-black/near-white
    // color used for TMZ outlines and thin separators that must read on either
    // background.
    //
    readonly property string airspaceBlue:    GlobalSettings.nightMode ? "#4f7bad" : "blue"
    readonly property string airspaceRed:     GlobalSettings.nightMode ? "#c05a52" : "red"
    readonly property string airspaceGreen:   GlobalSettings.nightMode ? "#579f66" : "green"
    readonly property string airspaceYellow:  GlobalSettings.nightMode ? "#b8a63c" : "yellow"
    readonly property string airspaceNeutral: GlobalSettings.nightMode ? "#e0e0e0" : "black"

    // The same hues for the moving map. They follow the map style
    // (GlobalSettings.darkMap) rather than the theme of the user interface, as
    // a dark interface can show a light map.
    readonly property string mapAirspaceBlue:    GlobalSettings.darkMap ? "#4f7bad" : "blue"
    readonly property string mapAirspaceRed:     GlobalSettings.darkMap ? "#c05a52" : "red"
    readonly property string mapAirspaceGreen:   GlobalSettings.darkMap ? "#579f66" : "green"
    readonly property string mapAirspaceYellow:  GlobalSettings.darkMap ? "#b8a63c" : "yellow"
    readonly property string mapAirspaceNeutral: GlobalSettings.darkMap ? "#e0e0e0" : "black"


    //
    // Traffic label colors
    //
    // Shared by the traffic labels on the moving map (TrafficLabel, and the
    // label for nondirectional traffic in FlightMap). By day, the labels are
    // bright chips tinted in the alarm color, with black text; at night, dark
    // chips that keep the alarm tint, with light text. Text and frame colors
    // are set explicitly because the Material theme text color (white in
    // night mode) is unreadable on the tinted backgrounds.
    //
    readonly property color trafficLabelTextColor:  GlobalSettings.darkMap ? "#e0e0e0" : "black"
    readonly property color trafficLabelFrameColor: GlobalSettings.darkMap ? "#e0e0e0" : "black"
    function trafficLabelBackgroundColor(alarmColor) {
        return GlobalSettings.darkMap ? Qt.darker(alarmColor, 2.5) : Qt.lighter(alarmColor, 1.9)
    }


    //
    // UI chrome colors
    //
    // Semantic colors for the application shell (pages, dialogs, the navigation
    // drawer) as opposed to the aviation-map palette above. Both track the
    // night-mode setting, which also drives Material.theme (see
    // +Material/AppWindow.qml), so hardcoding "white"/"black" at call sites is
    // avoided in favor of these roles.
    //
    // "pageBackgroundColor" is the opaque surface painted behind full-page
    // overlay messages (e.g. the "no charts installed" notice) and behind list
    // rows that must be opaque. In night mode it equals the Material background
    // of the dark theme (see AppWindow.qml). It is deliberately left to pair with the Material
    // theme's default text color (light in night mode), which is why the two
    // must be flipped together. "dividerColor" is the near-black/near-white hue
    // for thin separators, menu dividers, focus frames and outline borders that
    // must read on either background (cf. airspaceNeutral).
    //
    readonly property color pageBackgroundColor: GlobalSettings.nightMode ? "#181b21" : "white"
    readonly property color dividerColor:        GlobalSettings.nightMode ? "#e0e0e0" : "black"

    // Text and placeholders of invalid input, and error messages. Plain "red"
    // has a contrast below 4.5:1 to the dialogs of either theme (4.0:1 on
    // white, 2.5:1 on the dark dialog surface #424242). These shades keep at
    // least 4.5:1 to pages and dialogs: Red 800 gives 5.6:1 on white, Red 200
    // gives 4.7:1 on #424242. Red 300 would be too dark at night (3.4:1).
    readonly property color errorColor: Material.color(Material.Red, GlobalSettings.nightMode ? Material.Shade200 : Material.Shade800)


    //
    // Hyperlink color
    //
    // Labels with textFormat Text.RichText ignore the linkColor property; Qt
    // renders anchors in the hardcoded default blue, which is unreadable on the
    // night-mode background. Per Qt documentation, the only way to color
    // RichText links is markup inside the text itself. withLinkColor() wraps
    // the content of every anchor in a ready-made HTML string accordingly; use
    // it in the text binding of any RichText label that contains links. The
    // colors below equal the Material accent shades that StyledText labels get
    // via the Material style, so links look the same in both text formats.
    //
    readonly property color linkColor: GlobalSettings.nightMode ? "#f48fb1" : "#e91e63"
    function withLinkColor(html) {
        return html.replace(/<a\s([^>]*)>/g, "<a $1><font color='" + linkColor + "'>")
                   .replace(/<\/a>/g, "</font></a>")
    }

    // Input method hint for number fields. On iOS, ImhDigitsOnly gives the
    // number pad, which iPad shows as a small floating pad; ImhPreferNumbers
    // gives the regular keyboard on its number layer instead.
    readonly property int digitsInputHint: (Qt.platform.os === "ios") ? Qt.ImhPreferNumbers : Qt.ImhDigitsOnly

    // Input method hint for time fields ("hh:mm"). Qt on iOS ignores ImhTime
    // and would show the letter keyboard with word suggestions; ImhPreferNumbers
    // gives the numbers-and-punctuation keyboard (digits, colon, Return). Not on
    // Android: there, ImhPreferNumbers takes precedence over ImhTime and gives a
    // number pad, often without a colon. ImhNoPredictiveText is for iOS; Android
    // ignores it for time fields.
    readonly property int timeInputHint: (Qt.platform.os === "ios") ? (Qt.ImhTime | Qt.ImhPreferNumbers | Qt.ImhNoPredictiveText)
                                                                     : (Qt.ImhTime | Qt.ImhNoPredictiveText)


    //
    // Permissions
    //

    property LocationPermission locationPermission: LocationPermission {
        id: locationPermission

        accuracy: LocationPermission.Precise
        availability: LocationPermission.WhenInUse

        onStatusChanged: PositionProvider.startUpdates()
        Component.onCompleted: PositionProvider.startUpdates()
    }


    //
    // Connections
    //
    Connections {
        target: DemoRunner

        function onRequestFollowGPS(newVal) {
            global.followGPS = newVal
        }

        function onRequestMapBearingPolicy(newBearing) {
            global.mapBearingPolicy = newBearing
        }
    }

}
