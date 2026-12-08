import qs.modules.common
import qs.services
import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
pragma Singleton
pragma ComponentBehavior: Bound

Singleton {
    id: root
    property var bars: ({})
    property int barUpdater: 0
    property var docks: ({})
    property int dockUpdater: 0
    property bool barOpen: true
    property bool crosshairOpen: false
    property bool sidebarLeftOpen: false
    property bool sidebarLeftExtended: false
    property bool sidebarRightOpen: false
    property bool mediaControlsOpen: false
    property bool osdBrightnessOpen: false
    property bool osdVolumeOpen: false
    property bool oskOpen: false
    property bool overlayOpen: false
    property bool overviewOpen: false
    property bool regionSelectorOpen: false
    property bool searchOpen: false
    property bool screenLocked: false
    property bool screenLockContainsCharacters: false
    property bool screenUnlockFailed: false
    property bool screenTranslatorOpen: false
    property bool sessionOpen: false
    property bool superDown: false
    property real superPressTime: 0
    property bool superReleaseMightTrigger: true
    property bool wallpaperSelectorOpen: false
    property bool workspaceShowNumbers: false

    onSidebarRightOpenChanged: {
        if (GlobalStates.sidebarRightOpen) {
            Notifications.timeoutAll();
            Notifications.markAllRead();
        }
    }

    function addBar(screenName, bar) {
        bars[screenName] = bar;
        barUpdater ++;
    }

    function removeBar(screenName) {
        delete bars[screenName];
        barUpdater ++;
    }

    function addDock(screenName, dock) {
        docks[screenName] = dock;
        dockUpdater ++;
    }

    function superWasTapped() {
        return Date.now() - superPressTime < Config.options.bar.workspaces.showNumberDelay;
    }

    function removeDock(screenName) {
        delete docks[screenName];
        dockUpdater ++;
    }

    GlobalShortcut {
        name: "workspaceNumber"
        description: "Hold to show workspace numbers, release to show icons"

        onPressed: {
            root.superDown = true
            root.superPressTime = Date.now()
        }
        onReleased: {
            root.superDown = false
        }
    }
}