import qs.modules.common
import QtQuick

// Keybind toggles decelerate in and accelerate out, as Hyprland's layer animations and the
// theme's enter/exit do. A swipe moves the value with its spring and not with this.
Behavior {
    id: settle
    enabled: !SwipeGesture.following
    // targetValue and not the open state: it is set before the animation starts
    readonly property bool opening: targetValue > 0.5
    NumberAnimation {
        duration: settle.opening ? SwipeGesture.openDuration : SwipeGesture.closeDuration
        easing.type: Easing.BezierSpline
        easing.bezierCurve: settle.opening ? Appearance.animationCurves.emphasizedDecel : Appearance.animationCurves.emphasizedAccel
    }
}
