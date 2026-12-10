"""Network panel readouts and connection-scoped DNS settings."""
import json
from pathlib import Path
import re
import subprocess
import sys
import uuid

DNS = {
    "Cloudflare": ("1.1.1.1,1.0.0.1", "2606:4700:4700::1111,2606:4700:4700::1001"),
    "Quad9": ("9.9.9.9,149.112.112.112", "2620:fe::fe,2620:fe::9"),
    "Google": ("8.8.8.8,8.8.4.4", "2001:4860:4860::8888,2001:4860:4860::8844"),
    "DHCP": ("", ""),
}


def run(*args, timeout=3):
    return subprocess.run(args, check=True, capture_output=True, text=True, timeout=timeout).stdout.strip()


def profile_for(interface):
    for line in run("nmcli", "-t", "-f", "UUID,DEVICE", "connection", "show", "--active").splitlines():
        profile, _, device = line.partition(":")
        if device == interface:
            return str(uuid.UUID(profile))
    return ""


def stats(interface):
    address = json.loads(run("ip", "-j", "address", "show", "dev", interface))[0]
    routes = json.loads(run("ip", "-j", "route", "show", "default", "dev", interface))
    statistics = Path("/sys/class/net") / interface / "statistics"
    addresses = [item["local"] for item in address["addr_info"] if item["scope"] == "global"]
    nameservers = run("nmcli", "-g", "IP4.DNS,IP6.DNS", "device", "show", interface).replace("\\:", ":").splitlines()
    profile = profile_for(interface)
    configured = run("nmcli", "-g", "ipv4.dns", "connection", "show", "uuid", profile) if profile else ""
    provider = next((name for name, (ipv4, _) in DNS.items() if configured == ipv4), "Personalizado")
    gateway = routes[0].get("gateway", "") if routes else ""
    print(json.dumps({
        "ip": addresses[0] if addresses else "",
        "gateway": gateway,
        "dns": [address for address in nameservers if address],
        "provider": provider,
        "rx": int((statistics / "rx_bytes").read_text()),
        "tx": int((statistics / "tx_bytes").read_text()),
    }))


def set_dns(interface, provider):
    profile = profile_for(interface)
    if not profile:
        raise ValueError("Conexão ativa indisponível.")
    ipv4, ipv6 = DNS[provider]
    previous = run(
        "nmcli", "-e", "no", "-g", "ipv4.ignore-auto-dns,ipv4.dns,ipv6.ignore-auto-dns,ipv6.dns",
        "connection", "show", "uuid", profile,
    ).split("\n")
    # Preserve empty DNS fields at the end of the output.
    previous += [""] * (4 - len(previous))
    modify = ("nmcli", "connection", "modify", "uuid", profile)
    fields = ("ipv4.ignore-auto-dns", "ipv4.dns", "ipv6.ignore-auto-dns", "ipv6.dns")
    values = ("yes" if ipv4 else "no", ipv4, "yes" if ipv6 else "no", ipv6)
    run(*modify, *(entry for pair in zip(fields, values) for entry in pair))
    try:
        if profile_for(interface) != profile:
            raise ValueError("A conexão ativa mudou.")
        run("nmcli", "device", "reapply", interface)
    except (OSError, ValueError, subprocess.SubprocessError):
        run(*modify, *(entry for pair in zip(fields, previous) for entry in pair))
        raise


if __name__ == "__main__":
    try:
        action, interface, *args = sys.argv[1:]
        if not re.fullmatch(r"[A-Za-z0-9_.-]+", interface):
            raise ValueError("Interface inválida.")
        if action == "stats":
            stats(interface)
        elif action == "dns":
            set_dns(interface, *args)
        else:
            raise ValueError("Operação inválida.")
    except (KeyError, IndexError, OSError, ValueError, subprocess.SubprocessError) as error:
        print(error, file=sys.stderr)
        sys.exit(1)
