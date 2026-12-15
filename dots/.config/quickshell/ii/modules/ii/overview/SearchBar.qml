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
    property bool animateWidth: false
    property alias searchInput: searchInput
    property string searchingText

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
            enabled: root.animateWidth
            NumberAnimation {
                duration: 300
                easing.type: Appearance.animation.elementMove.type
                easing.bezierCurve: Appearance.animation.elementMove.bezierCurve
            }
        }

        onTextChanged: LauncherSearch.query = text

        onAccepted: {
            if (root.modesOpen) {
                root.modesOpen = false;
                return;
            }
            if (appResults.count > 0) {
                // Get the first visible delegate and trigger its click
                let firstItem = appResults.itemAtIndex(0);
                if (firstItem && firstItem.clicked) {
                    firstItem.clicked();
                }
            }
        }

        Keys.onPressed: event => {
            if (event.key === Qt.Key_Tab) {
                if (LauncherSearch.results.length === 0) return;
                const tabbedText = LauncherSearch.results[0].name;
                LauncherSearch.query = tabbedText;
                searchInput.text = tabbedText;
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
