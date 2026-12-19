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

import QtLocation
import QtPositioning
import QtQml
import QtQuick
import QtQuick.Controls.Material
import QtQuick.Templates as T
import QtQuick.Layouts

import akaflieg_freiburg.enroute

import "."
import "../dialogs"

Item {
    id: root

    // Height below which the sideview is considered too small to be usable.
    // Dragging below this collapses it, and the open/close buttons toggle here.
    readonly property int sideViewMinUsableHeight: 100

    enum MapBearingPolicies { NUp=0, TTUp=1, UserDefinedBearingUp=2 }


    Connections {
        target: DemoRunner

        function onRequestMapBearing(bearing) {
            // Switch to a user-defined bearing first, so the `Binding on bearing` (active in
            // N-up/track-up) deactivates and the imperative write below actually sticks.
            Global.mapBearingPolicy = MFM.UserDefinedBearingUp
            flightMap.bearing = bearing
        }

        function onRequestShowSideView(show) {
            if (show)
                Global.sideViewHeight = root.height/3
            else
                Global.sideViewHeight = 0
        }
        function onRequestZoomLevel(lvl) {
            flightMap.zoomLevel = lvl
        }
        function onRequestOpenWaypointDescription(wp) {
            waypointDescription.waypoint = wp
            waypointDescription.open()
        }
        function onRequestCloseWaypointDescription() {
            waypointDescription.close()
        }
    }

    ColumnLayout {
        anchors.fill: parent
        spacing: 0

        InstrumentBar {
            id: instrumentBar

            Layout.fillWidth: true

            // With an approach chart, the page header covers the status bar
            topInset: Global.currentVAC.isValid ? 0 : SafeInsets.top
        }

        SplitView {
            Layout.fillWidth: true
            Layout.fillHeight: true

            orientation: Qt.Vertical

            Item {
                SplitView.fillHeight: true
                // WARNING: The following line is a workaround against a bug in Qt 6.10.1:
                // as soon as a page header is shown, the implicitHeight of gridView does
                // not update anymore :-(
                SplitView.minimumHeight: followGPSButton.height*5

                Plugin {
                    id: mapPlugin
                    name: "maplibre"

                    PluginParameter {
                        name: "maplibre.map.styles"
                        value: GeoMapProvider.styleFileURL
                    }
                }

                FlightMap {
                    id: flightMap
                    objectName: "flightMap"

                    anchors.fill: parent

                    copyrightsVisible: false // We have our own copyrights notice

                    property bool defaultValuesSet: false

                    // GESTURES

                    PinchHandler {
                        id: pinch
                        target: null

                        property geoCoordinate startCentroid
                        property real startZoomLevel
                        property point lastCentroidPos

                        // Two fingers never move perfectly parallel, so every pinch also reports
                        // some rotation. The map only starts to rotate once the fingers have turned
                        // clearly, and the threshold grows with the zoom already done in this
                        // gesture: someone who is zooming does not want to rotate.
                        readonly property real rotationThreshold: 15
                        readonly property real rotationThresholdPerZoomLevel: 40
                        // Rotation of the fingers since the gesture started, in the sense of the bearing
                        property real fingerRotation: 0
                        property bool rotationUnlocked: false
                        // Bearing of the map and finger rotation when rotation was unlocked. The map
                        // turns from there, without jumping by the threshold.
                        property real unlockBearing: 0
                        property real unlockFingerRotation: 0

                        // Re-anchor the map so that the geo-coordinate captured at the start of the
                        // gesture stays under the finger centroid. When a finger is lifted at the end of
                        // a pinch, the centroid jumps from the midpoint of the two fingers to the single
                        // remaining finger; re-anchoring to that jumped position would lurch the map
                        // center by ~half the finger distance, so skip such large single-step jumps.
                        function anchorToCentroid() {
                            const c = pinch.centroid.position
                            if (Math.hypot(c.x - pinch.lastCentroidPos.x, c.y - pinch.lastCentroidPos.y) < 50) {
                                flightMap.alignCoordinateToPoint(pinch.startCentroid, c)
                            }
                            pinch.lastCentroidPos = c
                        }

                        onActiveChanged: {
                            if (active) {
                                // Note: a pinch only zooms/rotates; it does not move where the map is
                                // centered, so it deliberately does NOT switch off "Follow GPS". Only an
                                // actual pan (the DragHandler below) does that.
                                fling.stop()
                                startCentroid = flightMap.toCoordinate(pinch.centroid.position, false)
                                lastCentroidPos = pinch.centroid.position
                                startZoomLevel = flightMap.zoomLevel
                                fingerRotation = 0
                                rotationUnlocked = false
                                return
                            }

                            drag.afterPinch = true
                            if (flightMap.bearing === 0.0)
                            {
                                Global.mapBearingPolicy = MFM.NUp
                            }
                        }

                        onScaleChanged: function(delta) {
                            let newZoom = startZoomLevel+Math.log2(activeScale)
                            if (newZoom < flightMap.minimumZoomLevel) {
                                newZoom = flightMap.minimumZoomLevel
                            }
                            if (newZoom > flightMap.maximumZoomLevel) {
                                newZoom = flightMap.maximumZoomLevel
                            }
                            zoomLevelBehavior.enabled = false
                            try {
                                flightMap.zoomLevel = newZoom
                                // Anchor the zoom to the finger only when the user has manual control. While
                                // following the aircraft, leave the centering to the Follow-GPS binding, so
                                // the zoom happens around the aircraft and following is preserved.
                                if (!Global.followGPS) {
                                    pinch.anchorToCentroid()
                                }
                            } finally {
                                zoomLevelBehavior.enabled = true
                            }
                        }

                        onRotationChanged: function(delta) {
                            pinch.fingerRotation -= delta

                            if (!pinch.rotationUnlocked) {
                                const zoomDone = Math.abs(Math.log2(pinch.activeScale))
                                const threshold = pinch.rotationThreshold + pinch.rotationThresholdPerZoomLevel*zoomDone
                                if (Math.abs(pinch.fingerRotation) < threshold)
                                    return
                                // Leave N-up/track-up first, so the `Binding on bearing` deactivates
                                // and the writes below stick. The binding leaves the current bearing
                                // in place, so the map starts turning from where it is.
                                if (Global.mapBearingPolicyRect !== MFM.UserDefinedBearingUp)
                                    Global.mapBearingPolicy = MFM.UserDefinedBearingUp
                                pinch.rotationUnlocked = true
                                pinch.unlockBearing = flightMap.bearing
                                pinch.unlockFingerRotation = pinch.fingerRotation
                            }

                            const newBearing = pinch.unlockBearing + pinch.fingerRotation - pinch.unlockFingerRotation
                            // Snap to north if we're close enough, also when coming from 355°
                            const fromNorth = ((newBearing % 360) + 540) % 360 - 180
                            flightMap.bearing = (Math.abs(fromNorth) < 5) ? 0 : newBearing
                            // As in onScaleChanged: keep the aircraft centered while following.
                            if (!Global.followGPS) {
                                pinch.anchorToCentroid()
                            }
                        }
                    }

                    WheelHandler {
                        id: wheelHandler
                        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                        onWheel: function(event) {
                            fling.stop()
                            const loc = flightMap.toCoordinate(wheelHandler.point.position)
                            // Like the pinch gesture, wheel zoom/rotate does not move the map center,
                            // so it does not switch off "Follow GPS".
                            if (event.modifiers === Qt.NoModifier)
                            {
                                zoomLevelBehavior.enabled = false
                                try {
                                    let newZoom = flightMap.zoomLevel + event.angleDelta.y / 240
                                    if (newZoom < flightMap.minimumZoomLevel) {
                                        newZoom = flightMap.minimumZoomLevel
                                    }
                                    if (newZoom > flightMap.maximumZoomLevel) {
                                        newZoom = flightMap.maximumZoomLevel
                                    }
                                    flightMap.zoomLevel = newZoom
                                } finally {
                                    zoomLevelBehavior.enabled = true
                                }
                            }
                            else
                            {
                                Global.mapBearingPolicy = MFM.UserDefinedBearingUp
                                flightMap.bearing += event.angleDelta.y / 10
                            }
                            // Anchor to the cursor only when not following; otherwise keep the
                            // aircraft centered (see the PinchHandler above).
                            if (!Global.followGPS) {
                                flightMap.alignCoordinateToPoint(loc, wheelHandler.point.position)
                            }
                        }
                    }

                    DragHandler {
                        id: drag
                        target: null

                        // Work around https://bugreports.qt.io/browse/QTBUG-87815. Off during the
                        // one-finger zoom (oneFingerZoom), which uses the same finger.
                        enabled: !oneFingerZoom.armed && !waypointDescription.visible && !((Global.dialogLoader.item) && (Global.dialogLoader.item as T.Popup).opened)

                        // When one finger of a pinch is lifted, the drag takes over the remaining
                        // finger. Qt measures its translation from where that finger first touched
                        // down, so the first step contains its entire travel during the pinch and
                        // would make the map jump.
                        property bool afterPinch: false

                        // Finger velocity (pixel per second) at the last move, as Qt estimates it,
                        // and when that move was handled (ms). Qt's estimate lags behind a finger
                        // that speeds up towards the end of a swipe, so it is only the fallback
                        // for too few samples.
                        property vector2d fingerVelocity: Qt.vector2d(0, 0)
                        property real lastMoveTime: 0

                        // Recent finger positions (activeTranslation with a time stamp in ms), for
                        // the fling velocity.
                        property var samples: []

                        // Only the movement of the last few milliseconds counts towards the fling
                        // velocity, so that it matches the finger when it is lifted, also when the
                        // finger speeds up or turns around just before.
                        readonly property int velocityWindow: 50
                        // If the finger rested this long before it was lifted, there is no fling.
                        readonly property int restTimeout: 60
                        // Speeds (pixel per second) below which no fling starts, and above which
                        // the fling speed is capped.
                        readonly property real minFlingSpeed: 150
                        readonly property real maxFlingSpeed: 6000

                        // Moves the map by (dx, dy) pixels, in the direction of the finger.
                        // Returns false if the map could not be moved.
                        function panBy(dx: real, dy: real) : bool {
                            // Do not use Map.pan(): it takes integer arguments and computes the
                            // viewport center with integer division. On a viewport of odd height
                            // that reference point is half a pixel off, so every pan event (even a
                            // purely horizontal one) shifts the map by half a pixel vertically, and
                            // fractional deltas are truncated. Move the center through the map's own
                            // projection instead; this is exact and keeps the point under the
                            // finger/mouse fixed (issue #397).
                            const centerPx = flightMap.fromCoordinate(flightMap.center, false)
                            const newCenter = flightMap.toCoordinate(Qt.point(centerPx.x - dx, centerPx.y - dy), false)
                            if (!newCenter.isValid)
                                return false
                            flightMap.center = newCenter
                            return true
                        }

                        function recordSample() {
                            const now = Date.now()
                            let s = drag.samples.filter(p => now - p.t <= 2*drag.velocityWindow)
                            s.push({t: now, x: drag.activeTranslation.x, y: drag.activeTranslation.y})
                            drag.samples = s
                            drag.fingerVelocity = drag.centroid.velocity
                            drag.lastMoveTime = now
                        }

                        // Finger velocity (pixel per second) from the samples of the last
                        // velocityWindow milliseconds: the slope of a least-squares line through
                        // them, which evens out irregular event times. Returns a zero vector if
                        // there are fewer than three samples or they span less than 10 ms.
                        function sampleVelocity(s: var) : vector2d {
                            if (s.length < 3)
                                return Qt.vector2d(0, 0)
                            const lastT = s[s.length-1].t
                            const w = s.filter(p => lastT - p.t <= drag.velocityWindow)
                            if ((w.length < 3) || (lastT - w[0].t < 10))
                                return Qt.vector2d(0, 0)
                            let mt = 0, mx = 0, my = 0
                            for (const p of w) {
                                mt += p.t
                                mx += p.x
                                my += p.y
                            }
                            mt /= w.length
                            mx /= w.length
                            my /= w.length
                            let stt = 0, stx = 0, sty = 0
                            for (const p of w) {
                                stt += (p.t - mt)*(p.t - mt)
                                stx += (p.t - mt)*(p.x - mx)
                                sty += (p.t - mt)*(p.y - my)
                            }
                            // Slope in pixel per millisecond
                            return Qt.vector2d(1000.0*stx/stt, 1000.0*sty/stt)
                        }

                        // Starts the fling with the velocity of the finger when it was lifted, if
                        // it moved fast enough.
                        function startFling() {
                            const s = drag.samples
                            drag.samples = []
                            if (s.length === 0)
                                return
                            if (Date.now() - drag.lastMoveTime > drag.restTimeout)
                                return
                            let v = drag.sampleVelocity(s)
                            if (v.length() === 0)
                                v = drag.fingerVelocity
                            let vx = v.x
                            let vy = v.y
                            const speed = Math.hypot(vx, vy)
                            if (speed < drag.minFlingSpeed)
                                return
                            if (speed > drag.maxFlingSpeed) {
                                vx *= drag.maxFlingSpeed/speed
                                vy *= drag.maxFlingSpeed/speed
                            }
                            fling.vx = vx
                            fling.vy = vy
                            fling.startTime = drag.lastMoveTime
                            fling.frameEstimate = 1/60
                            fling.firstStep = true
                            fling.start()
                        }

                        onActiveTranslationChanged: function(delta) {
                            // The first step after activation equals the whole translation
                            const firstStep = (delta.x === drag.activeTranslation.x) && (delta.y === drag.activeTranslation.y)
                            if (firstStep) {
                                // A genuine pan starts with about one drag threshold of travel
                                const skip = drag.afterPinch && (Math.hypot(delta.x, delta.y) > 2*drag.dragThreshold)
                                drag.afterPinch = false
                                if (skip)
                                    return
                            }

                            // Switching "Follow GPS" off is deliberately NOT done in onActiveChanged:
                            // the first finger of a two-finger pinch can be mistaken for a one-finger
                            // pan for a few milliseconds before the second finger is registered.
                            if (Global.followGPS)
                            {
                                // Still deciding whether this is a genuine one-finger pan. Do NOT pan
                                // yet: while "Follow GPS" is on, the center binding snaps the map back to
                                // the aircraft every frame, so panning here would only cause flicker. And
                                // do NOT switch "Follow GPS" off yet either: a pinch may still be forming.
                                // Once the finger has travelled a bit, arm a short grace timer; it only
                                // commits to a pan if no pinch has appeared by the time it fires (see
                                // panCommitTimer). A pinch becoming active cancels it.
                                if (pinch.active)
                                {
                                    panCommitTimer.stop()
                                    return
                                }
                                if ((Math.hypot(drag.activeTranslation.x, drag.activeTranslation.y) >= 20) && !panCommitTimer.running)
                                    panCommitTimer.start()
                                return
                            }
                            if (drag.panBy(delta.x, delta.y))
                                drag.recordSample()
                        }

                        onActiveChanged: {
                            if (active) {
                                fling.stop()
                                drag.samples = []
                                return
                            }
                            panCommitTimer.stop()
                            // No fling while the map follows the aircraft, or while the other
                            // fingers of a pinch are still down.
                            if (Global.followGPS || pinch.active) {
                                drag.samples = []
                                return
                            }
                            drag.startFling()
                        }
                    }

                    // Keeps the map moving after a quick swipe, slowing down smoothly, as in
                    // other map apps.
                    FrameAnimation {
                        id: fling

                        // Velocity in pixel per second
                        property real vx: 0
                        property real vy: 0

                        // Time after which the speed has dropped to 1/e (about 37%). Larger values
                        // make the map glide further.
                        readonly property real timeConstant: 0.35
                        // Constant deceleration (pixel per second²) on top of the exponential one,
                        // like friction. Without it, the map would creep along for about a second
                        // at the end, moving less than a pixel per frame. The map is drawn at
                        // whole pixels (its labels in particular), so it would then advance by a
                        // pixel only every second or third frame, which looks like a low frame
                        // rate. With it, the map comes to a smooth but quick stop. It hardly
                        // matters at high speed, where the exponential deceleration is far larger.
                        readonly property real friction: 500
                        // Speed (pixel per second) at which the fling stops
                        readonly property real stopSpeed: 15

                        // When the finger last moved (ms), and whether the next frame is the first
                        // one of the fling
                        property real startTime: 0
                        property bool firstStep: false
                        // Smoothed frame time in seconds. The raw frameTime jitters (on Android,
                        // 11 ms and 22 ms in turn while the display shows a frame every 16.7 ms),
                        // which would make the steps uneven and the map judder. FrameAnimation's
                        // own smoothFrameTime is no help: it starts at zero and takes about 20
                        // frames to settle, so the map would slow down to a crawl when the finger
                        // is lifted and then speed up again. This one starts at a typical value.
                        property real frameEstimate: 1/60

                        onTriggered: {
                            let dt
                            if (fling.firstStep) {
                                // The first frame comes a while after the last finger move (some
                                // 30 ms). Make up for that time, so the map does not stand still
                                // in between.
                                fling.firstStep = false
                                dt = (Date.now() - fling.startTime)/1000.0
                            } else {
                                const ft = Math.max(1/240, Math.min(fling.frameTime, 1/20))
                                fling.frameEstimate = 0.8*fling.frameEstimate + 0.2*ft
                                dt = fling.frameEstimate
                            }
                            // Bound the step, so that a stalled frame does not make the map jump
                            dt = Math.max(1/240, Math.min(dt, 1/20))
                            if (!drag.panBy(fling.vx*dt, fling.vy*dt)) {
                                fling.stop()
                                return
                            }
                            const speed = Math.hypot(fling.vx, fling.vy)
                            const newSpeed = speed*Math.exp(-dt/fling.timeConstant) - fling.friction*dt
                            if (newSpeed < fling.stopSpeed) {
                                fling.stop()
                                return
                            }
                            fling.vx *= newSpeed/speed
                            fling.vy *= newSpeed/speed
                        }
                    }

                    // Touching the map stops a running fling at once, even before the touch
                    // becomes a drag, a pinch or a tap.
                    //
                    // It also handles zooming with one finger, as in other map apps: tap, then
                    // touch again at once and move the finger down to zoom in, up to zoom out.
                    // While that gesture is armed, the DragHandler is off, so the map does not
                    // pan. Tapping twice without moving still opens the waypoint description.
                    PointHandler {
                        id: oneFingerZoom

                        // Time (ms) and position of the end of the last short tap
                        property real lastTapTime: 0
                        property point lastTapPos
                        // Time and position of the current press
                        property real pressTime: 0
                        property point pressPos
                        // The second touch of a double tap is down: moving it zooms
                        property bool armed: false
                        // The finger has moved far enough to zoom: no double tap any more
                        property bool zooming: false
                        property real startZoomLevel: 0
                        property geoCoordinate anchor

                        // A second touch within this time (ms) and distance (px) of a tap arms
                        readonly property int doubleTapTime: 300
                        readonly property real doubleTapDistance: 60
                        // Movement (px) before zooming starts, and per zoom level
                        readonly property real zoomThreshold: 12
                        readonly property real pixelsPerZoomLevel: 160

                        onActiveChanged: {
                            const now = Date.now()
                            if (active) {
                                fling.stop()
                                const pos = oneFingerZoom.point.position
                                oneFingerZoom.pressTime = now
                                oneFingerZoom.pressPos = pos
                                oneFingerZoom.zooming = false
                                oneFingerZoom.armed = (now - oneFingerZoom.lastTapTime < oneFingerZoom.doubleTapTime)
                                        && (Math.hypot(pos.x - oneFingerZoom.lastTapPos.x, pos.y - oneFingerZoom.lastTapPos.y) < oneFingerZoom.doubleTapDistance)
                                if (oneFingerZoom.armed) {
                                    oneFingerZoom.startZoomLevel = flightMap.zoomLevel
                                    oneFingerZoom.anchor = flightMap.toCoordinate(pos, false)
                                }
                                return
                            }

                            // A short touch that hardly moved is a tap, possibly the first of a
                            // double tap. The second touch of a double tap does not count.
                            const pos = oneFingerZoom.point.position
                            const isTap = !oneFingerZoom.armed && (now - oneFingerZoom.pressTime < 250)
                                    && (Math.hypot(pos.x - oneFingerZoom.pressPos.x, pos.y - oneFingerZoom.pressPos.y) < 20)
                            oneFingerZoom.lastTapTime = isTap ? now : 0
                            oneFingerZoom.lastTapPos = pos
                            oneFingerZoom.armed = false
                        }

                        onPointChanged: {
                            if (!oneFingerZoom.armed || !oneFingerZoom.active || pinch.active)
                                return
                            const dy = oneFingerZoom.point.position.y - oneFingerZoom.pressPos.y
                            if (!oneFingerZoom.zooming && (Math.abs(dy) < oneFingerZoom.zoomThreshold))
                                return
                            oneFingerZoom.zooming = true

                            let newZoom = oneFingerZoom.startZoomLevel + dy/oneFingerZoom.pixelsPerZoomLevel
                            newZoom = Math.max(flightMap.minimumZoomLevel, Math.min(newZoom, flightMap.maximumZoomLevel))
                            zoomLevelBehavior.enabled = false
                            try {
                                flightMap.zoomLevel = newZoom
                                // Zoom around the place tapped; while following the aircraft,
                                // around the aircraft, like a pinch
                                if (!Global.followGPS)
                                    flightMap.alignCoordinateToPoint(oneFingerZoom.anchor, oneFingerZoom.pressPos)
                            } finally {
                                zoomLevelBehavior.enabled = true
                            }
                        }
                    }

                    Connections {
                        target: Global

                        // The map is centered on the aircraft again: the fling must not fight
                        // the center binding.
                        function onFollowGPSChanged() {
                            if (Global.followGPS)
                                fling.stop()
                        }
                    }

                    Timer {
                        id: panCommitTimer

                        // Grace period that lets a forming pinch (its second finger) register before a
                        // one-finger drag is allowed to switch "Follow GPS" off. Long enough to cover the
                        // gap between the two fingers touching down, short enough not to feel laggy.
                        interval: 100

                        onTriggered: {
                            // Only commit if this is still a lone finger panning while following.
                            if (!drag.active || pinch.active || !Global.followGPS)
                                return
                            Global.followGPS = false
                            if (Global.mapBearingPolicyRect === MFM.TTUp)
                            {
                                Global.mapBearingPolicy = MFM.UserDefinedBearingUp
                            }
                        }
                    }

                    TapHandler {
                        // We used to use a MouseArea instead of a tap handler, but that
                        // triggered a host of bugs in Qt 6.4.2…
                        onDoubleTapped: {
                            // The second touch was moved to zoom (oneFingerZoom)
                            if (oneFingerZoom.zooming || !gridView.contains(point.position))
                                return

                            PlatformAdaptor.vibrateBrief()
                            const pos = point.position
                            const posTr = Qt.point(pos.x+25,pos.y)

                            const wp = GeoMapProvider.closestWaypoint(flightMap.toCoordinate(pos),
                                                                    flightMap.toCoordinate(posTr))
                            if (!wp.isValid)
                                return
                            waypointDescription.waypoint = wp
                            waypointDescription.open()
                        }

                        onLongPressed: {
                            if (!gridView.contains(point.position))
                                return

                            PlatformAdaptor.vibrateBrief()
                            const pos = point.position
                            const posTr = Qt.point(pos.x+25,pos.y)

                            const wp = GeoMapProvider.closestWaypoint(flightMap.toCoordinate(pos),
                                                                    flightMap.toCoordinate(posTr))
                            if (!wp.isValid)
                                return

                            waypointDescription.waypoint = wp
                            waypointDescription.open()
                        }
                    }

                    TapHandler {
                        // Touch has no buttons, so acceptedButtons alone would let any tap through
                        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                        acceptedButtons: Qt.RightButton

                        onTapped: {
                            if (!gridView.contains(point.position))
                                return

                            const pos = point.position
                            const posTr = Qt.point(pos.x+25,pos.y)

                            const wp = GeoMapProvider.closestWaypoint(
                                        flightMap.toCoordinate(pos),
                                        flightMap.toCoordinate(posTr)
                            )
                            if (!wp.isValid)
                                return

                            routeMenu.waypoint = wp
                            routeMenu.popup()
                        }
                    }

                    Shortcut {
                        enabled: flightMap.zoomLevel < flightMap.maximumZoomLevel
                        sequences: [StandardKey.ZoomIn]
                        onActivated: flightMap.zoomLevel = Math.round(flightMap.zoomLevel + 1)
                    }

                    Shortcut {
                        enabled: flightMap.zoomLevel > flightMap.minimumZoomLevel
                        sequences: [StandardKey.ZoomOut]
                        onActivated: flightMap.zoomLevel = Math.round(flightMap.zoomLevel - 1)
                    }


                    //
                    // PROPERTY "bearing"
                    //

                    onBearingChanged: {
                        if (defaultValuesSet)
                            Global.mapBearing = flightMap.bearing
                    }
                    Binding on bearing {
                        id: bearingBinding

                        restoreMode: Binding.RestoreNone
                        when: Global.mapBearingPolicyRect !== MFM.UserDefinedBearingUp
                        value: Global.mapBearingPolicyRect === MFM.TTUp ? flightMap.animatedTT : 0
                    }


                    //
                    // PROPERTY "center"
                    //

                    onCenterChanged: {
                        if (defaultValuesSet) {
                            Global.mapCenter = center
                        }
                        if (flightMap.center.isValid) {
                            PositionProvider.mapCenter = flightMap.center
                        }
                    }
                    Binding on center {
                        id: centerBinding

                        restoreMode: Binding.RestoreNone
                        when: Global.followGPS
                        value: {
                            let coordinate = flightMap.animatedCoordinate

                            // In in flight, we position the aircraft someplace on a circle around the
                            // center, so that the map shows a larger portion of the airspace ahead
                            // of the aircraft. The following lines find a good radius for that
                            // circle, which ensures that the circle does not collide with any of the
                            // GUI elements.
                            if (Navigator.flightStatus === Navigator.Flight)
                            {
                                const radiusInPixel = Math.min(centerItem.width/2.0, centerItem.height/2.0 - 2*GlobalSettings.fontSize)
                                const radiusInM = 10000.0*radiusInPixel/flightMap.pixelPer10km
                                if (isFinite(radiusInM))
                                    coordinate = coordinate.atDistanceAndAzimuth(radiusInM, flightMap.animatedTT)
                            }

                            // Handle the offset between the center of the map and the center of the region that is
                            // not covered by buttons
                            const deltaYInPixel = col2.y + centerItem.y + centerItem.height/2.0 - flightMap.height/2.0
                            const deltaYInM     = 10000.0*deltaYInPixel/flightMap.pixelPer10km
                            if (isFinite(deltaYInM))
                                coordinate = coordinate.atDistanceAndAzimuth(deltaYInM, flightMap.bearing)
                            return coordinate
                        }
                    }


                    //
                    // PROPERTY "zoomLevel"
                    //

                    onZoomLevelChanged: {
                        // The airspaces under the cursor are for the old view
                        airspaceTooltip.visible = false
                        if (defaultValuesSet)
                            Global.mapZoomLevel = flightMap.zoomLevel
                    }
                    Behavior on zoomLevel {
                        id: zoomLevelBehavior
                        NumberAnimation { duration: 400 }
                    }


                    //
                    // Once the map is ready, set default values if necessary
                    //
                    onMapReadyChanged: {
                        if (!mapReady)
                            return
                        if (defaultValuesSet)
                            return
                        if (!bearingBinding.when)
                            bearing = Global.mapBearingRect
                        if (!centerBinding.when)
                            center = Global.mapCenterRect
                        zoomLevelBehavior.enabled = false
                        try {
                            zoomLevel = Global.mapZoomLevelRect
                        } finally {
                            zoomLevelBehavior.enabled = true
                        }
                        defaultValuesSet = true;
                    }
                    Component.onCompleted: {                        
                        // Oddly, this is necessary, or else the system will try to reset
                        // the write-once property 'plugin' on language changes
                        plugin = mapPlugin
                    }

                    Connections {
                        // False positive of the QML linter, see ImportManager.qml
                        target: FileExchange // qmllint disable incompatible-type

                        function onOpenWaypointRequest(waypoint) {
                            Global.followGPS = false
                            flightMap.center = waypoint.coordinate
                        }
                    }
                }

                Pane {
                    Material.elevation: 1
                    anchors.centerIn: parent
                    width: parent.width*0.6
                    height: noMapWarning.height+20
                    visible: !Navigator.hasAviationMapForCurrentLocation
                    Label {
                        id: noMapWarning
                        anchors.centerIn: parent
                        width: parent.width-20
                        wrapMode: Text.WordWrap

                        text: {
                            const t = "<p><strong>" + qsTr("No aviation map installed for your present location.") + "</strong></p>"
                            if (DataManager.aviationMaps.downloading)
                                return t + "<p>" + qsTr("Please wait for the download to complete.") + "</p>"
                            return Global.withLinkColor(t + "<p>" + qsTr("In order to install a map, please open the menu using the menu button in the upper left corner of this screen.") + " " +
                                    qsTr("Choose <a href='xx'>Library/Maps and Data</a> to open the map management page.") + "</p>")
                        }
                        textFormat: Text.RichText
                        onLinkActivated: {
                            PlatformAdaptor.vibrateBrief()
                            Global.stackView.push("../pages/DataManagerPage.qml")
                        }
                    }
                }

                // The map has no hover signal of its own. Show the airspaces once the
                // mouse rests; any movement hides them again. The handler sits here and
                // not in flightMap, because gridView covers the map and takes its hover.
                HoverHandler {
                    id: hover

                    // Desktop only: on iPad, Apple Pencil input is turned into mouse events
                    // that occasionally trigger the tooltip after the Pencil is lifted
                    enabled: (Qt.platform.os !== "ios") && (Qt.platform.os !== "android")
                    acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad

                    // Position of the last actual mouse movement
                    property point lastPosition: Qt.point(-1000, -1000)

                    onPointChanged: {
                        // While the scene animates, Qt re-delivers hover events every 100 ms
                        // with the unchanged position; so does showing the tooltip. Only
                        // actual movement may restart the timer or hide the tooltip.
                        if (Math.hypot(point.position.x - lastPosition.x, point.position.y - lastPosition.y) < 2)
                            return
                        lastPosition = point.position
                        airspaceTooltip.visible = false
                        if (hovered)
                            hoverTimer.restart()
                    }
                    onHoveredChanged: {
                        if (hovered)
                            return
                        lastPosition = Qt.point(-1000, -1000)
                        hoverTimer.stop()
                        airspaceTooltip.visible = false
                    }
                }

                Timer {
                    id: hoverTimer

                    interval: 750

                    onTriggered: {
                        if (drag.active || pinch.active || routeMenu.opened || waypointDescription.visible)
                            return
                        const pos = hover.point.position

                        // Not over the buttons and panels of gridView
                        let item = gridView
                        let p = gridView.mapFromItem(flightMap, pos)
                        for (let child = item.childAt(p.x, p.y); child; child = item.childAt(p.x, p.y)) {
                            if (child instanceof T.Control)
                                return
                            p = child.mapFromItem(item, p)
                            item = child
                        }

                        airspaceTooltip.showAt(pos, GeoMapProvider.airspacesAtPosition(flightMap.toCoordinate(pos)))
                    }
                }

                AirspaceTooltip {
                    id: airspaceTooltip

                    z: 1
                }

                GridLayout {
                    id: gridView

                    // The instrument bar above always covers the status bar
                    anchors.fill: parent

                    columns: 3

                    // Column 1: Main Menu / Vertical Scale / ...
                    ColumnLayout {
                        Layout.fillHeight: true
                        spacing: 6
                        // The same gap to the edges of the map as between the buttons
                        Layout.topMargin: 6
                        Layout.bottomMargin: 6
                        Layout.leftMargin: SafeInsets.left

                        Control {
                            Layout.alignment: Qt.AlignHCenter
                            Layout.fillHeight: true
                            Layout.preferredWidth: 26

                            Pane {
                                Material.elevation: 0
                                anchors {
                                    fill: parent
                                    bottomMargin: northButton.bottomInset
                                    topMargin: northButton.topInset
                                }

                                // Dark like the map buttons, readable on light and dark maps
                                Material.background: Global.chromeScaleColor
                                Material.roundedScale: Material.SmallScale
                                visible: (!Global.currentVAC.isValid) && !horizontalScale.visible

                                contentItem: Scale {
                                    anchors.fill: parent

                                    color: Global.chromeTextColor
                                    pixelPer10km: flightMap.pixelPer10km
                                    vertical: true
                                }
                            }
                        }

                        MapButton {
                            id: followGPSButton

                            icon.source: "/icons/material/ic_my_location.svg"

                            enabled: !Global.followGPS
                            visible: enabled

                            onClicked: {
                                PlatformAdaptor.vibrateBrief()
                                Global.followGPS = true
                            }
                        }

                        MapButton {
                            id: trafficDataReceiverButton

                            icon.source: {
                                if (TrafficDataProvider.currentSourceIsInternetService)
                                    return "/icons/material/ic_airplanemode_outline.svg"
                                return "/icons/material/ic_airplanemode_active.svg"
                            }
                            icon.color: "red"

                            enabled: !TrafficDataProvider.receivingHeartbeat || TrafficDataProvider.currentSourceIsInternetService
                            visible: enabled

                            onClicked: {
                                PlatformAdaptor.vibrateBrief()
                                Global.stackView.pop()
                                Global.stackView.push("../pages/TrafficReceiver.qml")
                            }
                        }
                    }

                    // Colmnn 2: Info Label / Center Item / Copyright / Horizontal Scale
                    ColumnLayout {
                        id: col2

                        Layout.fillHeight: true
                        Layout.fillWidth: true
                        Layout.minimumWidth: 0

                        Label {
                            Layout.alignment: Qt.AlignHCenter
                            Layout.maximumWidth: col2.width
                            Layout.topMargin: 14

                            visible: text !== ""
                            wrapMode: Text.WordWrap
                            textFormat: Text.PlainText // content is always plain text; skip rich-text auto-detection

                            text: {
                                const resultList = []

                                if ((!Global.currentVAC.isValid) && (GeoMapProvider.currentRasterMap === "") && (GlobalSettings.airspaceAltitudeLimit.isFinite())) {
                                    const airspaceAltitudeLimit = GlobalSettings.airspaceAltitudeLimit
                                    const airspaceAltitudeLimitString = Navigator.aircraft.verticalDistanceToString(airspaceAltitudeLimit)
                                    resultList.push(qsTr("Airspaces up to %1").arg(airspaceAltitudeLimitString))
                                }
                                if (DataManager.items.downloading)
                                    resultList.push(qsTr("Downloading Maps and Data"))
                                if (NOTAMProvider.status !== "")
                                    resultList.push(NOTAMProvider.status)
                                return resultList.join(" • ")
                            }

                            leftPadding: font.pixelSize/2.0
                            rightPadding: font.pixelSize/2.0
                            bottomPadding: font.pixelSize/4.0
                            topPadding: font.pixelSize/4.0
                            background: Pane { Material.elevation: 1 }
                        }

                        Item {
                            id: centerItem

                            Layout.fillHeight: true
                            Layout.fillWidth: true
                        }

                        // The map data copyright is on the "More" page, under "Information"

                        Pane {
                            id: horizontalScale

                            Material.elevation: 0
                            Material.background: Global.chromeScaleColor
                            Material.roundedScale: Material.SmallScale
                            Layout.bottomMargin: 6
                            Layout.fillWidth: true
                            Layout.alignment: Qt.AlignVCenter
                            Layout.preferredHeight: 24

                            visible: (!Global.currentVAC.isValid) && (gridView.height > gridView.width)

                            contentItem: Scale
                            {
                                anchors.fill: parent

                                color: Global.chromeTextColor
                                pixelPer10km: flightMap.pixelPer10km
                                vertical: false
                            }
                        }
                    }

                    // Column 3: North Button / Layers. There are no zoom buttons: zooming
                    // is done with two fingers, the mouse wheel or the keyboard.
                    ColumnLayout {
                        Layout.fillHeight: true
                        Layout.rightMargin: SafeInsets.right
                        spacing: 6
                        // The same gap to the edges of the map as between the buttons
                        Layout.topMargin: 6
                        Layout.bottomMargin: 6

                        MapButton {
                            id: northButton

                            rotation: -flightMap.bearing

                            icon.source: "/icons/NorthArrow.svg"

                            onClicked: {
                                PlatformAdaptor.vibrateBrief()
                                if (Global.mapBearingPolicyRect === MFM.NUp) {
                                    Global.mapBearingPolicy = MFM.TTUp
                                } else if (Global.mapBearingPolicyRect === MFM.TTUp) {
                                    Global.mapBearingPolicy = MFM.NUp
                                } else
                                    Global.mapBearingPolicy = Global.mapBearingRevertPolicyRect
                            }
                        }

                        // Layers: the side view and the raster maps
                        MapButton {
                            id: layersButton

                            icon.source: "/icons/material/ic_layers.svg"

                            onClicked: {
                                PlatformAdaptor.vibrateBrief()
                                layersMenu.popup()
                            }

                            AutoSizingMenu {
                                id: layersMenu
                                cascade: true

                                // Number of items above the raster maps
                                // (three map styles, separator, side view, separator)
                                readonly property int fixedItems: 6

                                // Brightness of the base map
                                Instantiator {
                                    model: [qsTr("Light Map"), qsTr("Medium Map"), qsTr("Dark Map")]
                                    delegate: RadioDelegate {
                                        required property string modelData
                                        required property int index

                                        text: modelData
                                        checked: GlobalSettings.mapStyle === index

                                        onClicked: {
                                            PlatformAdaptor.vibrateBrief()
                                            layersMenu.close()
                                            GlobalSettings.mapStyle = index
                                        }
                                    }

                                    onObjectAdded: (index, object) => layersMenu.insertItem(index, object)
                                    onObjectRemoved: (index, object) => layersMenu.removeItem(object)
                                }

                                MenuSeparator { }

                                CheckDelegate {
                                    text: qsTr("Side View")
                                    checked: Global.sideViewHeight >= root.sideViewMinUsableHeight

                                    onClicked: {
                                        PlatformAdaptor.vibrateBrief()
                                        layersMenu.close()
                                        if (checked)
                                            openSideViewAnimation.running = true
                                        else
                                            closeSideViewAnimation.running = true
                                    }
                                }

                                MenuSeparator {
                                    visible: GeoMapProvider.availableRasterMaps.length !== 0
                                    height: visible ? implicitHeight : 0
                                }

                                Instantiator {
                                    model: GeoMapProvider.availableRasterMaps
                                    delegate: CheckDelegate {
                                        required property string modelData

                                        checked: modelData === GeoMapProvider.currentRasterMap
                                        text: modelData

                                        onClicked: {
                                            PlatformAdaptor.vibrateBrief()
                                            layersMenu.close()
                                            GeoMapProvider.currentRasterMap = checked ? modelData : ""
                                            flightMap.clearData()
                                        }
                                    }

                                    onObjectAdded: (index, object) => layersMenu.insertItem(layersMenu.fixedItems + index, object)
                                    onObjectRemoved: (index, object) => layersMenu.removeItem(object)
                                }
                            }

                            NumberAnimation {
                                id: openSideViewAnimation
                                target: Global
                                property: "sideViewHeight"
                                to: 200
                                duration: 200
                            }
                        }

                        Item {
                            Layout.fillHeight: true
                        }
                    }
                }
            }

            ColumnLayout {
                id: cl

                SplitView.minimumHeight: mapBottomInset.implicitHeight

                // Kept in Global, because MapPage reloads this item when settings change.
                // The SplitView handle sets preferredHeight directly, hence the write-back.
                SplitView.preferredHeight: Global.sideViewHeight
                SplitView.onPreferredHeightChanged: Global.sideViewHeight = SplitView.preferredHeight

                DragHandler {
                    target: null

                    // Work around https://bugreports.qt.io/browse/QTBUG-87815
                    enabled: !waypointDescription.visible && !((Global.dialogLoader.item) && (Global.dialogLoader.item as T.Popup).opened)

                    onActiveTranslationChanged: (delta) => Global.sideViewHeight -= delta.y

                    // Auto-close the sideview when the user drags it below the
                    // usable threshold and releases, so it cannot be left in a
                    // tiny, unusable state that still consumes CPU cycles.
                    onActiveChanged: {
                        if (!active && Global.sideViewHeight < root.sideViewMinUsableHeight) {
                            closeSideViewAnimation.running = true
                        }
                    }
                }

                spacing: 0  // Set the spacing between children to 0

                Sideview {
                    Layout.fillWidth: true
                    Layout.fillHeight: true

                    pixelPer10km: flightMap.pixelPer10km

                    MapButton {
                        id: closeSideView

                        anchors.top: parent.top
                        anchors.right: parent.right
                        anchors.topMargin: 4
                        anchors.rightMargin: SafeInsets.right

                        height: northButton.height
                        width: northButton.width
                        icon.height: northButton.icon.height
                        icon.width: northButton.icon.width

                        icon.source: "/icons/material/ic_keyboard_arrow_down.svg"
                        visible: Global.sideViewHeight >= root.sideViewMinUsableHeight

                        onClicked: {
                            PlatformAdaptor.vibrateBrief()
                            closeSideViewAnimation.running = true
                        }

                        NumberAnimation {
                            id: closeSideViewAnimation
                            target: Global
                            property: "sideViewHeight"
                            to: cl.SplitView.minimumHeight
                            duration: 200
                        }
                    }
                }

                // Keeps the map clear of the system navigation bar while the tab
                // bar of the window, which otherwise does that, is hidden (with an
                // approach chart)
                Rectangle {
                    id: mapBottomInset

                    Layout.fillWidth: true
                    implicitHeight: Global.tabBarVisible ? 0 : SafeInsets.bottom
                    color: Global.chromeColor
                }
            }
        }
    }

    WaypointDescription {
        id: waypointDescription
        objectName: "waypointDescription"
    }

    RouteMenu {
        id: routeMenu
    }
}
