import qs
import qs.services
import qs.modules.common
import QtQuick

// How far out a bar that can hide is: it comes out for its own reasons, or with a swipe panel
QtObject {
    id: root

    required property bool autoHide
    // The bar is below a fullscreen window
    required property bool fullscreen
    // Hover or the dock holds the bar out
    required property bool held

    // Super held down holds the bar out
    property bool superShow: false
    readonly property Timer superShowTimer: Timer {
        interval: Config?.options.bar.autoHide.showWhenPressingSuper.delay ?? 100
        onTriggered: root.superShow = true
    }
    readonly property Connections superConnections: Connections {
        target: GlobalStates
        function onSuperDownChanged() {
            if (!Config?.options.bar.autoHide.showWhenPressingSuper.enable) return;
            // The delay is for a hidden bar, which a Super tap must not flash. A bar that is out stays out.
            if (GlobalStates.superDown && root.shown > 0) root.superShow = true;
            else if (GlobalStates.superDown) root.superShowTimer.restart();
            else {
                root.superShowTimer.stop();
                root.superShow = false;
            }
        }
    }

    readonly property bool fullscreenAllows: Config?.options.bar.autoHide.enableOnFullscreen || !fullscreen
    readonly property bool mustShow: (GlobalFocusGrab.enabled || held || superShow) && fullscreenAllows
    // 0 hidden, 1 shown: the bar comes out with the panel that is the most shown
    readonly property real shown: Math.max(ownShown, fullscreenAllows ? SwipePanels.shown : 0)

    // The focus grab is not a reason during a swipe: shown follows the panel itself,
    // so that the bar also follows a swipe that closes the panel
    readonly property bool ownReason: !autoHide || (((GlobalFocusGrab.enabled && !SwipeGesture.following) || held || superShow) && fullscreenAllows)
    // Shown fraction of the bar without the panels
    property real ownShown: 0
    readonly property NumberAnimation ownShownAnimation: NumberAnimation {
        target: root
        property: "ownShown"
        duration: Appearance.animation.elementMoveFast.duration
        easing.type: Appearance.animation.elementMoveFast.type
        easing.bezierCurve: Appearance.animation.elementMoveFast.bezierCurve
    }
    onOwnReasonChanged: {
        ownShownAnimation.stop();
        // From where the bar is: a panel can hold the bar out while ownShown is at 0
        if (ownReason) ownShown = shown;
        ownShownAnimation.to = ownReason ? 1 : 0;
        ownShownAnimation.start();
    }
    Component.onCompleted: {
        ownShownAnimation.stop();
        ownShown = ownReason ? 1 : 0;
    }
}
