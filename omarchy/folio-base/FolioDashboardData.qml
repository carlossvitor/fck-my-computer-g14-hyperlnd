pragma ComponentBehavior: Bound
import QtQuick
import Quickshell.Io

Item {
    id: store
    required property bool polling
    required property bool showingWeather
    required property bool showingMetrics
    property var weather: ({})
    property var metrics: ({})
    property var quota: ({})
    property var history: ({cpu: [], ram: [], gpu: [], down: [], up: []})
    readonly property string helper: Theme.configHome + "/quickshell/folio/folio_painel.py"

    function read(output, fallback): var {
        try { return JSON.parse(output); }
        catch (_) { return fallback; }
    }

    function condition(code): string {
        if (code === undefined || code === null) return "Sem previsão";
        if (code === 0) return "Céu limpo";
        if (code < 3) return "Parcialmente nublado";
        if (code === 3) return "Nublado";
        if (code < 50) return "Neblina";
        if (code < 60) return "Garoa";
        if (code < 70) return "Chuva";
        if (code < 80) return "Neve";
        if (code < 90) return "Pancadas de chuva";
        return "Trovoadas";
    }

    function weatherIcon(code): string {
        if (code === undefined || code === null) return "·";
        if (code === 0) return "☀";
        if (code < 50) return "☁";
        if (code < 90) return "☂";
        return "ϟ";
    }

    function degrees(value): string {
        return value === undefined || value === null ? "—" : Math.round(value) + " °C";
    }

    function rate(value): string {
        if (value === undefined) return "—";
        if (value >= 1048576) return (value / 1048576).toFixed(1) + " MiB/s";
        if (value >= 1024) return (value / 1024).toFixed(1) + " KiB/s";
        return Math.round(value) + " B/s";
    }

    function addMetrics(data): void {
        metrics = data;
        const values = [data.cpu?.usage, data.ram?.usage, data.gpu?.usage,
                        data.network?.down, data.network?.up];
        const next = {};
        ["cpu", "ram", "gpu", "down", "up"].forEach((key, index) => {
            next[key] = history[key].concat([values[index] ?? null]).slice(-30);
        });
        history = next;
    }

    Process {
        id: weatherPoll
        command: ["python3", store.helper, "weather"]
        stdout: StdioCollector { onStreamFinished: store.weather = store.read(text, store.weather) }
    }
    Process {
        id: metricsPoll
        command: ["python3", store.helper, "metrics"]
        stdout: StdioCollector {
            onStreamFinished: {
                const data = store.read(text, {});
                if (data.cpu)
                    store.addMetrics(data);
            }
        }
    }
    Process {
        id: quotaPoll
        command: ["python3", store.helper, "quota"]
        stdout: StdioCollector { onStreamFinished: store.quota = store.read(text, store.quota) }
    }

    Timer {
        running: store.polling && store.showingWeather
        interval: 900000
        repeat: true
        triggeredOnStart: true
        onTriggered: weatherPoll.running = true
    }
    Timer {
        running: store.polling && store.showingMetrics
        interval: 2000
        repeat: true
        triggeredOnStart: true
        onTriggered: metricsPoll.running = true
    }
    Timer {
        running: store.polling
        interval: 15000
        repeat: true
        triggeredOnStart: true
        onTriggered: quotaPoll.running = true
    }
}
