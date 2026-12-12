import qs
import qs.services
import qs.modules.common
import qs.modules.common.widgets
import Qt.labs.synchronizer
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland

Scope {
    id: overviewScope
    property bool dontAutoCancelSearch: false
    // The workspace grid hides behind the search bar while there is a query
    property real searchClear: LauncherSearch.query === "" ? 1 : 0
    readonly property real gridShown: SwipePanels.overview.shown * searchClear
    PanelSettle on searchClear {
        // A query set before the overview opens must not show the grid on its way out
        enabled: !SwipeGesture.following && SwipePanels.overview.shown > 0
    }

    PanelWindow {
        id: panelWindow
        property string searchingText: ""
        readonly property HyprlandMonitor monitor: Hyprland.monitorFor(panelWindow.screen)
        property bool monitorIsFocused: (Hyprland.focusedMonitor?.id == monitor?.id)
        // Always mapped: to map the surface at the start of a swipe delays its first two frames
        screen: SwipePanels.overview.screen
        // The compositor closes the surface when its monitor goes away, which hides the window
        onVisibleChanged: if (!visible) Qt.callLater(() => visible = true)
        Connections {
            target: SwipePanels.overview
            function onVisibleChanged() {
                // Opened by a swipe: the open handler below, which clears the last search, runs only on release
                if (SwipePanels.overview.visible && !GlobalStates.overviewOpen) searchWidget.cancelSearch();
            }
        }

        WlrLayershell.namespace: "quickshell:overview"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: GlobalStates.overviewOpen ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
        color: "transparent"

        // The rest geometry and not the items: an item region includes the item's transform,
        // but does not update when the transform changes
        mask: Region {
            readonly property bool on: GlobalStates.overviewOpen
            x: columnLayout.x
            y: columnLayout.y
            width: on ? columnLayout.width : 0
            height: on ? columnLayout.height : 0
            Region {
                readonly property bool on: GlobalStates.overviewOpen && overviewScope.searchClear === 1
                x: overviewLoader.x
                y: overviewLoader.y
                width: on ? overviewLoader.width : 0
                height: on ? overviewLoader.height : 0
            }
        }

        anchors {
            top: true
            bottom: true
            left: true
            right: true
        }

        Connections {
            target: GlobalStates
            function onOverviewOpenChanged() {
                if (!GlobalStates.overviewOpen) {
                    searchWidget.disableExpandAnimation();
                    overviewScope.dontAutoCancelSearch = false;
                    GlobalFocusGrab.dismiss();
                } else {
                    if (!overviewScope.dontAutoCancelSearch) {
                        searchWidget.cancelSearch();
                    }
                    GlobalFocusGrab.addDismissable(panelWindow);
                }
            }
        }
        Connections {
            target: GlobalFocusGrab
            function onDismissed() {
                GlobalStates.overviewOpen = false;
            }
        }
        implicitWidth: columnLayout.implicitWidth
        implicitHeight: columnLayout.implicitHeight

        function setSearchingText(text) {
            searchWidget.setSearchingText(text);
            searchWidget.focusFirstItem();
        }

        // Outside the column, so that the search results do not push it down
        Loader {
            id: overviewLoader
            anchors.horizontalCenter: parent.horizontalCenter
            y: columnLayout.y + searchWidget.collapsedHeight + columnLayout.spacing
            visible: SwipePanels.overview.visible
            active: SwipePanels.overview.visible && (Config?.options.overview.enable ?? true) && overviewScope.searchClear > 0
            width: active ? implicitWidth : 0
            height: active ? implicitHeight : 0

            // The overview grows out from behind the search bar, from the bar's size to its own
            function grow(barSize, ownSize) {
                const shown = overviewScope.gridShown;
                return ownSize > 0 ? shown + (1 - shown) * barSize / ownSize : 1;
            }
            transform: [
                Scale {
                    origin.x: overviewLoader.width / 2
                    origin.y: Appearance.sizes.elevationMargin
                    xScale: overviewLoader.grow(searchWidget.background.width, overviewLoader.width - Appearance.sizes.elevationMargin * 2)
                    yScale: overviewLoader.grow(searchWidget.barHeight, overviewLoader.height - Appearance.sizes.elevationMargin * 2)
                },
                Translate {
                    y: columnSlide.y - (1 - overviewScope.gridShown) * (overviewLoader.y - columnLayout.y)
                }
            ]
            sourceComponent: OverviewWidget {
                screen: panelWindow.screen
            }
        }

        Column {
            id: columnLayout
            visible: SwipePanels.overview.visible
            anchors {
                horizontalCenter: parent.horizontalCenter
                top: parent.top
            }
            // The search bar slides in from above the screen
            transform: Translate {
                id: columnSlide
                y: -(1 - SwipePanels.overview.shown) * (columnLayout.y + searchWidget.height)
            }
            spacing: -8

            Keys.onPressed: event => {
                if (event.key === Qt.Key_Escape) {
                    GlobalStates.overviewOpen = false;
                }
            }

            SearchWidget {
                id: searchWidget
                anchors.horizontalCenter: parent.horizontalCenter
                Synchronizer on searchingText {
                    property alias source: panelWindow.searchingText
                }
            }
        }
    }

    function toggleClipboard() {
        if (GlobalStates.overviewOpen && overviewScope.dontAutoCancelSearch) {
            GlobalStates.overviewOpen = false;
            return;
        }
        overviewScope.dontAutoCancelSearch = true;
        panelWindow.setSearchingText(Config.options.search.prefix.clipboard);
        GlobalStates.overviewOpen = true;
    }

    function toggleEmojis() {
        if (GlobalStates.overviewOpen && overviewScope.dontAutoCancelSearch) {
            GlobalStates.overviewOpen = false;
            return;
        }
        overviewScope.dontAutoCancelSearch = true;
        panelWindow.setSearchingText(Config.options.search.prefix.emojis);
        GlobalStates.overviewOpen = true;
    }

    IpcHandler {
        target: "search"

        function toggle() {
            GlobalStates.overviewOpen = !GlobalStates.overviewOpen;
        }
        function toggleIfTap() {
            if (GlobalStates.superWasTapped()) toggle();
        }
        function workspacesToggle() {
            GlobalStates.overviewOpen = !GlobalStates.overviewOpen;
        }
        function close() {
            GlobalStates.overviewOpen = false;
        }
        function open() {
            GlobalStates.overviewOpen = true;
        }
        function toggleReleaseInterrupt() {
            GlobalStates.superReleaseMightTrigger = false;
        }
        function clipboardToggle() {
            overviewScope.toggleClipboard();
        }
    }

    GlobalShortcut {
        name: "searchToggle"
        description: "Toggles search on press"

        onPressed: {
            GlobalStates.overviewOpen = !GlobalStates.overviewOpen;
        }
    }
    GlobalShortcut {
        name: "overviewWorkspacesClose"
        description: "Closes overview on press"

        onPressed: {
            GlobalStates.overviewOpen = false;
        }
    }
    GlobalShortcut {
        name: "overviewWorkspacesToggle"
        description: "Toggles overview on press"

        onPressed: {
            GlobalStates.overviewOpen = !GlobalStates.overviewOpen;
        }
    }
    GlobalShortcut {
        name: "searchToggleRelease"
        description: "Toggles search on release"

        onPressed: {
            GlobalStates.superReleaseMightTrigger = true;
        }

        onReleased: {
            if (!GlobalStates.superReleaseMightTrigger) {
                GlobalStates.superReleaseMightTrigger = true;
                return;
            }
            GlobalStates.overviewOpen = !GlobalStates.overviewOpen;
        }
    }
    GlobalShortcut {
        name: "searchToggleReleaseInterrupt"
        description: "Interrupts possibility of search being toggled on release. " + "This is necessary because GlobalShortcut.onReleased in quickshell triggers whether or not you press something else while holding the key. " + "To make sure this works consistently, use binditn = MODKEYS, catchall in an automatically triggered submap that includes everything."

        onPressed: {
            GlobalStates.superReleaseMightTrigger = false;
        }
    }
    GlobalShortcut {
        name: "overviewClipboardToggle"
        description: "Toggle clipboard query on overview widget"

        onPressed: {
            overviewScope.toggleClipboard();
        }
    }

    GlobalShortcut {
        name: "overviewEmojiToggle"
        description: "Toggle emoji query on overview widget"

        onPressed: {
            overviewScope.toggleEmojis();
        }
    }
}
