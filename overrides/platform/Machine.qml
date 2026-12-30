pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.UPower

Scope {
    id: machine
    readonly property var cell: UPower.displayDevice
    readonly property string activeProfile: profileFile.text().trim()
    readonly property var profiles: choicesFile.text().trim().split(/\s+/).filter(
        value => ["quiet", "balanced", "performance"].includes(value))
    readonly property string profile: profileLabel(activeProfile)
    readonly property var battery: cell.ready && cell.isPresent ? ({
        percent: Math.round(cell.percentage * 100) + "%",
        charging: cell.state === UPowerDeviceState.Charging,
        spending: UPower.onBattery,
        low: UPower.onBattery && cell.percentage <= 0.15,
        detail: batteryStatus()
    }) : null
    readonly property var network: null
    readonly property var vpn: null
    readonly property var bluetooth: null

    function open(what: string): void {
        if (what === "battery")
            Quickshell.execDetached(["shiftray"]);
    }

    function profileLabel(value: string): string {
        switch (value) {
        case "quiet": return "Quiet";
        case "balanced": return "Balanced";
        case "performance": return "Performance";
        case "low-power": return "Low power";
        default: return value || "Unavailable";
        }
    }

    function batteryStatus(): string {
        if (cell.state === UPowerDeviceState.Charging)
            return "Charging";
        if (cell.state === UPowerDeviceState.Discharging || UPower.onBattery)
            return "Discharging";
        if (cell.state === UPowerDeviceState.FullyCharged)
            return "Fully charged";
        return "Plugged in, not charging";
    }

    function refreshProfile(): void {
        profileFile.reload();
        choicesFile.reload();
    }

    FileView {
        id: profileFile
        path: "/sys/firmware/acpi/platform_profile"
        printErrors: false
    }
    FileView {
        id: choicesFile
        path: "/sys/firmware/acpi/platform_profile_choices"
        printErrors: false
    }
    Timer {
        interval: 2000
        running: true
        repeat: true
        onTriggered: machine.refreshProfile()
    }
}
