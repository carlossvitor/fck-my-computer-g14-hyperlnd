import QtQuick

Canvas {
    id: chart
    property var values: []
    property real maxValue: 100
    readonly property color ink: Theme.fg
    readonly property color grid: Theme.faint

    onValuesChanged: requestPaint()
    onWidthChanged: requestPaint()
    onHeightChanged: requestPaint()
    onInkChanged: requestPaint()
    onGridChanged: requestPaint()
    onMaxValueChanged: requestPaint()

    onPaint: {
        const ctx = getContext("2d");
        ctx.clearRect(0, 0, width, height);
        ctx.strokeStyle = grid;
        ctx.lineWidth = 0.5;
        ctx.beginPath();
        for (let i = 1; i < 5; i++) {
            ctx.moveTo(width * i / 5, 0);
            ctx.lineTo(width * i / 5, height);
            ctx.moveTo(0, height * i / 5);
            ctx.lineTo(width, height * i / 5);
        }
        ctx.stroke();

        ctx.strokeStyle = ink;
        ctx.lineWidth = 1.5;
        ctx.beginPath();
        let connected = false;
        values.forEach((value, i) => {
            if (value === null) {
                connected = false;
                return;
            }
            const x = width * (i + 30 - values.length) / 29;
            const y = height - 2 - (height - 4) * Math.max(0, Math.min(1, value / maxValue));
            if (connected) ctx.lineTo(x, y);
            else ctx.moveTo(x, y);
            connected = true;
        });
        ctx.stroke();
    }
}
