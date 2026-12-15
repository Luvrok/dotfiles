import QtQuick
import QtQuick.Layouts

// the greeter in the quickshell look: the selected wallpaper dimmed under a
// dark veil, one square opaque card with a 1px border, the system font and
// the session's palette. no icons: a single field, a session selector and
// clickable key hints. the lock screen repeats the field and card style
Rectangle {
    id: root

    focus: true
    color: th.bg

    property string errorText: ""
    property int sessionPick: -1

    Theme {
        id: th
    }

    Repeater {
        id: userRepeater

        model: userModel

        delegate: Item {
            property string userName: name
        }
    }

    Repeater {
        id: sessionRepeater

        model: sessionModel

        delegate: Item {
            property string sessionName: name
        }
    }

    readonly property int userIndex: {
        const n = userRepeater.count;
        if (n === 0)
            return 0;
        const at = userModel.lastIndex;
        return at >= 0 && at < n ? at : 0;
    }
    readonly property string userName: userRepeater.count > 0
        ? userRepeater.itemAt(userIndex).userName
        : (userModel.lastUser || "")
    readonly property int sessionIndex: {
        const n = sessionRepeater.count;
        if (n === 0)
            return 0;
        if (sessionPick >= 0)
            return sessionPick % n;
        const at = sessionModel.lastIndex;
        return at >= 0 && at < n ? at : 0;
    }
    readonly property string sessionName: {
        if (sessionRepeater.count === 0)
            return "";
        const item = sessionRepeater.itemAt(sessionIndex);
        return item ? (item.sessionName || "") : "";
    }

    function doLogin() {
        if (passwordInput.text.length === 0)
            return;
        errorText = "";
        sddm.login(userName, passwordInput.text, sessionIndex);
    }

    function cycleSession(step) {
        const n = sessionRepeater.count;
        if (n > 1)
            sessionPick = (sessionIndex + (step || 1) + n) % n;
        passwordInput.forceActiveFocus();
    }

    Image {
        anchors.fill: parent
        source: "wallpaper.jpg"
        fillMode: Image.PreserveAspectCrop
        asynchronous: false
        cache: false
    }

    Rectangle {
        anchors.fill: parent
        color: "#000000"
        opacity: 0.60
    }

    // 380 wide, centered: field y=18, session y=64, hints y=102; the gap
    // from the session box to the hints and from the hints to the bottom
    // border is the same 12 px, so the card height fits the hints line
    Rectangle {
        id: panel

        anchors.centerIn: parent
        width: 380
        height: hints.y + hints.height + 12
        radius: 0
        color: th.bg
        border.width: 1
        border.color: th.border

        Rectangle {
            id: field

            x: 20
            y: 18
            width: 340
            height: 34
            radius: 0
            color: th.bg1
            border.width: 1
            border.color: root.errorText !== "" ? th.danger : passwordInput.activeFocus ? th.sel : th.border

            Text {
                anchors.fill: parent
                anchors.leftMargin: 10
                anchors.rightMargin: 10
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter
                visible: passwordInput.text === ""
                text: root.errorText !== "" ? root.errorText : "password"
                color: root.errorText !== "" ? th.danger : th.dim
                elide: Text.ElideRight
                font.family: th.fontFamily
                font.pixelSize: 14
            }

            TextInput {
                id: passwordInput

                anchors.fill: parent
                anchors.leftMargin: 10
                anchors.rightMargin: 10
                horizontalAlignment: TextInput.AlignHCenter
                verticalAlignment: TextInput.AlignVCenter
                clip: true
                color: th.fg
                selectionColor: th.sel
                selectedTextColor: th.selFg
                font.family: th.fontFamily
                font.pixelSize: 14
                echoMode: TextInput.Password
                passwordCharacter: "\u25aa"
                selectByMouse: false
                onTextEdited: if (root.errorText !== "") root.errorText = ""
                onAccepted: root.doLogin()

                // no bright caret over the placeholder: the masked squares
                // are the feedback
                cursorDelegate: Rectangle {
                    width: 1
                    color: "transparent"
                }

                Keys.onPressed: e => {
                    if (e.key === Qt.Key_Escape) {
                        text = "";
                        root.errorText = "";
                        e.accepted = true;
                    } else if (e.key === Qt.Key_Tab) {
                        root.cycleSession(1);
                        e.accepted = true;
                    } else if (e.key === Qt.Key_Backtab) {
                        root.cycleSession(-1);
                        e.accepted = true;
                    }
                }
            }
        }

        // session selector: click the arrows or the name to cycle; tab does
        // the same from the keyboard
        Rectangle {
            id: sessionBox

            x: 20
            y: 64
            width: 340
            height: 26
            radius: 0
            color: th.bg1
            border.width: 1
            border.color: prevHover.containsMouse || centerHover.containsMouse || nextHover.containsMouse ? th.sel : th.border

            Item {
                id: prevSession

                anchors.left: parent.left
                width: 30
                height: parent.height

                Text {
                    anchors.centerIn: parent
                    text: "<"
                    color: prevHover.containsMouse ? th.sel : th.dim
                    font.family: th.fontFamily
                    font.pixelSize: 13
                }

                MouseArea {
                    id: prevHover
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.cycleSession(-1)
                }
            }

            Item {
                id: sessionCenter

                anchors.left: prevSession.right
                anchors.right: nextSession.left
                height: parent.height

                Text {
                    anchors.centerIn: parent
                    text: root.sessionName.toLowerCase()
                    color: centerHover.containsMouse ? th.sel : th.fg
                    font.family: th.fontFamily
                    font.pixelSize: 12
                    elide: Text.ElideRight
                }

                MouseArea {
                    id: centerHover
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.cycleSession(1)
                }
            }

            Item {
                id: nextSession

                anchors.right: parent.right
                width: 30
                height: parent.height

                Text {
                    anchors.centerIn: parent
                    text: ">"
                    color: nextHover.containsMouse ? th.sel : th.dim
                    font.family: th.fontFamily
                    font.pixelSize: 13
                }

                MouseArea {
                    id: nextHover
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.cycleSession(1)
                }
            }
        }

        // clickable hints on the same 340 px grid as the field and the
        // session box: the first letter sits on the left edge, the last on
        // the right; each action text holds its own mouse area
        RowLayout {
            id: hints

            x: 20
            y: 102
            width: 340
            spacing: 3

            Text {
                text: "tab"
                color: th.fg
                font.family: th.fontFamily
                font.pixelSize: 11
            }

            Text {
                text: "session"
                color: sessionHint.containsMouse ? th.sel : th.dim
                font.family: th.fontFamily
                font.pixelSize: 11

                MouseArea {
                    id: sessionHint
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.cycleSession(1)
                }
            }

            Item {
                Layout.fillWidth: true
            }

            Text {
                text: "f10"
                color: th.fg
                font.family: th.fontFamily
                font.pixelSize: 11
            }

            Text {
                text: "suspend"
                color: suspendHint.containsMouse ? th.sel : th.dim
                font.family: th.fontFamily
                font.pixelSize: 11

                MouseArea {
                    id: suspendHint
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: sddm.suspend()
                }
            }

            Item {
                Layout.fillWidth: true
            }

            Text {
                text: "f11"
                color: th.fg
                font.family: th.fontFamily
                font.pixelSize: 11
            }

            Text {
                text: "poweroff"
                color: powerHint.containsMouse ? th.sel : th.dim
                font.family: th.fontFamily
                font.pixelSize: 11

                MouseArea {
                    id: powerHint
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: sddm.powerOff()
                }
            }

            Item {
                Layout.fillWidth: true
            }

            Text {
                text: "f12"
                color: th.fg
                font.family: th.fontFamily
                font.pixelSize: 11
            }

            Text {
                text: "reboot"
                color: rebootHint.containsMouse ? th.sel : th.dim
                font.family: th.fontFamily
                font.pixelSize: 11

                MouseArea {
                    id: rebootHint
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: sddm.reboot()
                }
            }
        }
    }

    Connections {
        target: sddm

        function onLoginFailed() {
            root.errorText = "wrong password";
            passwordInput.text = "";
            passwordInput.forceActiveFocus();
        }
    }

    Keys.onPressed: e => {
        if (e.key === Qt.Key_F10) {
            sddm.suspend();
            e.accepted = true;
        } else if (e.key === Qt.Key_F11) {
            sddm.powerOff();
            e.accepted = true;
        } else if (e.key === Qt.Key_F12) {
            sddm.reboot();
            e.accepted = true;
        }
    }

    Component.onCompleted: passwordInput.forceActiveFocus()
}
