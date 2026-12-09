pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Services.UPower
import "../Logic.js" as Logic

QtObject {
    readonly property var cell: UPower.displayDevice
    readonly property string profile: {
        switch (PowerProfiles.profile) {
        case PowerProfile.PowerSaver: return "Power saving";
        case PowerProfile.Balanced: return "Balanced";
        case PowerProfile.Performance: return "Performance";
        default: return "Unavailable";
        }
    }
    function batteryStatus(): string {
        if (UPower.onBattery) {
            return cell.timeToEmpty > 0
                ? Logic.lasting(cell.timeToEmpty * 1000) + " remaining"
                : "On battery";
        }
        if (cell.state === UPowerDeviceState.Charging) {
            return cell.timeToFull > 0
                ? "Full in " + Logic.lasting(cell.timeToFull * 1000)
                : "Charging";
        }
        return cell.state === UPowerDeviceState.FullyCharged
            ? "Fully charged" : "Plugged in, not charging";
    }

    readonly property var battery: cell.ready && cell.isPresent ? ({
        percent: Math.round(cell.percentage * 100) + "%",
        charging: cell.state === UPowerDeviceState.Charging,
        spending: UPower.onBattery,
        low: UPower.onBattery && cell.percentage <= 0.15,
        detail: batteryStatus() + " · Mode: " + profile
    }) : null
    readonly property var network: null
    readonly property var vpn: null
    readonly property var bluetooth: null

    function open(what: string): void {
        if (what !== "battery" || !battery)
            return;

        const menu = ["/usr/bin/swaynag", "-m", "Battery " + battery.percent + " · " + profile,
                      "--background", "242424", "--border-bottom", "242424",
                      "--button-background", "414141",
                      "-Z", "Power saving", "/usr/bin/powerprofilesctl set power-saver",
                      "-Z", "Balanced", "/usr/bin/powerprofilesctl set balanced"];
        if (PowerProfiles.hasPerformanceProfile)
            menu.push("-Z", "Performance", "/usr/bin/powerprofilesctl set performance");
        Quickshell.execDetached(menu);
    }
}
