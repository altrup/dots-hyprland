pragma Singleton
pragma ComponentBehavior: Bound

import qs
import qs.modules.common
import QtQuick
import Quickshell

// The panels that swipes move, under the names that the gestures in hypr/ call them by
Singleton {
    // Of the panel that is the most shown
    readonly property real shown: Math.max(left.shown, right.shown, overview.shown)
    readonly property bool visible: left.visible || right.visible || overview.visible

    readonly property SwipeTrack left: SwipeTrack {
        name: "sidebarLeft"
        size: GlobalStates.sidebarLeftExtended ? Appearance.sizes.sidebarWidthExtended : Appearance.sizes.sidebarWidth
        openDirection: 1
        open: GlobalStates.sidebarLeftOpen
        onReleased: opens => GlobalStates.sidebarLeftOpen = opens
    }
    readonly property SwipeTrack right: SwipeTrack {
        name: "sidebarRight"
        size: Appearance.sizes.sidebarWidth
        openDirection: -1
        open: GlobalStates.sidebarRightOpen
        onReleased: opens => GlobalStates.sidebarRightOpen = opens
    }
    readonly property SwipeTrack overview: SwipeTrack {
        name: "overview"
        // The grid scales with the screen: this share of its height stands in for the grid's own
        size: (screen?.height ?? 0) * 0.57
        open: GlobalStates.overviewOpen
        // A touch outside the open overview dismisses it, and can then become a swipe that must not
        // open the overview again. Shorter than hyprgrass's long_press_delay, the limit for such a swipe:
        // a touch that rests longer than this before it moves is rare, and a new swipe must not wait.
        ignoreAfterClose: 200
        onReleased: opens => GlobalStates.overviewOpen = opens
    }
}
