import QtQuick
import Quickshell
import Quickshell.Io
import qs

// a calculator on qalc (libqalculate): the answer shows as you type,
// units and currencies too (100 usd to eur, 5 ft to cm, 2^64). enter
// copies it and keeps it in the list below, enter on a line there copies
// that one. qalc runs with the C locale, a dot is the decimal point
Menu {
    id: menu

    property string answer: ""
    // "expression = answer", this session's; {expr, answer}
    property var history: []
    property var job: null
    property int queryId: 0

    function stopJob() {
        if (!job)
            return;
        const old = job;
        job = null;
        old.running = false;
    }

    function ask(text) {
        const expr = text.trim();
        queryId++;
        stopJob();
        if (expr === "") {
            answer = "";
            return;
        }
        const req = queryId;
        const p = qalcJob.createObject(menu, {
            reqId: req,
            expr: expr
        });
        job = p;
        p.exec(["qalc", "-t", expr]);
    }

    function copy(text) {
        Quickshell.execDetached(["sh", "-c", 'printf %s "$1" | wl-copy', "sh", text]);
    }

    function historyRows() {
        return history.map(h => `${h.expr} = ${h.answer}`);
    }

    title: "calc"
    icon: "\u{f00ec}"
    status: answer !== "" ? `= ${answer}` : ""
    statusAccent: answer !== ""
    prompt: "2 + 2, 100 usd to eur"
    input: true
    // the typed answer unless ↑↓ picked a line
    startOnFirst: false
    enterHint: "copy"
    lines: Math.max(1, Math.min(history.length, 8))
    empty: "nothing yet"
    menuWidth: ch(64)

    onTextChanged: {
        // a previous result is not the answer to the new text
        answer = "";
        queryId++;
        stopJob();
        debounce.restart();
    }

    onAccepted: (index, text) => {
        // a line from before
        if (index >= 0) {
            const h = history[index];
            if (!h)
                return;
            copy(h.answer);
            hide();
            done();
            return;
        }
        if (answer === "")
            return;
        copy(answer);
        history = [{
                expr: text.trim(),
                answer: answer
            }, ...history];
        answer = "";
        show(historyRows());
    }

    Timer {
        id: debounce
        interval: 120
        onTriggered: menu.ask(menu.text)
    }

    Component {
        id: qalcJob

        Process {
            id: jobProcess
            property int reqId: 0
            property string expr: ""
            environment: ({
                    LC_ALL: "C"
                })
            stdout: StdioCollector {
                onStreamFinished: {
                    if (jobProcess.reqId !== menu.queryId)
                        return;
                    menu.answer = text.trim().split("\n").pop() ?? "";
                }
            }
            onExited: {
                if (menu.job === jobProcess)
                    menu.job = null;
                jobProcess.destroy();
            }
        }
    }

    Component.onCompleted: show([])
}
