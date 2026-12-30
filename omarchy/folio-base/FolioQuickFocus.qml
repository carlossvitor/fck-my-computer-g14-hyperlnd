pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls.Basic as Basic
import QtQuick.Layouts
import Quickshell
import Quickshell.Io

RowLayout {
    id: timer
    required property color paper
    required property color card
    property int session: 1
    property bool resting: false
    property double end: 0
    property int remaining: 1500
    property int completed: 0
    property bool alarming: false
    Component.onCompleted: console.info("FOLIO_POMODORO_ALARME_V1")
    property string today: day()
    property bool interacted: false
    readonly property int cycle: 4
    readonly property int duration: resting ? (session === cycle ? 900 : 300) : 1500
    spacing: 10

    function day(): string {
        return Qt.formatDate(new Date(), "yyyy-MM-dd");
    }

    function save(): void {
        cache.setText(JSON.stringify({
            end: end, remaining: remaining, session: session,
            resting: resting, completed: completed, day: today, alarming: alarming
        }));
    }

    function checkDay(): void {
        if (today !== day()) {
            today = day();
            completed = 0;
        }
    }

    function next(counted): void {
        interacted = true;
        checkDay();
        end = 0;
        alarming = counted;
        if (resting) {
            resting = false;
            session = session === cycle ? 1 : session + 1;
        } else {
            if (counted)
                completed++;
            resting = true;
        }
        remaining = duration;
        save();
        if (counted)
            Quickshell.execDetached(["notify-send", "Folio · focus", (resting ? "Time for a break." : "Break finished.") + " Open Quick Settings and select Silence alarm."]);
    }

    function update(): void {
        if (!end)
            return;
        remaining = Math.max(0, Math.ceil((end - Date.now()) / 1000));
        if (!remaining)
            next(true);
    }

    function toggle(): void {
        interacted = true;
        checkDay();
        if (alarming) {
            alarming = false;
            save();
            return;
        }
        if (end) {
            update();
            end = 0;
        } else {
            end = Date.now() + remaining * 1000;
        }
        save();
    }

    Process {
        command: ["python3", Theme.configHome + "/quickshell/folio/folio_pomodoro_alarm.py"]
        running: timer.alarming
    }

    Timer {
        interval: 250
        repeat: true
        running: timer.end > 0
        onTriggered: timer.update()
    }

    FileView {
        id: cache
        path: Quickshell.statePath("quick-focus.json")
        atomicWrites: true
        printErrors: false
        onLoaded: {
            if (timer.interacted)
                return;
            try {
                const saved = JSON.parse(text());
                if (!Number.isInteger(saved.session) || saved.session < 1 || saved.session > timer.cycle
                        || !Number.isInteger(saved.remaining) || saved.remaining < 0 || saved.remaining > 1500
                        || !Number.isFinite(saved.end) || typeof saved.resting !== "boolean")
                    return;
                timer.session = saved.session;
                timer.resting = saved.resting;
                timer.remaining = saved.remaining;
                timer.completed = saved.day === timer.today && Number.isInteger(saved.completed)
                    ? Math.max(0, saved.completed) : 0;
                timer.end = saved.end;
                timer.alarming = saved.alarming === true;
                timer.update();
            } catch (_) {}
        }
    }

    component TimerButton: Basic.Button {
        id: button
        implicitWidth: 38
        implicitHeight: 36
        background: Rectangle {
            radius: 9
            color: button.hovered ? Theme.faint : timer.card
        }
        contentItem: Text {
            text: button.text
            color: Theme.fg
            font.family: Theme.mono
            font.pixelSize: 14
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
        }
    }

    Rectangle {
        Layout.preferredWidth: 53
        Layout.preferredHeight: 53
        radius: width / 2
        color: timer.paper
        border.color: Theme.faint
        Text {
            anchors.centerIn: parent
            text: Math.floor(timer.remaining / 60) + ":" + String(timer.remaining % 60).padStart(2, "0")
            color: Theme.fg
            font.family: Theme.mono
            font.pixelSize: 12
        }
    }

    ColumnLayout {
        Layout.fillWidth: true
        spacing: 3
        Text {
            text: timer.resting ? "Break" : "Focus"
            color: Theme.fg
            font.family: Theme.mono
            font.pixelSize: 14
        }
        Text {
            text: "Session " + timer.session + " of " + timer.cycle
            color: Theme.dim
            font.family: Theme.mono
            font.pixelSize: 11
        }
        Text {
            text: "Today · " + timer.completed + " sessions"
            color: Theme.dim
            font.family: Theme.mono
            font.pixelSize: 10
        }
    }
    TimerButton {
        text: timer.alarming ? "■" : timer.end ? "Ⅱ" : "▶"
        Accessible.name: timer.alarming ? "Silence alarm" : timer.end ? "Pause" : "Start session"
        onClicked: timer.toggle()
    }
    TimerButton {
        text: "▶|"
        Accessible.name: "Skip phase"
        onClicked: timer.next(false)
    }
}
