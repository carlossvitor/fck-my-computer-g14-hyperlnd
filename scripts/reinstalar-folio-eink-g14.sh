#!/usr/bin/env bash
set -euo pipefail

config_home="${XDG_CONFIG_HOME:-$HOME/.config}"
panel="$config_home/quickshell/folio-hypr/FolioQuickCenter.qml"
shader="$config_home/hypr/shaders/eink-folio.frag"
state="$config_home/quickshell/folio-hypr/eink-mode"

if [[ ! -f "$panel" ]]; then
    printf 'Painel Folio para Hyprland G14 não encontrado em %s.\n' "$panel" >&2
    exit 1
fi

PANEL_PATH="$panel" SHADER_PATH="$shader" STATE_PATH="$state" python3 - <<'PYTHON'
import os
import stat
from datetime import datetime
from shutil import copy2
from tempfile import NamedTemporaryFile
from pathlib import Path

panel = Path(os.environ["PANEL_PATH"])
shader = Path(os.environ["SHADER_PATH"])
state = Path(os.environ["STATE_PATH"])
original = panel.read_text()
source = original

def replace_once(old, new):
    global source
    if source.count(old) != 1:
        raise SystemExit(f"Trecho não encontrado exatamente uma vez: {old.strip()}")
    source = source.replace(old, new, 1)


installed = 'glyph: "eink"' in source
if installed and not all(marker in source for marker in ("id: einkMode", "function applyEink()", 'case "eink":')):
    raise SystemExit("O painel contém uma integração E-ink incompleta.")
if not installed and "id: einkMode" not in source:
    replace_once(
        "    property bool oled: false\n",
        "    property bool oled: false\n    property bool eink: false\n",
    )
    replace_once(
        "    onVisibleChanged: if (!visible) dismiss()\n",
        """    onVisibleChanged: if (!visible) dismiss()
    FileView {
        id: einkMode
        path: Theme.configHome + "/quickshell/folio-hypr/eink-mode"
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: {
            central.eink = text().trim() === "on";
            if (central.eink) central.applyEink();
        }
    }
    function applyEink(): void {
        const shader = Theme.configHome + "/hypr/shaders/eink-folio.frag";
        const value = eink ? JSON.stringify(shader) : "\\"\\"";
        Quickshell.execDetached(["hyprctl", "eval",
            "hl.config({ decoration = { screen_shader = " + value + " } })"]);
    }
""",
    )
elif not installed:
    replace_once(
        '                        Heading { text: "Aparência da central e tela" }\n',
        '                        Heading { text: "Aparência da central" }\n',
    )
    replace_once(
        '''                            Action {
                                text: "E-ink"
                                active: central.eink
                                Layout.fillWidth: true
                                Accessible.name: "Alternar modo e-ink da tela inteira"
                                onClicked: {
                                    central.eink = !central.eink;
                                    einkMode.setText(central.eink ? "on\\n" : "off\\n");
                                    central.applyEink();
                                }
                            }
''',
        "",
    )

def add_tile():
    settings_label = "Settings" if 'text: "Settings"\n' in source else "Ajustes"
    replace_once(
        '                    case "settings":\n',
    '''                    case "eink":
                        ctx.rect(2.5, 2.5, 14, 14);
                        ctx.moveTo(9.5, 2.5);
                        ctx.lineTo(9.5, 16.5);
                        ctx.moveTo(4.5, 6);
                        ctx.lineTo(7.5, 6);
                        ctx.moveTo(4.5, 9.5);
                        ctx.lineTo(7.5, 9.5);
                        ctx.moveTo(4.5, 13);
                        ctx.lineTo(7.5, 13);
                        ctx.moveTo(15.2, 9.5);
                        ctx.arc(13, 9.5, 2.2, 0, Math.PI * 2);
                        break;
                    case "settings":
''',
    )

    replace_once(
    '''                            Tile {
                                text: "SETTINGS_LABEL"
                                glyph: "settings"
                                Accessible.name: text
                                active: central.settingsOpen
                                onClicked: central.settingsOpen = !central.settingsOpen
                            }
                        }
                        Caption {
'''.replace("SETTINGS_LABEL", settings_label),
    '''                            Tile {
                                text: "SETTINGS_LABEL"
                                glyph: "settings"
                                Accessible.name: text
                                active: central.settingsOpen
                                onClicked: central.settingsOpen = !central.settingsOpen
                            }
                        }
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 5
                            Tile {
                                text: "Modo e-ink"
                                glyph: "eink"
                                Accessible.name: "Alternar modo e-ink da tela inteira"
                                active: central.eink
                                Layout.fillWidth: false
                                Layout.preferredWidth: (controls.width - 6 * 5) / 7
                                onClicked: {
                                    central.eink = !central.eink;
                                    einkMode.setText(central.eink ? "on\\n" : "off\\n");
                                    central.applyEink();
                                }
                            }
                            Item { Layout.fillWidth: true }
                        }
                        Caption {
'''.replace("SETTINGS_LABEL", settings_label),
    )

if not installed:
    add_tile()
    
shader_source = """#version 300 es
precision mediump float;
in vec2 v_texcoord;
layout(location = 0) out vec4 fragColor;
uniform sampler2D tex;
void main() {
    vec4 color = texture(tex, v_texcoord);
    float gray = 1.0 - dot(color.rgb, vec3(0.299, 0.587, 0.114));
    fragColor = vec4(vec3(gray) * vec3(1.0, 0.97, 0.90), color.a);
}
"""

if not shader.exists():
    shader.parent.mkdir(parents=True, exist_ok=True)
    with shader.open("x") as handle:
        handle.write(shader_source)

if not state.exists():
    with state.open("x") as handle:
        handle.write("off\n")

if source != original:
    timestamp = datetime.now().strftime("%Y%m%d-%H%M%S-%f")
    backup = panel.with_name(f"{panel.name}.before-eink-{timestamp}")
    copy2(panel, backup)
    with NamedTemporaryFile(mode="w", dir=panel.parent, delete=False) as handle:
        temporary = Path(handle.name)
        handle.write(source)
    try:
        temporary.chmod(stat.S_IMODE(panel.stat().st_mode))
        temporary.replace(panel)
    finally:
        temporary.unlink(missing_ok=True)
    print(f"Botão E-ink adicionado na segunda fileira. Backup: {backup}")
else:
    print("O botão E-ink já está instalado. Filtro e estado conferidos.")
PYTHON
