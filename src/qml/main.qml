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

import QtCore
import QtQuick
import QtQuick.Controls.Material
import QtQuick.Templates as T

import akaflieg_freiburg.enroute
import "dialogs"
import "items"


AppWindow {
    id: view
    objectName: "applicationWindow"

    flags: ((Qt.platform.os === "android") || (Qt.platform.os === "ios")) ? Qt.ExpandedClientAreaHint | Qt.NoTitleBarBackgroundHint | Qt.Window : Qt.Window

    Component.onCompleted: {
        Global.appWindow = this
        Application.styleHints.colorScheme = Qt.ColorScheme.Dark
        view.applyStatusBarIcons()
        if (!view.isMobile) {
            view.restoreGeometry()
            geometrySaver.enabled = true
        }
    }

    // Android only: color of the status-bar icons. The status-bar strip is always
    // covered by something dark: the instrument bar at the top of the moving map
    // (see InstrumentBar), the teal page header. The icons are
    // therefore always white, as on the other platforms, which keep the fixed
    // dark color scheme set above.
    readonly property bool darkStatusBarIcons: false

    // Applied imperatively rather than through a binding: on API < 30, Qt
    // replaces the decor system-UI flags whenever it re-applies the expanded
    // client area (window shown or raised), which drops the light-status-bar
    // flag, so the value is re-sent when the window becomes active.
    function applyStatusBarIcons() {
        PlatformAdaptor.setDarkStatusBarIcons(view.darkStatusBarIcons)
    }
    onDarkStatusBarIconsChanged: applyStatusBarIcons()
    onActiveChanged: if (active) applyStatusBarIcons()

    topPadding: 0
    leftPadding: 0
    rightPadding: 0
    bottomPadding: 0

    // The safe area reported by Qt covers system bars and display cutouts,
    // but not the virtual keyboard. On iOS, the former C++ SafeInsets
    // implementation included the keyboard in the bottom inset, and the QML
    // code relies on that to keep footers and dialogs clear of the keyboard.
    // Additional margins propagate into the SafeArea.margins of every item
    // in this window. (On Android, the keyboard is already contained in
    // PlatformAdaptor.safeInsets, see below.)
    SafeArea.additionalMargins.bottom: {
        if (Qt.platform.os === "ios") {
            if (!Qt.inputMethod.visible) // qmllint disable missing-property
                return 0
            const kr = Qt.inputMethod.keyboardRectangle // qmllint disable missing-property
            if (kr.height <= 0) // Empty rectangle, not trustworthy
                return 0
            return Math.max(0, view.height - kr.y)
        }

        return 0
    }

    // Feed the window-global safe-area margins into the SafeInsets singleton,
    // which the rest of the QML code reads. On Android, Qt's SafeArea margins
    // are unreliable -- wrong in split-screen mode, and inconsistent about
    // the virtual keyboard -- so the insets that the Android window system
    // reports are used instead (PlatformAdaptor.safeInsets; zero on all
    // other platforms). Elsewhere, the window's SafeArea provides the
    // values; the unqualified SafeArea below attaches to this window, so
    // they include the keyboard margin set above.
    readonly property bool useNativeInsets: Qt.platform.os === "android"
    readonly property real safeAreaBottom: useNativeInsets ? PlatformAdaptor.safeInsets.bottom : SafeArea.margins.bottom
    readonly property real safeAreaLeft: useNativeInsets ? PlatformAdaptor.safeInsets.left : SafeArea.margins.left
    readonly property real safeAreaRight: useNativeInsets ? PlatformAdaptor.safeInsets.right : SafeArea.margins.right
    readonly property real safeAreaTop: useNativeInsets ? PlatformAdaptor.safeInsets.top : SafeArea.margins.top

    Binding { target: SafeInsets; property: "bottom"; value: view.safeAreaBottom }
    Binding { target: SafeInsets; property: "left"; value: view.safeAreaLeft }
    Binding { target: SafeInsets; property: "right"; value: view.safeAreaRight }
    Binding { target: SafeInsets; property: "top"; value: view.safeAreaTop }

    font.pixelSize: GlobalSettings.fontSize
    font.letterSpacing: GlobalSettings.fontSize > 15 ? 0.5 : 0.25

    visible: true
    title: "Enroute Flight Navigation"

    readonly property bool isMobile: (Qt.platform.os === "android") || (Qt.platform.os === "ios")
    width: 1000
    height: 800
    minimumWidth: isMobile ? 0 : 400
    minimumHeight: isMobile ? 0 : 500

    // Window geometry is restored on desktop only. Mobile windows are always
    // maximized, and on iOS, setting the geometry during start-up breaks the
    // layout after a landscape launch (QTBUG-138685). Aliases cannot be used
    // here, as Settings would then also write the geometry on mobile.
    Settings {
        id: geometrySettings
    }

    function restoreGeometry() {
        view.x = Number(geometrySettings.value("x", view.x))
        view.y = Number(geometrySettings.value("y", view.y))
        view.width = Number(geometrySettings.value("width", view.width))
        view.height = Number(geometrySettings.value("height", view.height))
    }

    Connections {
        id: geometrySaver

        target: view
        enabled: false

        function onXChanged() { geometrySettings.setValue("x", view.x) }
        function onYChanged() { geometrySettings.setValue("y", view.y) }
        function onWidthChanged() { geometrySettings.setValue("width", view.width) }
        function onHeightChanged() { geometrySettings.setValue("height", view.height) }
    }

    // When launched while a keyboard is open (e.g. from Spotlight), iOS
    // ignores Qt's start-up makeKeyWindow and the keyboard never shows.
    // Activating the window again once the app is active fixes that.
    Connections {
        target: Application
        enabled: Qt.platform.os === "ios"

        function onStateChanged() {
            if (Application.state === Qt.ApplicationActive)
                view.requestActivate()
        }
    }

    // macOS only: a native menu bar. Without one, Qt never translates the
    // application menu and keeps its "About" and "Preferences" items hidden.
    // The menu bar lives outside of the window and takes no space in it. Other
    // platforms have the "More" page and do not show this item at all.
    MenuBar {
        visible: Qt.platform.os === "osx"

        // AppKit adds its search field to the menu titled "Help", provided that
        // the title matches its own translation of that word. The menu itself
        // is hidden as long as it holds nothing but the items below, which all
        // move into the application menu.
        Menu {
            title: qsTr("Help")

            // On macOS these items are moved into the application menu, where Qt
            // substitutes its own localized "About <app>" and "Preferences…"
            // for the texts below, and adds the standard ⌘, shortcut to the
            // latter. Qt recognizes the items by their wording, and only the
            // untranslated English one is matched in every locale - so the
            // texts are deliberately not translated.
            Action {
                text: "About"
                onTriggered: {
                    stackView.pop()
                    stackView.push("pages/InfoPage.qml")
                }
            }

            Action {
                text: "Settings"
                onTriggered: {
                    stackView.pop()
                    stackView.push("pages/SettingsPage.qml")
                }
            }
        }
    }


    // Tab bar at the bottom of the window. It stays in place while the tabs
    // switch between the map and the pages above it.
    MapTabBar {
        id: tabBar

        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom

        visible: Global.tabBarVisible
    }

    StackView {
        id: stackView

        initialItem: "pages/MapPage.qml"

        // A Page is a Control, not a FocusScope, so giving it active focus stops
        // at the page and never reaches the control inside it. Pages that want a
        // specific control focused on appearance expose it as defaultFocusItem;
        // focus it here whenever the current page changes (push/pop).
        function focusCurrentPage() {
            if (currentItem && currentItem.defaultFocusItem && // qmllint disable missing-property
                (Qt.platform.os !== "android") && (Qt.platform.os !== "ios"))
                currentItem.defaultFocusItem.forceActiveFocus() // qmllint disable missing-property
        }
        onCurrentItemChanged: focusCurrentPage()

        // Let the current page handle Back (and Escape) first, e.g. to leave a
        // mode. Pages that want this define "function handleBack(): bool" and
        // return true if they handled the key. A Keys handler on the page
        // itself is not reliable: a page does not always have active focus.
        function currentPageHandlesBack() {
            return (currentItem !== null) && (typeof currentItem.handleBack === "function") && currentItem.handleBack() // qmllint disable missing-property
        }

        // Fill the window above the tab bar. This formerly used
        // SafeInsets.wHeight/wWidth to work around ApplicationWindow not
        // tracking its size in the Android split view; current Qt versions
        // track the window size correctly.
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: Global.tabBarVisible ? tabBar.top : parent.bottom

        focus: true

        Component.onCompleted: {
            Global.stackView = this
            PlatformAdaptor.onGUISetupCompleted()

            if (!DataManager.aviationMaps.hasFile ||
                    (GlobalSettings.privacyHash !== Librarian.getStringHashFromRessource(":text/privacy.html")) ||
                    (GlobalSettings.acceptedTerms === 0)) {
                Global.dialogLoader.active = false
                Global.dialogLoader.setSource("dialogs/FirstRunDialog.qml")
                Global.dialogLoader.active = true
                return
            }
            Global.locationPermission.request()

            if (DataManager.appUpdateRequired) {
                dialogLoader.active = false
                dialogLoader.setSource("dialogs/LongTextDialog.qml",
                                       {
                                           title: qsTr("Update required!"),
                                           text: Librarian.getStringFromRessource("appUpdateRequired"),
                                           standardButtons: Dialog.Ok
                                       }
                                       )
                dialogLoader.active = true
                return
            }

            if ((GlobalSettings.lastWhatsNewHash !== Librarian.getStringHashFromRessource(":text/whatsnew.html")) &&
                    (Navigator.flightStatus !== Navigator.Flight)) {
                Global.dialogLoader.active = false
                Global.dialogLoader.setSource("dialogs/LongTextDialog.qml", {
                                                  title: qsTr("What's new…?"),
                                                  text: Librarian.getStringFromRessource(":text/whatsnew.html"),
                                                  standardButtons: Dialog.Ok
                                              })
                Global.dialogLoader.active = true
                GlobalSettings.lastWhatsNewHash = Librarian.getStringHashFromRessource(":text/whatsnew.html")
                return
            }

            if ((GlobalSettings.lastWhatsNewInMapsHash !== DataManager.whatsNewHash) &&
                    (DataManager.whatsNew !== "") &&
                    (Navigator.flightStatus !== Navigator.Flight)) {
                Global.dialogLoader.active = false
                Global.dialogLoader.setSource("dialogs/LongTextDialog.qml", {
                                                  title: qsTr("What's new…?"),
                                                  text: DataManager.whatsNew,
                                                  standardButtons: Dialog.Ok
                                              })
                Global.dialogLoader.active = true
                onOpened: GlobalSettings.lastWhatsNewInMapsHash = DataManager.whatsNewHash
                return
            }

        }

        // Accept the press as well, so that the platform does not report Back as
        // unhandled (see onBackKeyUnhandled)
        Keys.onPressed: function (event) {
            if (event.key === Qt.Key_Back)
                event.accepted = true
        }
        Keys.onReleased: function (event) {
            if (event.key === Qt.Key_Escape && stackView.currentPageHandlesBack()) {
                event.accepted = true
                return
            }
            if (event.key === Qt.Key_Back) {
                view.handleBackKey()
                event.accepted = true
            }
        }

        Connections {
            target: DemoRunner

            function onRequestClosePages() {
                stackView.pop()
                if (Global.dialogLoader.item)
                    (Global.dialogLoader.item as T.Popup).close()
            }

            // The drawer of earlier versions is the "More" page now
            function onRequestOpenDrawer(open) {
                Global.openTab(open ? 4 : 0)
            }

            function onRequestOpenDialog(url, properties) {
                Global.dialogLoader.active = false
                Global.dialogLoader.setSource(url, properties)
                Global.dialogLoader.active = true
            }

            function onRequestOpenPage(url) {
                stackView.pop(null)
                stackView.push(url)
            }

            function onRequestOpenAircraftPage() {
                stackView.pop()
                stackView.push("pages/AircraftPage.qml")
            }

            function onRequestOpenNearbyPage() {
                stackView.pop()
                stackView.push("pages/Nearby.qml")
            }

            function onRequestOpenRoutePage() {
                stackView.pop()
                stackView.push("pages/FlightRouteEditor.qml")
            }

            function onRequestOpenWeatherPage() {
                stackView.pop()
                stackView.push("pages/Weather.qml")
            }

            function onRequestOpenWeatherDialog(station) {
                Global.dialogLoader.setSource("dialogs/MetarTafDialog.qml",
                                              {"weatherStation": station})
                var dialog = Global.dialogLoader.item as T.Popup
                dialog.open()
            }

            function onRequestVAC(vacName) {
                Global.currentVAC = VACLibrary.get(vacName)
            }

        }
    }

    DropArea {
        anchors.fill: stackView
        onDropped: (drop) => {
                       if (drop.urls.length === 1) {
                           FileExchange.processFileOpenRequest(drop.text)
                           return
                       }
                       dialogLoader.active = false
                       dialogLoader.setSource("dialogs/LongTextDialog.qml",
                                              {
                                                  title: qsTr("Error!"),
                                                  text: qsTr("Unable to import more than one file at once. Please import only one file at a time."),
                                                  standardButtons: Dialog.Ok
                                              }
                                              )
                       dialogLoader.active = true
                   }
    }

    Toast {
        id: toast

        Component.onCompleted: Global.toast = this

        Connections { // Traffic receiver
            target: TrafficDataProvider
            function onReceivingHeartbeatChanged() {
                if (TrafficDataProvider.receivingHeartbeat) {
                    if (TrafficDataProvider.currentSourceIsInternetService)
                        toast.doToast(qsTr("Connected to internet service providing traffic data."))
                    else
                        toast.doToast(qsTr("Connected to traffic receiver."))
                } else
                    toast.doToast(qsTr("Lost connection to traffic receiver."))
            }
        }

        Connections { // Notification manager
            target: NotificationManager
            function onToastPosted(text) {
                toast.doToast(text)
            }
        }
    }

    DialogLoader {
        id: dialogLoader
        anchors.fill: parent

        Component.onCompleted: Global.textDialogLoader = this
    }

    Loader {
        onLoaded: (item as T.Popup).open()
        Component.onCompleted: Global.dialogLoader = this
    }

    ImportManager {
        id: importMgr
    }

    LongTextDialog {
        id: exitDialog
        standardButtons: Dialog.No | Dialog.Yes

        title: qsTr("Exit…?")
        text: qsTr("Do you wish to exit <strong>Enroute Flight Navigation</strong>?")

        onAccepted: view.quitApp()
        onRejected: exitDialog.close()
    }

    Shortcut {
        sequences: [StandardKey.Quit]
        onActivated: view.quitApp()
    }

    Shortcut {
        sequences: [StandardKey.Close]
        onActivated: view.quitApp()
    }

    Shortcut {
        sequences: [StandardKey.Paste]
        onActivated: {
            if (PlatformAdaptor.clipboardText() === "")
                return
            FileExchange.processText(PlatformAdaptor.clipboardText())
        }
    }

    //
    // Connections
    //

    Connections { // Navigator
        target: Navigator

        function onAirspaceAltitudeLimitAdjusted() {
            var airspaceAltitudeLimit = GlobalSettings.airspaceAltitudeLimit
            if (airspaceAltitudeLimit.isFinite()) {
                const airspaceAltitudeLimitString = Navigator.aircraft.verticalDistanceToString(airspaceAltitudeLimit)
                toast.doToast(qsTr("Now showing airspaces up to %1.").arg(airspaceAltitudeLimitString))
            } else {
                toast.doToast(qsTr("Now showing all airspaces."))
            }
        }

    }

    Connections { // FlightLog
        target: FlightLog

        function onTakeoffDetected(time) {
            toast.doToast(qsTr("Start Time: %1 UTC").arg(time))
        }

        function onLandingDetected(time) {
            toast.doToast(qsTr("Landing Time: %1 UTC").arg(time))
        }

        function onSaveError(message) {
            Global.dialogLoader.active = false
            Global.dialogLoader.setSource("dialogs/LongTextDialog.qml", {
                                              title: qsTr("Flight log error"),
                                              text: message,
                                              standardButtons: Dialog.Close
                                          })
            Global.dialogLoader.active = true
        }

        function onBackgroundLocationUnavailable(message) {
            Global.dialogLoader.active = false
            Global.dialogLoader.setSource("dialogs/LongTextDialog.qml", {
                                              title: qsTr("Background location access"),
                                              text: message,
                                              standardButtons: Dialog.Close
                                          })
            Global.dialogLoader.active = true
        }
    }

    Connections { // SSLErrorHandler
        target: SSLErrorHandler

        function onSslError(message) {
            sslErrorDialog.text = message
            sslErrorDialog.open()
        }

    }

    LongTextDialog {
        id: sslErrorDialog

        standardButtons: Dialog.Close|Dialog.Ignore

        title: qsTr("Network security error")

        onAccepted: {
            sslErrorDialog.close()
            GlobalSettings.ignoreSSLProblems = true
            sslErrorConfirmation.open()
        }

        LongTextDialogMD {
            id: sslErrorConfirmation
            standardButtons: Dialog.Ok

            title: qsTr("Network security settings")
            text: qsTr("You have chosen to ignore network security errors in the future.") + " **" +
                  qsTr("This poses a security risk.") + "** " +
                  qsTr("Go to the 'Settings' page if you wish to restore the original, safe, behavior of this app.")
        }
    }

    Connections { // TrafficDataProvider
        target: TrafficDataProvider

        function onPasswordRequest(ssid) {
            dialogLoader.active = false
            dialogLoader.dialogArgs = ssid
            dialogLoader.source = "dialogs/PasswordDialog.qml"
            dialogLoader.active = true
        }

        function onPasswordStorageRequest(ssid, password) {
            dialogLoader.active = false
            dialogLoader.dialogArgs = ssid
            dialogLoader.text = password
            dialogLoader.source = "dialogs/PasswordStorageDialog.qml"
            dialogLoader.active = true
        }
    }

    Connections { // PlatformAdaptor
        target: PlatformAdaptor

        function onError(message) {
            dialogLoader.active = false
            dialogLoader.setSource("dialogs/LongTextDialog.qml",
                                   {
                                       title: qsTr("Error!"),
                                       text: message,
                                       standardButtons: Dialog.Ok
                                   }
                                   )
            dialogLoader.active = true
        }

    }

    Connections { // Notifier
        target: DataManager.mapsAndData

        function onDownloadingChanged() {
            if (DataManager.mapsAndData.downloading) {
                toast.doToast(qsTr("Starting map update"))
            }
        }
    }

    // Android asks to close the window, for instance from the task switcher.
    // The app closes only through quitApp(); Back never closes the window.
    onClosing: (close) => {
        if (Qt.platform.os !== "android" || view.quitting)
            return
        close.accepted = false
    }

    // Set by quitApp(). QGuiApplication::quit() first closes the window, which
    // onClosing above would refuse otherwise, and then quit is cancelled.
    property bool quitting: false

    function quitApp() {
        quitting = true
        Qt.quit()
    }

    // Exit from the "More" page or a second press of Back: in flight, ask first
    function requestExit() {
        if (Navigator.flightStatus === Navigator.Flight)
            exitDialog.open()
        else
            quitApp()
    }

    Connections {
        target: Global
        function onExitRequested() { view.requestExit() }
    }

    // On Android, Back goes to the item with active focus. When neither it nor
    // the stack view handled it, the platform reports it here.
    Connections {
        target: PlatformAdaptor
        function onBackKeyUnhandled() { view.handleBackKey() }
    }

    // Time of the last press of Back on a tab, for "press again to exit"
    property double lastBackOnTab: 0

    // The Android Back key:
    // - the current page may handle it itself (e.g. to leave a mode);
    // - on the map and on the pages of the tabs, a first press shows a hint, a
    //   second one within two seconds exits the app (in flight: asks first);
    // - on any other page, it goes back one page, e.g. from the aircraft to
    //   the "More" page.
    function handleBackKey() {
        if (stackView.currentPageHandlesBack())
            return

        const onTab = (stackView.depth === 1) || (stackView.currentItem === Global.tabPage)
        if (!onTab) {
            stackView.pop()
            return
        }

        const now = Date.now()
        if (now - lastBackOnTab < 2000) {
            lastBackOnTab = 0
            requestExit()
            return
        }
        lastBackOnTab = now
        Global.toast.doToast(qsTr("Press Back again to exit"))
    }

}
