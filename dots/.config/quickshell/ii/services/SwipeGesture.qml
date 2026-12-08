pragma Singleton
pragma ComponentBehavior: Bound

import qs
import qs.modules.common
import QtQuick
import Quickshell
import Quickshell.Hyprland

// Finger-following panel swipes, fed by the "shellswipe" events that the 3-finger
// hl.gesture calls in hypr/custom/general.lua put on Hyprland's event socket.
// Horizontal swipes move the sidebars, vertical swipes move the overview.
Singleton {
    id: root

    // Touchpad travel (libinput px) for a full open or close
    readonly property real swipeDistance: 300
    // Release speed (px/s) above which the flick direction decides, whatever the position
    readonly property real flickSpeed: 400
    // Time (ms) before the release over which the release speed is measured. A finger slows
    // down as it lifts off a touchscreen, so the last few updates alone read as a stop.
    readonly property int velocityWindow: 100
    // A touch outside the open overview dismisses it, and can then become a swipe. Such a swipe
    // starts within hyprgrass's long_press_delay (ms) of the touch; it must not open the overview again.
    readonly property int dismissSwipeWindow: 500
    // Settle times (ms), for swipe release and keybind
    readonly property int openDuration: 270
    readonly property int closeDuration: 240
    // Settle time (ms) after a swipe release, and its lower limit for a fast flick
    readonly property int releaseDuration: 300
    readonly property int minReleaseDuration: 100

    // Shown fraction of each panel: 0 hidden, 1 open
    property real leftShown: axis === "h" && leftActive ? dragLeft : (GlobalStates.sidebarLeftOpen ? 1 : 0)
    property real rightShown: axis === "h" && rightActive ? dragRight : (GlobalStates.sidebarRightOpen ? 1 : 0)
    property real overviewShown: axis === "v" ? dragOverview : (GlobalStates.overviewOpen ? 1 : 0)
    // A swipe shows the overview panel before it counts as open, and the slide out outlasts it
    readonly property bool overviewVisible: GlobalStates.overviewOpen || overviewShown > 0
    // The workspace grid hides behind the search bar while there is a query
    property real searchClear: LauncherSearch.query === "" ? 1 : 0
    readonly property real overviewGridShown: overviewShown * searchClear

    // Axis of the swipe in progress: "h", "v", or "" for none
    property string axis: ""
    // Separate from axis so that it is already set when the bindings above re-evaluate
    property bool animate: true
    property real dragLeft: 0
    property real dragRight: 0
    property real startLeft: 0
    property real startRight: 0
    property real dragOverview: 0
    property real startOverview: 0
    // A vertical swipe toggles the overview, whichever way the fingers go
    property bool overviewOpening: true
    property real travel: 0
    property real startTime: 0
    // { t, delta } of each update of the swipe in progress
    property var samples: []
    // Date.now() of the last time the overview closed by something other than a swipe
    property real overviewClosedAt: 0
    // { ms, y1 } of a settle that continues at the release speed, set only while end() starts
    // the settle. null: standard settle.
    property var releaseLeft: null
    property var releaseRight: null
    property var releaseOverview: null

    // A closed sidebar stays out of the swipe while the other one is open, so one swipe
    // moves one notch along [right] <- none -> [left]. Set from the open state and not from
    // the shown fraction: a sidebar that is still sliding shut does not block the other one.
    property bool leftActive: true
    property bool rightActive: true

    // Decelerate in, accelerate out, as Hyprland's layer animations and the theme's enter/exit do.
    // After a swipe release, continue from the release speed in both directions.
    component Settle: Behavior {
        id: settle
        property var release: null
        enabled: root.animate
        // targetValue and not the open state: it is set before the animation starts
        readonly property bool opening: targetValue > 0.5
        NumberAnimation {
            duration: settle.release ? settle.release.ms : (settle.opening ? root.openDuration : root.closeDuration)
            easing.type: Easing.BezierSpline
            easing.bezierCurve: settle.release ? [1 / 3, settle.release.y1, 2 / 3, 1, 1, 1]
                : (settle.opening ? Appearance.animationCurves.emphasizedDecel : Appearance.animationCurves.emphasizedAccel)
        }
    }
    Settle on leftShown {
        release: root.releaseLeft
    }
    Settle on rightShown {
        release: root.releaseRight
    }
    Settle on overviewShown {
        release: root.releaseOverview
    }
    Settle on searchClear {}

    function start(newAxis, timeMs) {
        if (newAxis === "v" && Date.now() - overviewClosedAt < dismissSwipeWindow) return;
        leftActive = GlobalStates.sidebarLeftOpen || !GlobalStates.sidebarRightOpen;
        rightActive = GlobalStates.sidebarRightOpen || !GlobalStates.sidebarLeftOpen;
        startLeft = dragLeft = leftShown;
        startRight = dragRight = rightShown;
        startOverview = dragOverview = overviewShown;
        overviewOpening = !GlobalStates.overviewOpen;
        travel = 0;
        startTime = timeMs;
        samples = [];
        animate = false;
        axis = newAxis;
    }

    // delta is positive to the right ("h") or down ("v")
    function update(timeMs, delta) {
        if (axis === "") return;
        // The first update comes with the start and holds travel from before it
        if (timeMs > startTime) samples.push({ t: timeMs, delta });
        travel = Math.max(-swipeDistance, Math.min(swipeDistance, travel + delta));
        const d = travel / swipeDistance;
        const clamp = v => Math.max(0, Math.min(1, v));
        if (axis === "v") {
            dragOverview = clamp(startOverview + (overviewOpening ? 1 : -1) * Math.abs(d));
            return;
        }
        if (leftActive) dragLeft = clamp(startLeft + d);
        if (rightActive) dragRight = clamp(startRight - d);
    }

    function end(timeMs) {
        if (axis === "") return;
        // Fingers that rest before they lift leave the window empty: not a flick
        const elapsed = Math.min(velocityWindow, timeMs - startTime);
        const moved = samples.reduce((sum, s) => s.t > timeMs - velocityWindow ? sum + s.delta : sum, 0);
        const v = elapsed > 0 ? 1000 * moved / elapsed : 0;
        // direction: sign of finger movement that opens the panel
        const settle = (shown, direction) => {
            const speed = v * direction / swipeDistance; // shown fraction per second
            const open = Math.abs(v) > flickSpeed ? speed > 0 : shown > 0.5;
            const remaining = (open ? 1 : 0) - shown;
            // Release speed toward the target, per remaining distance (1/s). 0 if the fingers moved away from it.
            const toward = remaining ? Math.max(0, speed / remaining) : 0;
            // The curve (1/3, y1) (2/3, 1) starts at 3 * y1 times its mean speed and ends at rest.
            // y1 makes it start at the release speed; a flick too fast for that shortens the settle.
            const ms = Math.max(minReleaseDuration, Math.min(releaseDuration, 3000 / toward));
            return { open, release: { ms, y1: Math.min(1, toward * ms / 3000) } };
        };
        if (axis === "v") {
            const overview = settle(dragOverview, (overviewOpening ? 1 : -1) * Math.sign(travel));
            GlobalStates.overviewOpen = overview.open;
            releaseOverview = overview.release;
        } else {
            if (leftActive) {
                const left = settle(dragLeft, 1);
                GlobalStates.sidebarLeftOpen = left.open;
                releaseLeft = left.release;
            }
            if (rightActive) {
                const right = settle(dragRight, -1);
                GlobalStates.sidebarRightOpen = right.open;
                releaseRight = right.release;
            }
        }
        animate = true;
        axis = "";
        releaseLeft = releaseRight = releaseOverview = null;
    }

    Connections {
        target: GlobalStates
        function onOverviewOpenChanged() {
            // axis is still set while end() closes the overview
            if (!GlobalStates.overviewOpen && root.axis === "") root.overviewClosedAt = Date.now();
        }
    }

    Connections {
        target: Hyprland
        function onRawEvent(event) {
            if (event.name !== "custom") return;
            const [tag, axis, phase, timeMs, delta] = event.data.split(" ");
            if (tag !== "shellswipe") return;
            if (phase === "start") root.start(axis, Number(timeMs));
            else if (phase === "update") root.update(Number(timeMs), Number(delta) / 100);
            else if (phase === "end") root.end(Number(timeMs));
        }
    }
}
