pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Hyprland

// One panel that SwipeGesture moves. Declare it where it lives as long as the shell:
// a swipe must find the track before the panel loads.
QtObject {
    id: track

    // Qt.Horizontal or Qt.Vertical
    required property int orientation
    // Sign of the finger movement that opens the panel: 1 right or down, -1 left or up,
    // 0 for a panel that a swipe toggles, whichever way the fingers go
    property int openDirection: 0
    // Open state of the panel. A swipe does not write it: it asks through released().
    property bool open: false
    // A swipe that starts less than this time (ms) after the panel closed by something else is ignored
    property int ignoreAfterClose: 0
    signal released(bool opens)

    // Shown fraction of the panel: 0 hidden, 1 open
    property real shown: SwipeGesture.following ? pos : target
    // A swipe shows the panel before it counts as open, and the slide out outlasts it
    readonly property bool visible: open || shown > 0
    // Where the panel goes: the finger position during a swipe, else its open or closed end
    readonly property real target: SwipeGesture.orientation === orientation && active ? drag : (open ? 1 : 0)

    // State of the swipe and of the spring, owned by SwipeGesture
    property bool active: true
    // The panel was closed at the start of the swipe
    property bool opening: true
    property real start: 0
    property real drag: 0
    property real pos: 0
    // Shown fraction per second
    property real vel: 0
    // Date.now() of the last time the panel closed by something other than a swipe
    property real closedAt: 0

    PanelSettle on shown {}

    // Screen for the window of the panel: the focused one. It does not change while the panel
    // is visible, because a window that changes its screen is mapped again.
    property ShellScreen screen: null
    Binding on screen {
        when: !track.visible
        value: Quickshell.screens.find(s => s.name === Hyprland.focusedMonitor?.name) ?? null
        restoreMode: Binding.RestoreNone
    }

    // orientation is still set while the end of a swipe closes the panel
    onOpenChanged: if (!open && SwipeGesture.orientation === 0) closedAt = Date.now()

    Component.onCompleted: SwipeGesture.register(track)
}
