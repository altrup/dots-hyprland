import qs.services
import qs.modules.common
import QtQuick

// How far out a bar that can hide is: it comes out for its own reasons, or with a swipe panel
QtObject {
    id: root

    required property bool autoHide
    // The bar is below a fullscreen window
    required property bool fullscreen
    // Hover, the dock or the Super key holds the bar out
    required property bool held

    readonly property bool fullscreenAllows: Config?.options.bar.autoHide.enableOnFullscreen || !fullscreen
    readonly property bool mustShow: (GlobalFocusGrab.enabled || held) && fullscreenAllows
    // 0 hidden, 1 shown: the bar comes out with the panel that is the most shown
    readonly property real shown: Math.max(ownShown, fullscreenAllows ? SwipePanels.shown : 0)

    // The focus grab of a visible panel is not a reason here: shown follows the panel itself,
    // so that the bar also follows a swipe that closes the panel
    readonly property bool ownReason: !autoHide || (((GlobalFocusGrab.enabled && !SwipePanels.visible) || held) && fullscreenAllows)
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
