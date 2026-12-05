pragma ComponentBehavior: Bound
import QtQuick
import waku
import waku.services as S

// Built-in keybindings cheatsheet overlay driven by S.Keymap.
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

    readonly property var balancedColumns: {
        const secs = S.Keymap.sections;
        let totalWeight = 0;
        const normalized = [];
        for (let i = 0; i < secs.length; ++i) {
            const s = secs[i];
            const items = s.items || [];
            if (items.length === 0)
                continue;
            const weight = items.length + 1.5;
            totalWeight += weight;
            normalized.push({ title: s.title, items: items, weight: weight });
        }
        const left = [];
        const right = [];
        let leftWeight = 0;
        for (let i = 0; i < normalized.length; ++i) {
            const sec = normalized[i];
            if (left.length === 0 || (leftWeight + sec.weight * 0.5) <= totalWeight * 0.5) {
                left.push(sec);
                leftWeight += sec.weight;
            } else {
                right.push(sec);
            }
        }
        return { left: left, right: right };
    }

    onShown: S.Keymap.reload()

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
                    text: "Esc to close"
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
                        model: root.balancedColumns.left
                        delegate: Column {
                            required property var modelData
                            width: parent ? parent.width : 320
                            spacing: 5

                            SectionHeader { text: modelData.title }

                            Repeater {
                                model: modelData.items
                                delegate: KeyRow {
                                    required property var modelData
                                    keys: modelData.displayKeys
                                    desc: modelData.description
                                }
                            }
                        }
                    }
                }

                Column {
                    width: (parent.width - 24) / 2
                    spacing: 5

                    Repeater {
                        model: root.balancedColumns.right
                        delegate: Column {
                            required property var modelData
                            width: parent ? parent.width : 320
                            spacing: 5

                            SectionHeader { text: modelData.title }

                            Repeater {
                                model: modelData.items
                                delegate: KeyRow {
                                    required property var modelData
                                    keys: modelData.displayKeys
                                    desc: modelData.description
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
