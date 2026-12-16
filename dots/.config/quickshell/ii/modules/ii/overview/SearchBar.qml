pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import qs
import qs.services
import qs.modules.common
import qs.modules.common.widgets
import qs.modules.common.functions

RowLayout {
    id: root
    spacing: 6
    property alias searchInput: searchInput
    property string searchingText
    // The keys act on this list while the field keeps the focus
    property ListView activeList

    function forceFocus() {
        searchInput.forceActiveFocus();
    }

    property bool modesOpen: false
    readonly property list<var> modes: [
        { prefix: Config.options.search.prefix.app, name: Translation.tr("Apps"), icon: "apps", shape: MaterialShape.Shape.Clover4Leaf },
        { prefix: Config.options.search.prefix.clipboard, name: Translation.tr("Clipboard"), icon: "content_paste_search", shape: MaterialShape.Shape.Gem },
        { prefix: Config.options.search.prefix.emojis, name: Translation.tr("Emojis"), icon: "add_reaction", shape: MaterialShape.Shape.Sunny },
        { prefix: Config.options.search.prefix.symbols, name: Translation.tr("Symbols"), icon: "emoji_symbols", shape: MaterialShape.Shape.Flower },
        { prefix: Config.options.search.prefix.action, name: Translation.tr("Actions"), icon: "settings_suggest", shape: MaterialShape.Shape.Pill },
        { prefix: Config.options.search.prefix.math, name: Translation.tr("Math"), icon: "calculate", shape: MaterialShape.Shape.PuffyDiamond },
        { prefix: Config.options.search.prefix.shellCommand, name: Translation.tr("Commands"), icon: "terminal", shape: MaterialShape.Shape.PixelCircle },
        { prefix: Config.options.search.prefix.webSearch, name: Translation.tr("Web"), icon: "travel_explore", shape: MaterialShape.Shape.SoftBurst },
    ]
    readonly property var activeMode: modes.find(mode => root.searchingText.startsWith(mode.prefix)) ?? null

    function toggleModes() {
        // The field keeps the text of the last search after the query is cleared
        searchInput.text = LauncherSearch.query;
        root.modesOpen = !root.modesOpen;
        root.forceFocus();
    }

    function selectMode(mode) {
        LauncherSearch.ensurePrefix(mode.prefix === root.activeMode?.prefix ? "" : mode.prefix);
        searchInput.text = LauncherSearch.query;
        root.modesOpen = false;
        root.forceFocus();
    }

    onSearchingTextChanged: root.modesOpen = false

    Keys.onDownPressed: {
        root.forceFocus();
        if (root.searchingText === "" && !root.modesOpen)
            root.toggleModes();
        root.activeList?.incrementCurrentIndex();
    }
    Keys.onUpPressed: {
        root.forceFocus();
        if (root.modesOpen && root.activeList?.currentIndex === 0)
            root.activeList.currentIndex = -1;
        else
            root.activeList?.decrementCurrentIndex();
    }

    ToolbarButton {
        id: modeButton
        implicitWidth: height
        Layout.topMargin: 4
        Layout.bottomMargin: 4
        topInset: 3
        bottomInset: 3
        leftInset: 3
        rightInset: 3
        toggled: root.modesOpen
        rippleEnabled: false
        onClicked: root.toggleModes()

        StyledToolTip {
            text: Translation.tr("Search modes")
        }

        contentItem: MaterialSymbol {
            anchors.centerIn: parent
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
            iconSize: Appearance.font.pixelSize.huge
            text: root.activeMode?.icon ?? "search"
            color: modeButton.toggled ? Appearance.colors.colOnPrimary : Appearance.colors.colOnSecondaryContainer
        }

        background: MaterialShape {
            shape: root.activeMode?.shape ?? MaterialShape.Shape.Cookie7Sided
            color: {
                if (modeButton.toggled) {
                    return modeButton.down ? Appearance.colors.colPrimaryActive : modeButton.hovered ? Appearance.colors.colPrimaryHover : Appearance.colors.colPrimary
                } else {
                    return modeButton.down ? Appearance.colors.colSecondaryContainerActive : modeButton.hovered ? Appearance.colors.colSecondaryContainerHover : Appearance.colors.colSecondaryContainer
                }
            }
            Behavior on color {
                animation: Appearance.animation.elementMoveFast.colorAnimation.createObject(this)
            }
        }
    }
    ToolbarTextField { // Search box
        id: searchInput
        Layout.topMargin: 4
        Layout.bottomMargin: 4
        implicitHeight: 40
        focus: GlobalStates.overviewOpen
        font.pixelSize: Appearance.font.pixelSize.small
        placeholderText: Translation.tr("Search, calculate or run")
        implicitWidth: root.searchingText == "" && !root.modesOpen ? Appearance.sizes.searchWidthCollapsed : Appearance.sizes.searchWidth

        Behavior on implicitWidth {
            id: searchWidthBehavior
            // A query set before the overview opens must not widen the bar on its way in
            enabled: !SwipeGesture.following && SwipePanels.overview.shown > 0
            NumberAnimation {
                duration: 300
                easing.type: Appearance.animation.elementMove.type
                easing.bezierCurve: Appearance.animation.elementMove.bezierCurve
            }
        }

        onTextChanged: LauncherSearch.query = text

        onAccepted: {
            if (root.activeList?.currentItem)
                root.activeList.currentItem.clicked();
            else
                root.modesOpen = false;
        }

        Keys.onPressed: event => {
            const item = root.activeList?.currentItem;
            if (!item) return;
            if (event.key === Qt.Key_Tab && !root.modesOpen) {
                searchInput.text = item.itemName;
                event.accepted = true;
            } else if (event.key === Qt.Key_Delete && event.modifiers === Qt.ShiftModifier && searchInput.selectedText === "") {
                // With selected text, Shift+Delete is the cut shortcut of the field
                const deleteAction = item.entry.actions.find(action => action.name == Translation.tr("Delete"));
                if (!deleteAction) return;
                deleteAction.execute();
                event.accepted = true;
            }
        }
    }

    IconToolbarButton {
        Layout.topMargin: 4
        Layout.bottomMargin: 4
        onClicked: {
            GlobalStates.overviewOpen = false;
            Quickshell.execDetached(["qs", "-p", Quickshell.shellPath(""), "ipc", "call", "region", "search"]);
        }
        text: "image_search"
        StyledToolTip {
            text: Translation.tr("Google Lens")
        }
    }

    IconToolbarButton {
        id: songRecButton
        Layout.topMargin: 4
        Layout.bottomMargin: 4
        Layout.rightMargin: 4
        toggled: SongRec.running
        onClicked: SongRec.toggleRunning()
        text: "music_cast"

        StyledToolTip {
            text: Translation.tr("Recognize music")
        }

        colText: toggled ? Appearance.colors.colOnPrimary : Appearance.colors.colOnSurfaceVariant
        background: MaterialShape {
            RotationAnimation on rotation {
                running: songRecButton.toggled
                duration: 12000
                easing.type: Easing.Linear
                loops: Animation.Infinite
                from: 0
                to: 360
            }
            shape: {
                if (songRecButton.down) {
                    return songRecButton.toggled ? MaterialShape.Shape.Circle : MaterialShape.Shape.Square
                } else {
                    return songRecButton.toggled ? MaterialShape.Shape.SoftBurst : MaterialShape.Shape.Circle
                }
            }
            color: {
                if (songRecButton.toggled) {
                    return songRecButton.hovered ? Appearance.colors.colPrimaryHover : Appearance.colors.colPrimary
                } else {
                    return songRecButton.hovered ? Appearance.colors.colSurfaceContainerHigh : ColorUtils.transparentize(Appearance.colors.colSurfaceContainerHigh)
                }
            }
            Behavior on color {
                animation: Appearance.animation.elementMoveFast.colorAnimation.createObject(this)
            }
        }
    }
}
