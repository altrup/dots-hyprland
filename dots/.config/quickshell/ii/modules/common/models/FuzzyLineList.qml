import qs.modules.common.functions
import QtQuick
import Quickshell
import Quickshell.Io

/**
 * Fuzzy-searchable lines of a text file.
 */
Singleton {
    id: root

    required property string path
    property string lineBeforeData: "" // When set, only the lines after this one are used
    property var list: [] // Not list<var>, which is very slow to iterate when long
    readonly property var preparedEntries: list.map(a => ({
        name: Fuzzy.prepare(`${a}`),
        entry: a
    }))

    function fuzzyQuery(search: string): var {
        return Fuzzy.go(search, preparedEntries, {
            all: true,
            key: "name"
        }).map(r => r.obj.entry);
    }

    function load() {
        fileView.reload()
    }

    function updateList(fileContent) {
        const lines = fileContent.split("\n")
        const dataIndex = root.lineBeforeData ? lines.indexOf(root.lineBeforeData) : -1
        if (root.lineBeforeData && dataIndex === -1) {
            console.warn(`No data section found in ${root.path}`)
            return
        }
        root.list = lines.slice(dataIndex + 1).map(line => line.trim()).filter(line => line !== "")
    }

    FileView {
        id: fileView
        path: Qt.resolvedUrl(root.path)
        onLoadedChanged: root.updateList(fileView.text())
    }
}
