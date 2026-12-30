pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts

Item {
    id: view
    required property FolioDashboardData store
    required property string mode
    readonly property color card: Qt.tint(Theme.bg, Qt.alpha(Theme.fg, 0.06))
    readonly property var current: store.weather.current ?? {}
    readonly property var forecast: store.weather.daily ?? {}

    component Card: Rectangle {
        radius: 15
        color: view.card
    }

    component Caption: Text {
        color: Theme.dim
        font.family: Theme.mono
        font.pixelSize: 12
        elide: Text.ElideRight
    }

    component Heading: Caption {
        color: Theme.fg
        font.pixelSize: 15
    }

    Loader {
        anchors.fill: parent
        sourceComponent: ({
            weatherCard: smallWeather,
            overview: overview,
            metrics: performance,
            forecast: weatherPage
        })[view.mode]
    }

    Component {
        id: smallWeather
        Card {
            RowLayout {
                anchors.fill: parent
                anchors.margins: 10
                spacing: 9
                Heading { text: view.store.weatherIcon(view.current.weather_code); font.pixelSize: 28 }
                ColumnLayout {
                    Layout.fillWidth: true
                    Heading {
                        text: view.store.degrees(view.current.temperature_2m)
                        font.pixelSize: 24
                    }
                    Caption {
                        Layout.fillWidth: true
                        text: view.store.weather.stale ? "Cached forecast" : view.store.condition(view.current.weather_code)
                    }
                }
            }
        }
    }

    Component {
        id: overview
        ColumnLayout {
            spacing: 9
            Card {
                Layout.fillWidth: true
                Layout.preferredHeight: 131
                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 11
                    spacing: 4
                    Heading { text: "Codex" }
                    Repeater {
                        model: [{key: "five_hour", label: "5 hours"}, {key: "seven_day", label: "7 days"}]
                        delegate: ColumnLayout {
                            id: quotaRow
                            required property var modelData
                            readonly property var windowData: view.store.quota.windows?.[modelData.key]
                            readonly property real remaining: windowData ? 100 - windowData.used : 0
                            Layout.fillWidth: true
                            spacing: 3
                            RowLayout {
                                Layout.fillWidth: true
                                Caption { text: quotaRow.modelData.label }
                                Item { Layout.fillWidth: true }
                                Caption { text: quotaRow.windowData ? Math.round(quotaRow.remaining) + "% left" : "—" }
                            }
                            Rectangle {
                                Layout.fillWidth: true
                                Layout.preferredHeight: 4
                                radius: 2
                                color: Theme.faint
                                Rectangle {
                                    width: parent.width * quotaRow.remaining / 100
                                    height: parent.height
                                    radius: parent.radius
                                    color: Theme.fg
                                }
                            }
                        }
                    }
                    Caption {
                        Layout.fillWidth: true
                        readonly property var updated: view.store.quota.updated
                        text: updated ? "Updated " + new Date(updated * 1000).toLocaleString(Qt.locale("en_GB"), "dd MMM HH:mm") : "No recent Codex usage"
                    }
                }
            }

            Card {
                Layout.fillWidth: true
                Layout.fillHeight: true
                RowLayout {
                    anchors.fill: parent
                    anchors.margins: 11
                    Repeater {
                        model: ["cpu", "ram", "gpu"]
                        delegate: ColumnLayout {
                            id: meter
                            required property string modelData
                            readonly property var usage: view.store.metrics[modelData]?.usage
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            Rectangle {
                                Layout.alignment: Qt.AlignHCenter
                                Layout.fillHeight: true
                                Layout.preferredWidth: 11
                                radius: 5
                                color: Theme.faint
                                Rectangle {
                                    anchors.bottom: parent.bottom
                                    width: parent.width
                                    height: Math.max(0, Math.min(1, Number(meter.usage ?? 0) / 100)) * parent.height
                                    radius: parent.radius
                                    color: Theme.fg
                                }
                            }
                            Caption {
                                Layout.alignment: Qt.AlignHCenter
                                text: meter.modelData.toUpperCase()
                            }
                        }
                    }
                }
            }
        }
    }

    Component {
        id: performance
        ColumnLayout {
            spacing: 8
            RowLayout {
                Layout.fillHeight: true
                Layout.fillWidth: true
                spacing: 8
                Repeater {
                    model: ["cpu", "gpu", "ram"]
                    delegate: Card {
                        id: metric
                        required property string modelData
                        readonly property var sample: view.store.metrics[modelData] ?? {}
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        Layout.preferredWidth: 250
                        ColumnLayout {
                            anchors.fill: parent
                            anchors.margins: 13
                            spacing: 5
                            Item {
                                Layout.alignment: Qt.AlignHCenter
                                Layout.preferredWidth: 137
                                Layout.preferredHeight: 137
                                Canvas {
                                    id: arc
                                    anchors.fill: parent
                                    readonly property var usage: metric.sample.usage
                                    readonly property color ink: Theme.fg
                                    readonly property color track: Theme.faint
                                    onUsageChanged: requestPaint()
                                    onInkChanged: requestPaint()
                                    onTrackChanged: requestPaint()
                                    onPaint: {
                                        const ctx = getContext("2d");
                                        ctx.clearRect(0, 0, width, height);
                                        const start = 0.76 * Math.PI;
                                        const length = 1.48 * Math.PI;
                                        const radius = width / 2 - 8;
                                        if (radius <= 0) return;
                                        ctx.lineWidth = 6;
                                        ctx.lineCap = "round";
                                        ctx.strokeStyle = track;
                                        ctx.beginPath();
                                        ctx.arc(width / 2, height / 2, radius, start, start + length);
                                        ctx.stroke();
                                        if (usage > 0) {
                                            ctx.strokeStyle = ink;
                                            ctx.beginPath();
                                            ctx.arc(width / 2, height / 2, radius, start, start + length * Math.min(1, usage / 100));
                                            ctx.stroke();
                                        }
                                    }
                                }
                                Column {
                                    anchors.centerIn: parent
                                    Heading {
                                        anchors.horizontalCenter: parent.horizontalCenter
                                        font.pixelSize: 27
                                        text: arc.usage === undefined || arc.usage === null ? "—" : arc.usage + "%"
                                    }
                                    Caption {
                                        anchors.horizontalCenter: parent.horizontalCenter
                                        text: metric.modelData.toUpperCase()
                                    }
                                }
                            }
                            Caption {
                                Layout.fillWidth: true
                                horizontalAlignment: Text.AlignHCenter
                                text: metric.modelData === "ram"
                                    ? (metric.sample.used === undefined ? "—" : metric.sample.used.toFixed(1) + " / " + metric.sample.total.toFixed(1) + " GiB")
                                    : view.store.degrees(metric.sample.temperature)
                            }
                            Caption {
                                Layout.fillWidth: true
                                horizontalAlignment: Text.AlignHCenter
                                text: metric.modelData === "ram"
                                    ? (metric.sample.swap === undefined ? "" : "Swap " + metric.sample.swap.toFixed(1) + " GiB")
                                    : metric.modelData === "cpu"
                                        ? (metric.sample.threads ? metric.sample.threads + " threads" : "")
                                        : (metric.sample.name ?? "")
                            }
                            FolioDashboardGraph {
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                Layout.minimumHeight: 44
                                values: view.store.history[metric.modelData]
                            }
                        }
                    }
                }
            }
            Card {
                Layout.fillWidth: true
                Layout.preferredHeight: 62
                RowLayout {
                    anchors.fill: parent
                    anchors.margins: 10
                    spacing: 10
                    Repeater {
                        model: ["down", "up"]
                        delegate: RowLayout {
                            id: flow
                            required property string modelData
                            Layout.fillWidth: true
                            Caption {
                                text: (flow.modelData === "down" ? "↓ " : "↑ ") + view.store.rate(view.store.metrics.network?.[flow.modelData])
                            }
                            FolioDashboardGraph {
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                values: view.store.history[flow.modelData]
                                maxValue: Math.max(1024, ...values)
                            }
                        }
                    }
                }
            }
        }
    }

    Component {
        id: weatherPage
        ColumnLayout {
            spacing: 8
            Card {
                Layout.fillWidth: true
                Layout.fillHeight: true
                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 20
                    Heading { text: "Maceió"; font.pixelSize: 22 }
                    Heading {
                        text: view.store.weatherIcon(view.current.weather_code) + "  " + view.store.degrees(view.current.temperature_2m)
                        font.pixelSize: 42
                    }
                    Caption { text: view.store.condition(view.current.weather_code) }
                    Caption {
                        visible: view.current.apparent_temperature !== undefined
                        text: "Feels like " + view.store.degrees(view.current.apparent_temperature)
                            + "  ·  Humidity " + view.current.relative_humidity_2m + "%"
                            + "  ·  Wind " + Math.round(view.current.wind_speed_10m) + " km/h"
                    }
                    Caption { visible: view.store.weather.stale === true; text: "Last available forecast" }
                }
            }
            RowLayout {
                Layout.fillWidth: true
                Layout.preferredHeight: 124
                Repeater {
                    model: view.forecast.time ?? []
                    delegate: Card {
                        id: day
                        required property string modelData
                        required property int index
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        Column {
                            anchors.centerIn: parent
                            spacing: 6
                            Caption { text: day.modelData.slice(8) + "/" + day.modelData.slice(5, 7) }
                            Heading { text: view.store.weatherIcon(view.forecast.weather_code[day.index]); font.pixelSize: 21 }
                            Caption { text: view.store.degrees(view.forecast.temperature_2m_min[day.index])
                                + " / " + view.store.degrees(view.forecast.temperature_2m_max[day.index]) }
                            Caption { text: "Rain " + (view.forecast.precipitation_probability_max[day.index] ?? "—") + "%" }
                        }
                    }
                }
            }
            Caption { text: "Open-Meteo"; Layout.alignment: Qt.AlignRight }
        }
    }
}
