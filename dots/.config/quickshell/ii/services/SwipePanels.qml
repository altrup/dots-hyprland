pragma Singleton
pragma ComponentBehavior: Bound

import qs
import QtQuick
import Quickshell

// The panels that 3-finger swipes move: horizontal swipes go one notch along
// [right sidebar] <- none -> [left sidebar], vertical swipes toggle the overview.
Singleton {
    // Of the panel that is the most shown
    readonly property real shown: Math.max(left.shown, right.shown, overview.shown)
    readonly property bool visible: left.visible || right.visible || overview.visible

    readonly property SwipeTrack left: SwipeTrack {
        orientation: Qt.Horizontal
        openDirection: 1
        open: GlobalStates.sidebarLeftOpen
        onReleased: opens => GlobalStates.sidebarLeftOpen = opens
    }
    readonly property SwipeTrack right: SwipeTrack {
        orientation: Qt.Horizontal
        openDirection: -1
        open: GlobalStates.sidebarRightOpen
        onReleased: opens => GlobalStates.sidebarRightOpen = opens
    }
    readonly property SwipeTrack overview: SwipeTrack {
        orientation: Qt.Vertical
        open: GlobalStates.overviewOpen
        // A touch outside the open overview dismisses it, and can then become a swipe that must not
        // open the overview again. Shorter than hyprgrass's long_press_delay, the limit for such a swipe:
        // a touch that rests longer than this before it moves is rare, and a new swipe must not wait.
        ignoreAfterClose: 200
        onReleased: opens => GlobalStates.overviewOpen = opens
    }
}
