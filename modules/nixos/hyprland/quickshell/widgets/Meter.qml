import QtQuick
import qs

// a line of the system menu: a dim label, a thin bar that fills orange from
// the left (the text line's hairline, a bit thicker), the value, dim info
// on the right. a value below 0 has no bar
Item {
    id: meter

    property string label: ""
    // 0..1
    property real value: -1
    property string text: ""
    property string info: ""
    property font font
    // a second fill over the left of the main one: a subset of value (the
    // llama part of the system total), hidden below 0
    property real subValue: -1
    property color subColor: Theme.fg
    property color infoColor: Theme.dim
    // pixel size for the info text, 0 keeps meter.font
    property int infoSize: 0
    // the same on every line, so the bars line up
    property real labelWidth: 40
    property real barWidth: 160
    // the bar's height: the hairline by default, thicker for a gauge
    property int thickness: 3
    // how long the fill takes to reach a new value, ms
    property int animation: 400
    // a row without a bar keeps the value where the bars end, so a column of
    // meters lines up
    property bool reserve: false
    // the fill and the value, orange by default; a meter whose meaning is
    // not "more is more" (the gpu temperature) recolors both
    property color fillColor: Theme.selBg
    property color textColor: Theme.fg

    implicitHeight: valueText.implicitHeight + 6

    Text {
        x: 12
        anchors.verticalCenter: parent.verticalCenter
        text: meter.label
        color: Theme.dim
        font: meter.font
    }

    Rectangle {
        id: track
        visible: meter.value >= 0
        x: 12 + meter.labelWidth
        anchors.verticalCenter: parent.verticalCenter
        width: meter.barWidth
        height: meter.thickness
        color: meter.thickness > 3 ? "transparent" : Theme.line
        border.width: meter.thickness > 3 ? 1 : 0
        border.color: Theme.line

        Rectangle {
            width: Math.round(track.width * Math.max(0, Math.min(1, meter.value)))
            height: parent.height
            color: meter.fillColor
            Behavior on width {
                NumberAnimation {
                    duration: meter.animation
                    easing.type: Easing.OutCubic
                }
            }
            Behavior on color {
                ColorAnimation {
                    duration: 200
                }
            }
        }

        // after the main fill so it paints on top of its left part
        Rectangle {
            visible: meter.subValue > 0
            width: Math.round(track.width * Math.max(0, Math.min(1, meter.subValue)))
            height: parent.height
            color: meter.subColor
            Behavior on width {
                NumberAnimation {
                    duration: meter.animation
                    easing.type: Easing.OutCubic
                }
            }
            Behavior on color {
                ColorAnimation {
                    duration: 200
                }
            }
        }
    }

    Text {
        id: valueText
        x: 12 + meter.labelWidth + (track.visible || meter.reserve ? meter.barWidth + 12 : 0)
        anchors.verticalCenter: parent.verticalCenter
        text: meter.text
        textFormat: Text.PlainText
        color: meter.textColor
        font: meter.font
        Behavior on color {
            ColorAnimation {
                duration: 200
            }
        }
    }

    // a long one (a mount path) loses its start rather than covering the value
    Text {
        anchors.right: parent.right
        anchors.rightMargin: 12
        anchors.verticalCenter: parent.verticalCenter
        width: Math.max(0, Math.min(implicitWidth, meter.width - 24 - valueText.x - valueText.implicitWidth))
        elide: Text.ElideLeft
        text: meter.info
        textFormat: Text.PlainText
        color: meter.infoColor
        font: meter.infoSize > 0
            ? Qt.font({
                family: meter.font.family,
                pixelSize: meter.infoSize,
                weight: meter.font.weight,
                italic: meter.font.italic
            })
            : meter.font
    }
}
