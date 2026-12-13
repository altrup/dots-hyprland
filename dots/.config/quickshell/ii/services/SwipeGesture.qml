pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Hyprland

// Finger-following panel swipes, fed by the "shellswipe" events that shell_swipe in
// hypr/hyprland/general.lua puts on Hyprland's event socket:
//   shellswipe start <ms> tracks=<name>,... [toggle=1] [unit=px]
//   shellswipe update <ms> <millionths of the delta>
//   shellswipe end <ms>
// Moves the SwipeTrack objects that the start names. A delta is a fraction of a full open
// or close, or with unit=px screen pixels, which each track measures against its own size.
Singleton {
    id: root

    // Release speed (full opens/s) above which the flick direction decides, whatever the position
    readonly property real flickSpeed: 4 / 3
    // Time (ms) before the release over which the release speed is measured. A finger slows
    // down as it lifts off a touchscreen, so the last few updates alone read as a stop.
    readonly property int velocityWindow: 100
    // Travel from the start point (share of a full open) after which the swipe locks to its direction
    readonly property real lockDistance: 1 / 30
    // Settle times (ms) of a keybind toggle
    readonly property int openDuration: 270
    readonly property int closeDuration: 240
    // Rate (1/s) of the critically damped spring that moves the panels during a swipe and its
    // settle. Higher keeps a panel closer to the fingers. Lower hides more of the slowdown of
    // fingers that lift off, which would show as a dip in speed before the settle.
    readonly property real followRate: 60

    property var tracks: []
    // Fingers are down on a swipe
    property bool swiping: false
    // The deltas of the swipe in progress are screen pixels, not fractions of a full open
    property bool pixels: false
    // Travel for a full open of the longest track of the swipe, in the unit of its deltas.
    // The travel, speed and lock of the swipe are shares of it.
    property real reach: 1
    // The swipe in progress toggles its tracks, whichever way the fingers go
    property bool toggle: false
    // The spring moves the panels: from the start of a swipe until they rest after its release
    property bool following: false
    property real travel: 0
    // Sign of travel that the swipe is locked to, 0 before the lock
    property int lockSign: 0
    property real startTime: 0
    // { t, delta } of each update of the swipe in progress
    property var samples: []

    function register(track) {
        tracks.push(track);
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
        let resting = !swiping;
        for (const t of tracks) {
            [t.pos, t.vel] = spring(t.pos, t.vel, t.target, dt);
            resting = resting && Math.abs(t.pos - t.target) < 0.001 && Math.abs(t.vel) < 0.01;
        }
        if (resting) following = false;
    }

    function openDirection(t) {
        return toggle ? 0 : t.openDirection;
    }

    // Travel for a full open of a track, in the unit of the deltas
    function full(t) {
        return pixels ? t.size : 1;
    }

    function start(timeMs, names, newPixels, newToggle) {
        for (const n of names) {
            const track = tracks.find(t => t.name === n);
            if (!track) console.warn(`[SwipeGesture] No track named "${n}"`);
            else if (newPixels && track.size <= 0) console.warn(`[SwipeGesture] Track "${n}" has no size for a swipe in pixels`);
        }
        const candidates = tracks.filter(t => names.includes(t.name) && (!newPixels || t.size > 0));
        const anyOpen = candidates.some(t => t.open);
        const now = Date.now();
        // A closed track stays out of the swipe while another one of its tracks is open, so one
        // swipe moves one notch. Set from the open state and not from the shown fraction:
        // a panel that is still sliding shut does not block the other one.
        const taking = candidates.filter(t => (t.open || !anyOpen) && now - t.closedAt >= t.ignoreAfterClose);
        if (taking.length === 0) return;
        // A swipe that starts during the settle of the last one keeps the panels' speed
        if (!following) {
            for (const t of tracks) {
                t.pos = t.shown;
                t.vel = 0;
            }
            following = true;
        }
        for (const t of tracks) {
            t.active = taking.includes(t);
            t.start = t.drag = t.pos;
            t.opening = !t.open;
        }
        travel = 0;
        lockSign = 0;
        startTime = timeMs;
        samples = [];
        pixels = newPixels;
        reach = Math.max(...taking.map(full));
        toggle = newToggle;
        swiping = true;
    }

    // delta is positive to the right or down
    function update(timeMs, delta) {
        if (!swiping) return;
        delta /= reach;
        // The first update comes with the start and holds travel from before it
        if (timeMs > startTime) samples.push({ t: timeMs, delta });
        travel = Math.max(-1, Math.min(1, travel + delta));
        // Travel past lockDistance locks the swipe to its direction and to the
        // tracks which that direction moves. Fingers that go back stop at the start point:
        // they undo the swipe, and do not move another panel.
        if (lockSign === 0 && Math.abs(travel) > lockDistance) {
            const sign = Math.sign(travel);
            const moves = t => openDirection(t) === 0 || (openDirection(t) * sign > 0 ? t.start < 1 : t.start > 0);
            const taking = tracks.filter(t => t.active);
            // No lock in a direction that moves nothing, or the swipe could not go the other way
            if (taking.some(moves)) {
                lockSign = sign;
                for (const t of taking) t.active = moves(t);
            }
        }
        if (lockSign !== 0) travel = lockSign > 0 ? Math.max(0, travel) : Math.min(0, travel);
        for (const t of tracks) {
            if (!t.active) continue;
            const d = travel * reach / full(t);
            const along = openDirection(t) === 0 ? (t.opening ? 1 : -1) * Math.abs(d) : openDirection(t) * d;
            t.drag = Math.max(0, Math.min(1, t.start + along));
        }
    }

    function end(timeMs) {
        if (!swiping) return;
        // Fingers that rest before they lift leave the window empty: not a flick
        const elapsed = Math.min(velocityWindow, timeMs - startTime);
        const moved = samples.reduce((sum, s) => s.t > timeMs - velocityWindow ? sum + s.delta : sum, 0);
        const v = elapsed > 0 ? 1000 * moved / elapsed : 0;
        for (const t of tracks) {
            if (!t.active) continue;
            let opens = t.drag > 0.5;
            if (Math.abs(v) > flickSpeed) {
                // A flick back to the start point undoes the swipe
                if (v * lockSign < 0) opens = !t.opening;
                else if (openDirection(t) !== 0) opens = v * openDirection(t) > 0;
                else if (lockSign !== 0) opens = t.opening;
            }
            t.released(opens);
        }
        swiping = false;
    }

    Connections {
        target: Hyprland
        function onRawEvent(event) {
            if (event.name !== "custom") return;
            const [tag, phase, timeMs, ...rest] = event.data.split(" ");
            if (tag !== "shellswipe") return;
            if (phase === "start") {
                const opts = {};
                for (const word of rest) {
                    const [key, value] = word.split("=");
                    opts[key] = value;
                }
                root.start(Number(timeMs), (opts.tracks ?? "").split(","), opts.unit === "px", opts.toggle === "1");
            } else if (phase === "update") root.update(Number(timeMs), Number(rest[0]) / 1e6);
            else if (phase === "end") root.end(Number(timeMs));
        }
    }
}
