import qs.modules.common
import "layouts.js" as Layouts
import QtQuick
import QtQuick.Layouts

Item {
    id: root    
    property var layouts: Layouts.byName
    property var activeLayoutName: (layouts.hasOwnProperty(Config.options?.osk.layout)) 
        ? Config.options?.osk.layout 
        : Layouts.defaultLayout
    property var currentLayout: layouts[activeLayoutName]
    readonly property real keyGap: 5 // Visible space between keys

    implicitWidth: keyRows.implicitWidth - keyGap
    implicitHeight: keyRows.implicitHeight - keyGap

    ColumnLayout {
        id: keyRows
        anchors.fill: parent
        anchors.margins: -keyGap / 2
        spacing: 0 // Each key holds half of the gap around it, so a press in the gap goes to the nearest key

        Repeater {
            model: root.currentLayout.keys

            delegate: RowLayout {
                id: keyRow
                required property var modelData
                spacing: 0
                
                Repeater {
                    model: modelData
                    // A normal key looks like this: {label: "a", labelShift: "A", shape: "normal", keycode: 30, type: "normal"}
                    delegate: OskKey { 
                        required property var modelData
                        keyData: modelData
                        gap: root.keyGap
                    }
                }
            }
        }
    }
}
