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
    // A touch outside the open overview dismisses it, and can then become a swipe that must not
    // open the overview again. Shorter than hyprgrass's long_press_delay, the limit for such a swipe:
    // a touch that rests longer than this (ms) before it moves is rare, and a new swipe must not wait.
    readonly property int dismissSwipeWindow: 200
    // Settle times (ms) of a keybind toggle
    readonly property int openDuration: 270
    readonly property int closeDuration: 240
    // Rate (1/s) of the critically damped spring that moves the panels during a swipe and its
    // settle. Higher keeps a panel closer to the fingers. Lower hides more of the slowdown of
    // fingers that lift off, which would show as a dip in speed before the settle.
    readonly property real followRate: 60

    // Where each panel goes: the finger position during a swipe, else its open or closed end
    readonly property real targetLeft: axis === "h" && leftActive ? dragLeft : (GlobalStates.sidebarLeftOpen ? 1 : 0)
    readonly property real targetRight: axis === "h" && rightActive ? dragRight : (GlobalStates.sidebarRightOpen ? 1 : 0)
    readonly property real targetOverview: axis === "v" ? dragOverview : (GlobalStates.overviewOpen ? 1 : 0)
    // Shown fraction of each panel: 0 hidden, 1 open
    property real leftShown: following ? posLeft : targetLeft
    property real rightShown: following ? posRight : targetRight
    property real overviewShown: following ? posOverview : targetOverview
    // A swipe shows the overview panel before it counts as open, and the slide out outlasts it
    readonly property bool overviewVisible: GlobalStates.overviewOpen || overviewShown > 0
    // The workspace grid hides behind the search bar while there is a query
    property real searchClear: LauncherSearch.query === "" ? 1 : 0
    readonly property real overviewGridShown: overviewShown * searchClear

    // Axis of the swipe with fingers down: "h", "v", or "" for none
    property string axis: ""
    // The spring moves the panels: from the start of a swipe until they rest after its release
    property bool following: false
    property real posLeft: 0
    property real posRight: 0
    property real posOverview: 0
    // Shown fraction per second
    property real velLeft: 0
    property real velRight: 0
    property real velOverview: 0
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

    // A closed sidebar stays out of the swipe while the other one is open, so one swipe
    // moves one notch along [right] <- none -> [left]. Set from the open state and not from
    // the shown fraction: a sidebar that is still sliding shut does not block the other one.
    property bool leftActive: true
    property bool rightActive: true

    // Keybind toggles decelerate in and accelerate out, as Hyprland's layer animations and the
    // theme's enter/exit do
    component Settle: Behavior {
        id: settle
        enabled: !root.following
        // targetValue and not the open state: it is set before the animation starts
        readonly property bool opening: targetValue > 0.5
        NumberAnimation {
            duration: settle.opening ? root.openDuration : root.closeDuration
            easing.type: Easing.BezierSpline
            easing.bezierCurve: settle.opening ? Appearance.animationCurves.emphasizedDecel : Appearance.animationCurves.emphasizedAccel
        }
    }
    Settle on leftShown {}
    Settle on rightShown {}
    Settle on overviewShown {}
    Settle on searchClear {
        // A query set before the overview opens must not show the grid on its way out
        enabled: !root.following && root.overviewShown > 0
    }

    FrameAnimation {
        running: root.following
        onTriggered: root.step(frameTime)
    }

    // Exact step of a critically damped spring: stable for any dt, and its speed has no jumps
    // when the target changes from the fingers to the open or closed end
    function spring(pos, vel, target, dt) {
        const offset = pos - target;
        const c = vel + followRate * offset;
        const decay = Math.exp(-followRate * dt);
        const next = target + (offset + c * dt) * decay;
        // A fast release can carry the panel past its end
        if (next <= 0 || next >= 1) return [Math.max(0, Math.min(1, next)), 0];
        return [next, (vel - followRate * c * dt) * decay];
    }

    function step(dt) {
        [posLeft, velLeft] = spring(posLeft, velLeft, targetLeft, dt);
        [posRight, velRight] = spring(posRight, velRight, targetRight, dt);
        [posOverview, velOverview] = spring(posOverview, velOverview, targetOverview, dt);
        const resting = (pos, vel, target) => Math.abs(pos - target) < 0.001 && Math.abs(vel) < 0.01;
        if (axis === "" && resting(posLeft, velLeft, targetLeft) && resting(posRight, velRight, targetRight)
                && resting(posOverview, velOverview, targetOverview))
            following = false;
    }

    function start(newAxis, timeMs) {
        if (newAxis === "v" && Date.now() - overviewClosedAt < dismissSwipeWindow) return;
        leftActive = GlobalStates.sidebarLeftOpen || !GlobalStates.sidebarRightOpen;
        rightActive = GlobalStates.sidebarRightOpen || !GlobalStates.sidebarLeftOpen;
        // A swipe that starts during the settle of the last one keeps the panels' speed
        if (!following) {
            posLeft = leftShown;
            posRight = rightShown;
            posOverview = overviewShown;
            velLeft = velRight = velOverview = 0;
            following = true;
        }
        startLeft = dragLeft = posLeft;
        startRight = dragRight = posRight;
        startOverview = dragOverview = posOverview;
        overviewOpening = !GlobalStates.overviewOpen;
        travel = 0;
        startTime = timeMs;
        samples = [];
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
        const opens = (shown, direction) => Math.abs(v) > flickSpeed ? v * direction > 0 : shown > 0.5;
        if (axis === "v") {
            GlobalStates.overviewOpen = opens(dragOverview, (overviewOpening ? 1 : -1) * Math.sign(travel));
        } else {
            if (leftActive) GlobalStates.sidebarLeftOpen = opens(dragLeft, 1);
            if (rightActive) GlobalStates.sidebarRightOpen = opens(dragRight, -1);
        }
        axis = "";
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
