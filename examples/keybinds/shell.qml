// A dynamic keybindings cheatsheet overlay: reads and live-watches keys.conf in the same folder.
// Run it with:
//
//     waku --config-home examples/keybinds
//     wakuc --config-home examples/keybinds surface toggle keybinds
//
// Or press Alt + / when running with the bundled keys.conf. Escape or a click outside hides it.
pragma ComponentBehavior: Bound
import QtQuick
import Quickshell.Io
import waku

ShellRoot {
    PanelWindow {
        id: root

        name: "keybinds"
        visible: false
        implicitWidth: 760
        implicitHeight: contentCol.implicitHeight + 64
        layer: WlrLayer.Overlay
        keyboardFocus: WlrKeyboardFocus.OnDemand
        dismissOnEscape: true
        dismissOnBlur: true
        hideDelay: 160
        color: "transparent"

        property var leftSections: []
        property var rightSections: []

        onShown: keysFile.reload()

        FileView {
            id: keysFile

            path: Qt.resolvedUrl("keys.conf").toString().replace(/^file:\/\/\//, "")
            preload: true
            watchChanges: true

            onLoaded: root.parseKeys(text())
            onFileChanged: reload()
        }

        function formatKeyToken(tok) {
            const t = tok.trim().toLowerCase();
            const map = {
                "oem_1": ";",
                "oem_2": "/",
                "oem_4": "[",
                "oem_6": "]",
                "oem_plus": "=",
                "oem_minus": "-",
                "oem_comma": ",",
                "oem_period": ".",
                "return": "Enter",
                "alt": "Alt",
                "ctrl": "Ctrl",
                "shift": "Shift",
                "win": "Win",
                "left": "Left",
                "right": "Right",
                "up": "Up",
                "down": "Down"
            };
            if (map[t])
                return map[t];
            if (t.length === 1)
                return t.toUpperCase();
            return t.charAt(0).toUpperCase() + t.slice(1);
        }

        function formatKeys(lhs) {
            return lhs.split("+").map(formatKeyToken).join(" + ");
        }

        function formatDesc(rhs) {
            const exact = {
                "waku:reload": "Reload waku",
                "start \"\" wt": "New Windows Terminal",
                "wakuc surface toggle keybinds": "Toggle this cheatsheet",
                "wakuc wallpaper gallery": "Wallpaper picker"
            };
            if (exact[rhs])
                return exact[rhs];
            let s = rhs.replace(/^wakuc\s+/, "");
            if (s.length > 0)
                s = s.charAt(0).toUpperCase() + s.slice(1);
            return s;
        }

        function collapseRows(rows) {
            const out = [];
            let i = 0;
            while (i < rows.length) {
                if (i + 3 < rows.length) {
                    const dirs = ["left", "down", "up", "right"];
                    let isArrows = true;
                    let modPrefix = null;
                    let cmdBase = null;
                    for (let k = 0; k < 4; ++k) {
                        const r = rows[i + k];
                        const parts = r.rawLhs.split("+").map(s => s.trim().toLowerCase());
                        const lastKey = parts[parts.length - 1];
                        const mp = parts.slice(0, -1).join("+");
                        const cb = r.rawRhs.replace(/\s+(left|down|up|right)$/i, "");
                        if (dirs.indexOf(lastKey) === -1 || (modPrefix !== null && mp !== modPrefix) || (cmdBase !== null && cb !== cmdBase)) {
                            isArrows = false;
                            break;
                        }
                        modPrefix = mp;
                        cmdBase = cb;
                    }
                    if (isArrows) {
                        const prefixFmt = modPrefix ? modPrefix.split("+").map(formatKeyToken).join(" + ") + " + " : "";
                        out.push({ keys: prefixFmt + "Arrows", desc: formatDesc(cmdBase) });
                        i += 4;
                        continue;
                    }
                }

                if (i + 8 < rows.length) {
                    let isNums = true;
                    let modPrefix = null;
                    let cmdBase = null;
                    for (let k = 0; k < 9; ++k) {
                        const r = rows[i + k];
                        const parts = r.rawLhs.split("+").map(s => s.trim().toLowerCase());
                        const lastKey = parts[parts.length - 1];
                        const mp = parts.slice(0, -1).join("+");
                        const cb = r.rawRhs.replace(/\s+\d+$/, "");
                        if (lastKey !== String(k + 1) || (modPrefix !== null && mp !== modPrefix) || (cmdBase !== null && cb !== cmdBase)) {
                            isNums = false;
                            break;
                        }
                        modPrefix = mp;
                        cmdBase = cb;
                    }
                    if (isNums) {
                        const prefixFmt = modPrefix ? modPrefix.split("+").map(formatKeyToken).join(" + ") + " + " : "";
                        out.push({ keys: prefixFmt + "1..9", desc: formatDesc(cmdBase) });
                        i += 9;
                        continue;
                    }
                }

                out.push({ keys: formatKeys(rows[i].rawLhs), desc: formatDesc(rows[i].rawRhs) });
                i += 1;
            }
            return out;
        }

        function parseKeys(raw) {
            const lines = raw.split(/\r?\n/);
            const sections = [];
            let current = null;
            let seenShell = false;
            let pendingHeading = "";

            for (let idx = 0; idx < lines.length; ++idx) {
                const line = lines[idx].trim();
                if (line === "")
                    continue;
                if (line.startsWith(".shell")) {
                    seenShell = true;
                    continue;
                }
                if (line.startsWith("#")) {
                    if (!seenShell)
                        continue;
                    const h = line.replace(/^#+\s*/, "").replace(/:.*$/, "").trim();
                    if (h.length > 0 && h.length <= 40)
                        pendingHeading = h.toUpperCase();
                    continue;
                }
                if (line.startsWith("."))
                    continue;

                const colon = line.indexOf(":");
                if (colon === -1)
                    continue;
                seenShell = true;

                const rawLhs = line.slice(0, colon).trim();
                const rawRhs = line.slice(colon + 1).replace(/\s+#.*$/, "").trim();
                if (!rawLhs || !rawRhs)
                    continue;

                const heading = pendingHeading || (current ? current.title : "GENERAL");
                if (!current || (pendingHeading && current.title !== pendingHeading)) {
                    current = { title: heading, rawRows: [] };
                    sections.push(current);
                }
                pendingHeading = "";
                current.rawRows.push({ rawLhs: rawLhs, rawRhs: rawRhs });
            }

            const formatted = [];
            let totalWeight = 0;
            for (let s = 0; s < sections.length; ++s) {
                const rows = collapseRows(sections[s].rawRows);
                if (rows.length === 0)
                    continue;
                const weight = rows.length + 1.5;
                totalWeight += weight;
                formatted.push({ title: sections[s].title, rows: rows, weight: weight });
            }

            const left = [];
            const right = [];
            let leftWeight = 0;
            for (let s = 0; s < formatted.length; ++s) {
                const sec = formatted[s];
                if (left.length === 0 || (leftWeight + sec.weight * 0.5) <= totalWeight * 0.5) {
                    left.push(sec);
                    leftWeight += sec.weight;
                } else {
                    right.push(sec);
                }
            }
            root.leftSections = left;
            root.rightSections = right;
        }

        component KeyRow: Row {
            property string keys: ""
            property string desc: ""
            spacing: 10
            width: parent ? parent.width : 320

            Rectangle {
                width: Math.max(138, keyLabel.implicitWidth + 14)
                height: 22
                radius: 6
                color: Theme.fill
                anchors.verticalCenter: parent.verticalCenter

                Text {
                    id: keyLabel
                    anchors.centerIn: parent
                    text: keys
                    color: Theme.accent
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.smallFontSize
                    font.bold: true
                }
            }

            Text {
                text: desc
                color: Theme.text
                font.family: Theme.fontFamily
                font.pixelSize: Theme.smallFontSize
                anchors.verticalCenter: parent.verticalCenter
                elide: Text.ElideRight
            }
        }

        component SectionHeader: Text {
            color: Theme.caution
            font.family: Theme.fontFamily
            font.pixelSize: Theme.smallFontSize
            font.bold: true
            topPadding: 6
            bottomPadding: 2
        }

        Rectangle {
            id: card

            anchors.fill: parent
            anchors.margins: 12
            radius: 14
            color: Theme.popupSurface
            border.color: Theme.popupBorder
            border.width: 1
            opacity: root.visible ? 1 : 0

            Behavior on opacity {
                NumberAnimation { duration: 120 }
            }

            Column {
                id: contentCol

                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.margins: 20
                spacing: 12

                Row {
                    width: parent.width

                    Text {
                        text: "Keybindings"
                        color: Theme.accent
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.fontSize + 4
                        font.bold: true
                    }

                    Item { width: parent.width - 270; height: 1 }

                    Text {
                        text: "Alt + /  or  Esc to close"
                        color: Theme.text
                        opacity: 0.6
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.smallFontSize
                        anchors.verticalCenter: parent.verticalCenter
                    }
                }

                Rectangle {
                    width: parent.width
                    height: 1
                    color: Theme.popupBorder
                }

                Row {
                    width: parent.width
                    spacing: 24

                    Column {
                        width: (parent.width - 24) / 2
                        spacing: 5

                        Repeater {
                            model: root.leftSections
                            delegate: Column {
                                required property var modelData
                                width: parent ? parent.width : 320
                                spacing: 5

                                SectionHeader { text: modelData.title }

                                Repeater {
                                    model: modelData.rows
                                    delegate: KeyRow {
                                        required property var modelData
                                        keys: modelData.keys
                                        desc: modelData.desc
                                    }
                                }
                            }
                        }
                    }

                    Column {
                        width: (parent.width - 24) / 2
                        spacing: 5

                        Repeater {
                            model: root.rightSections
                            delegate: Column {
                                required property var modelData
                                width: parent ? parent.width : 320
                                spacing: 5

                                SectionHeader { text: modelData.title }

                                Repeater {
                                    model: modelData.rows
                                    delegate: KeyRow {
                                        required property var modelData
                                        keys: modelData.keys
                                        desc: modelData.desc
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
