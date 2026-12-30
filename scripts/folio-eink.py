#!/usr/bin/env python3
"""Instala o painel E-ink do Folio G14 com temas e exceções por app."""
import argparse
from datetime import datetime
import json
import os
from pathlib import Path
import re
from shutil import copy2, which
import subprocess
import sys
from tempfile import NamedTemporaryFile

CONFIG = Path(os.environ.get("XDG_CONFIG_HOME") or Path.home() / ".config")
FOLIO = CONFIG / "quickshell/folio-hypr"
PANEL = FOLIO / "FolioQuickCenter.qml"
EXCEPTIONS = FOLIO / "eink-exceptions"
THEME = FOLIO / "eink-theme"
CONTROLLER = FOLIO / "folio-eink-2.py"
RENDERER = FOLIO / "eink-renderer"
SHADER = CONFIG / "hypr/shaders/eink-folio-tema.frag"
LEGACY_SHADER = SHADER.with_name("eink-folio.frag")
MARKER = "// Folio E-ink 2.0"
THEME_MARKER = "// Temas do E-ink"
MENU_MARKER = "// Exceções do menu E-ink"
PALETTE_MARKER = "// Paletas de duas cores"
SELECTION_MARKER = "// Seleção confirmada de tema"
THEMES = (
    ("papel", "Papel", "1.0, 0.97, 0.90"),
)
DUOTONES = (
    ("creme-vermelho", "Creme / Vermelho", "8b2e2a", "e9dfc4"),
    ("rosa-vermelho", "Rosa / Vermelho", "972c3c", "dfb2ad"),
    ("azul", "Azul / Creme", "e9dfc4", "234394"),
)
EXTRA_DUOTONES = (
    ("musgo", "Musgo", "dceaa3", "31472e"),
    ("ameixa", "Ameixa", "fed7e3", "552d50"),
    ("argila", "Argila", "ffe2b4", "804538"),
)
REMOVED_THEMES = {"verde", "lilas", "ambar", "oceano", "ardosia"}

GLSL = """#version 320 es
precision mediump float;
in vec2 v_texcoord;
out vec4 fragColor;
uniform sampler2D tex;

void main() {
    vec4 color = texture(tex, v_texcoord);
    float luminance = dot(color.rgb, vec3(0.299, 0.587, 0.114));
    float inverted = clamp(1.0 - luminance / max(color.a, 0.0001), 0.0, 1.0);
    float tone = 0.06 + 0.89 * mix(inverted, sqrt(inverted), 0.16);
    TEMA_ACABAMENTO
}
"""

QML_BACKEND = '''    // Folio E-ink 2.0
    property bool einkApplyPending: false
    property string einkMessage: ""

    FileView {
        id: einkExceptions
        path: Theme.configHome + "/quickshell/folio-hypr/eink-exceptions"
        watchChanges: true
        onFileChanged: reload()
        onLoaded: {
            einkApps.text = text().trim().replace(/[,\\n]+/g, ", ");
            if (central.eink) central.applyEink();
        }
        onSaveFailed: central.einkMessage = "Falha ao salvar as exceções."
    }

    Connections {
        target: Hyprland
        function onRawEvent(event) {
            if (event.name === "configreloaded" && central.eink)
                central.applyEink();
        }
    }

    function applyEink(): void {
        central.einkApplyPending = true;
        einkApplyDelay.restart();
    }

    Timer {
        id: einkApplyDelay
        interval: 150
        onTriggered: {
            if (einkApply.running)
                return;
            central.einkApplyPending = false;
            central.einkMessage = "";
            einkApply.command = ["python3", Theme.configHome + "/quickshell/folio-hypr/folio-eink-2.py",
                                 "--apply", central.eink ? "on" : "off"];
            einkApply.running = true;
        }
    }

    Process {
        id: einkApply
        stderr: StdioCollector { id: einkApplyError }
        onExited: (exitCode, exitStatus) => {
            if (exitCode !== 0 || exitStatus !== 0) {
                central.einkMessage = "Falha no e-ink. Veja os Ajustes.";
                console.warn("Folio E-ink:", einkApplyError.text);
            }
            if (central.einkApplyPending)
                einkApplyDelay.restart();
        }
    }
'''

QML_SETTINGS = '''                        Heading { text: "Apps sem e-ink" }
                        RowLayout {
                            Layout.fillWidth: true
                            Basic.TextField {
                                id: einkApps
                                Layout.fillWidth: true
                                placeholderText: "helium, firefox"
                                Accessible.name: "Classes de apps sem e-ink, separadas por vírgula"
                                onAccepted: einkSave.clicked()
                            }
                            Action {
                                id: einkSave
                                text: "Salvar"
                                onClicked: einkExceptions.setText(einkApps.text.trim() + "\\n")
                            }
                        }
                        Caption {
                            Layout.fillWidth: true
                            text: einkApplyError.text.trim() || central.einkMessage
                            visible: central.einkMessage !== ""
                        }
'''

QML_THEME = '''    // Temas do E-ink
    property bool einkThemesOpen: false
    property string einkThemeName: "papel"

    FileView {
        id: einkThemeFile
        path: Theme.configHome + "/quickshell/folio-hypr/eink-theme"
        watchChanges: true
        onFileChanged: reload()
        onSaved: reload()
        onLoaded: {
            central.einkThemeName = text().trim();
            if (central.eink) central.applyEink();
        }
        onSaveFailed: central.einkMessage = "Falha ao salvar o tema."
    }

'''

QML_PALETTE = '''                        ColumnLayout {
                            Layout.fillWidth: true
                            visible: central.einkThemesOpen
                            Heading { text: "Temas do e-ink" }
                            RowLayout {
                                Layout.fillWidth: true
                                Repeater {
                                    model: THEME_LIST
                                    delegate: Action {
                                        required property var modelData
                                        Layout.fillWidth: true
                                        text: modelData.label
                                        active: central.einkThemeName === modelData.key
                                        Accessible.name: "Tema e-ink " + modelData.label
                                        onClicked: einkThemeFile.setText(modelData.key + "\\n")
                                    }
                                }
                            }
                        }
'''

PLUGIN = "hl.plugin and hl.plugin.HyprWindowShade"


def hyprctl(*args):
    result = subprocess.run(
        ["hyprctl", *args], text=True, capture_output=True, check=False, timeout=8,
    )
    if result.returncode:
        raise ValueError((result.stderr or result.stdout).strip() or "Falha no hyprctl.")
    return result.stdout.strip()


def require_plugin(load=False):
    version = json.loads(hyprctl("-j", "version")).get("version", "")
    if not re.match(r"^v?0\.57(?:\.|$)", version):
        raise ValueError(f"Esta edição foi preparada para o Hyprland 0.57. Versão encontrada: {version or 'desconhecida'}.")
    probe = f"type({PLUGIN} and hl.plugin.HyprWindowShade.layershader)"
    if hyprctl("repl", probe) == "function":
        return
    if load and which("hyprpm"):
        subprocess.run(["hyprpm", "reload", "-n"], capture_output=True, check=False, timeout=8)
        if hyprctl("repl", probe) == "function":
            return
    raise ValueError("Carregue o HyprWindowShade com hyprpm antes de usar o e-ink 2.0.")


def lua_string(value):
    return json.dumps(value, ensure_ascii=False)


def class_filter(values):
    classes = sorted({entry.strip() for entry in re.split(r"[,\n]", values) if entry.strip()})
    if any(any(ord(char) < 32 or ord(char) == 127 for char in value) for value in classes):
        raise ValueError("Remova os caracteres de controle da lista de apps.")
    if not classes:
        return ".*"
    # RE2 aceita estes escapes. Espaços e outros caracteres literais vão intactos.
    escaped = [re.sub(r"([.\\+*?\[\](){}^$|])", r"\\\1", value) for value in classes]
    return "negative:(?i)^(?:" + "|".join(escaped) + ")$"


def renderer():
    return RENDERER.read_text().strip() if RENDERER.exists() else "janela"


def screen_shader_path(theme):
    return SHADER.with_name(f"eink-folio-tela-{theme}.frag")


def screen_shader_option():
    return json.loads(hyprctl("-j", "getoption", "decoration:screen_shader")).get("str")


def apply_screen(enabled):
    current = screen_shader_option()
    themes = (*THEMES, *DUOTONES, *EXTRA_DUOTONES)
    owned = {str(SHADER), str(LEGACY_SHADER), *(str(screen_shader_path(key)) for key, *_ in themes)}
    if current not in ("", "[[EMPTY]]") and current not in owned:
        if enabled:
            raise ValueError("Desative o filtro global atual antes de ligar o e-ink.")
        return
    if enabled:
        path = str(update_shader(screen=True))
    elif current in owned:
        path = ""
    else:
        return
    if path != current:
        result = hyprctl("eval", f"hl.config({{ decoration = {{ screen_shader = {lua_string(path)} }} }})")
        if result != "ok":
            raise ValueError(result or "O Hyprland não confirmou a alteração.")


def apply(enabled):
    if renderer() == "tela":
        apply_screen(enabled)
    else:
        apply_window(enabled)


def apply_window(enabled):
    require_plugin(load=enabled)
    global_shader = screen_shader_option()
    if not isinstance(global_shader, str):
        raise ValueError("Não consegui identificar o filtro global ativo.")
    legacy = global_shader == str(LEGACY_SHADER)
    # Hyprland can report an empty string option as [[EMPTY]].
    if enabled and global_shader not in ("", "[[EMPTY]]") and not legacy:
        raise ValueError("Desative o filtro global atual antes de ligar o e-ink 2.0.")

    if enabled:
        update_shader()
    options = class_filter(EXCEPTIONS.read_text()) if enabled else ".*"
    active = "true" if enabled else "false"
    layer_shader = str(SHADER) if enabled else "clear"
    rules = f"""
local common = {{class = {lua_string(options)}, fullscreen = false}}
local full = {{class = {lua_string(options)}, fullscreen = true}}
local rule = hl.window_rule({{
    name = "folio-eink-2", match = common, tag = {lua_string("+shader:" + str(SHADER))}
}})
local fullRule = hl.window_rule({{
    name = "folio-eink-2-fullscreen", match = full, tag = {lua_string("+shader_fullscreen:" + str(SHADER))}
}})
rule:set_enabled({active})
fullRule:set_enabled({active})
hl.plugin.HyprWindowShade.layershader("*", {lua_string(layer_shader)})
"""

    if legacy:
        rules += '\nhl.config({decoration = {screen_shader = ""}})\n'
    result = hyprctl("eval", rules)
    if result != "ok":
        raise ValueError(result or "O Hyprland não confirmou a alteração.")


def patched_panel(source):
    if MARKER in source:
        return source
    legacy_function = re.compile(
        r"^    function applyEink\(\): void \{\n"
        r"(?:(?!^    \}).*\n)*?^    \}\n",
        flags=re.MULTILINE,
    )
    handlers = list(legacy_function.finditer(source))
    if (
        len(handlers) != 1
        or "screen_shader" not in handlers[0].group()
        or 'glyph: "eink"' not in source
        or "id: einkMode" not in source
    ):
        raise ValueError("Instale primeiro a versão do E-ink com o botão na segunda fileira.")
    source = legacy_function.sub(lambda _: QML_BACKEND, source, count=1)
    keyboard = '    keyboard: opened && focusTimer.editingTask\n'
    layer = '    layer: "above"\n'
    keyboard_anchor = keyboard if keyboard in source else layer
    keyboard_value = (
        '    keyboard: opened && (focusTimer.editingTask || settingsOpen)\n'
        if keyboard_anchor == keyboard
        else layer + '    keyboard: opened && settingsOpen\n'
    )
    appearance_heading = '                        Heading { text: "Quick Settings appearance" }\n'
    if appearance_heading not in source:
        appearance_heading = '                        Heading { text: "Aparência da central" }\n'
    replacements = {
        'import Quickshell.Io\n': 'import Quickshell.Io\nimport Quickshell.Hyprland\n',
        keyboard_anchor: keyboard_value,
        appearance_heading: appearance_heading + QML_SETTINGS,
        'text: central.recordError || (central.recording ?':
            'text: central.einkMessage || central.recordError || (central.recording ?',
    }
    if 'import Quickshell.Hyprland\n' in source:
        del replacements['import Quickshell.Io\n']
    for old, new in replacements.items():
        if source.count(old) != 1:
            raise ValueError(f"O painel tem um layout diferente. Trecho esperado: {old.strip()}")
        source = source.replace(old, new, 1)
    source = source.replace(
        'central.eink = text().trim() === "on";\n            if (central.eink) central.applyEink();',
        'central.eink = text().trim() === "on";\n            central.applyEink();',
    )
    return source.replace("Alternar modo e-ink da tela inteira", "Alternar modo e-ink")


def write_atomic(path, content, mode=0o644):
    with NamedTemporaryFile(mode="w", encoding="utf-8", dir=path.parent, delete=False) as file:
        temporary = Path(file.name)
        file.write(content)
    try:
        temporary.chmod(mode)
        temporary.replace(path)
    finally:
        temporary.unlink(missing_ok=True)


def update_shader(screen=False):
    theme = THEME.read_text().strip()
    colors = {key: values for key, _, values in THEMES}
    duotones = {key: (ink, paper) for key, _, ink, paper in (*DUOTONES, *EXTRA_DUOTONES)}
    if theme in colors:
        finish = f"fragColor = vec4(vec3({colors[theme]}) * (tone * color.a), color.a);"
    elif theme in duotones:
        ink, paper = (glsl_rgb(color) for color in duotones[theme])
        finish = (
            f"vec3 themed = mix({ink}, {paper}, tone);\n"
            "    fragColor = vec4(themed * color.a, color.a);"
        )
    else:
        raise ValueError(f"Tema de e-ink desconhecido: {theme}")
    shader = GLSL.replace("TEMA_ACABAMENTO", finish)
    path = SHADER
    if screen:
        path = screen_shader_path(theme)
        shader = shader.replace(
            "    float tone = 0.06 + 0.89 * mix(inverted, sqrt(inverted), 0.16);",
            "    float tone = smoothstep(0.08, 0.92, inverted);",
        )
    if not path.is_file() or path.read_text() != shader:
        write_atomic(path, shader)
    return path


def glsl_rgb(hex_color):
    channels = (int(hex_color[start:start + 2], 16) / 255 for start in (0, 2, 4))
    return "vec3(" + ", ".join(f"{channel:.6f}" for channel in channels) + ")"


def theme_palette():
    model = original_theme_model()
    return QML_PALETTE.replace("THEME_LIST", json.dumps(model, ensure_ascii=False))


def add_themes(source):
    if THEME_MARKER in source:
        return source

    palette = theme_palette()
    right_click = '''                                MouseArea {
                                    anchors.fill: parent
                                    acceptedButtons: Qt.RightButton
                                    onClicked: central.einkThemesOpen = !central.einkThemesOpen
                                }
'''
    button = re.compile(
        r'(?m)^                                glyph: "eink"\n'
        r'.*?^                                onClicked: \{',
        flags=re.DOTALL,
    )
    matches = list(button.finditer(source))
    if len(matches) != 1:
        raise ValueError("O botão e-ink esperado não foi encontrado.")
    match = matches[0]
    click_handler = match.end() - len("                                onClicked: {")
    palette_anchor = (
        '                            Item { Layout.fillWidth: true }\n'
        '                        }\n'
        '                        Caption {\n'
    )
    row = source.find(palette_anchor, match.end())
    if row < 0:
        raise ValueError("A segunda fileira dos controles rápidos não foi encontrada.")
    after_row = row + len(palette_anchor) - len('                        Caption {\n')
    source = source[:after_row] + palette + source[after_row:]
    source = source[:click_handler] + right_click + source[click_handler:]

    dismiss = '    function dismiss(): void {\n'
    backend = f"    {MARKER}\n"
    if source.count(dismiss) != 1 or source.count(backend) != 1:
        raise ValueError("A Central rápida não tem a estrutura esperada do e-ink 2.0.")
    source = source.replace(dismiss, dismiss + '        einkThemesOpen = false;\n', 1)
    return source.replace(backend, backend + QML_THEME, 1)


def move_exceptions_into_menu(source):
    if MENU_MARKER in source:
        return source
    palette = theme_palette()
    if source.count(palette) != 1 or source.count(QML_SETTINGS) != 1:
        raise ValueError("Não encontrei os controles originais de temas e exceções.")
    closing = "                        }\n"
    exceptions = "".join(f"    {line}" for line in QML_SETTINGS.splitlines(keepends=True))
    menu = palette[:-len(closing)] + f"                            {MENU_MARKER}\n" + exceptions + closing
    source = source.replace(QML_SETTINGS, "", 1).replace(palette, menu, 1)

    keyboard_variants = {
        '    keyboard: opened && (focusTimer.editingTask || settingsOpen)\n':
            '    keyboard: opened && (focusTimer.editingTask || einkThemesOpen)\n',
        '    keyboard: opened && settingsOpen\n':
            '    keyboard: opened && einkThemesOpen\n',
    }
    for old, new in keyboard_variants.items():
        if source.count(old) == 1:
            source = source.replace(old, new, 1)
            break
    else:
        raise ValueError("Não encontrei o controle de teclado da Central rápida.")

    exceptions_file = '        path: Theme.configHome + "/quickshell/folio-hypr/eink-exceptions"\n'
    watcher = exceptions_file + '        watchChanges: true\n        onFileChanged: reload()\n'
    if source.count(watcher) != 1:
        raise ValueError("Não encontrei o arquivo de exceções da Central rápida.")
    return source.replace(watcher, watcher + '        onSaved: reload()\n', 1).replace(
        "Falha no e-ink. Veja os Ajustes.", "Falha no e-ink. Veja o menu do botão."
    )


def add_duotone_picker(source):
    if PALETTE_MARKER in source:
        return source
    old_palette = theme_palette()
    close = "                        }\n"
    old_picker = old_palette[:-len(close)]
    heading = '                            Heading { text: "Temas do e-ink" }\n'
    row = '                            RowLayout {\n'
    model = [{"key": key, "label": label} for key, label, *_ in (*DUOTONES, *THEMES)]
    old_model = original_theme_model()
    new_picker = old_picker.replace(
        heading + row,
        heading + f"                            {PALETTE_MARKER}\n"
        '                            GridLayout {\n                                columns: 3\n',
        1,
    ).replace(
        json.dumps(old_model, ensure_ascii=False),
        json.dumps(model, ensure_ascii=False),
        1,
    )
    if source.count(old_picker) != 1:
        raise ValueError("Não encontrei o seletor de temas a atualizar.")
    return source.replace(old_picker, new_picker, 1)


def original_theme_model():
    return [
        {"key": "papel", "label": "Papel"},
        {"key": "azul", "label": "Azul"},
        {"key": "verde", "label": "Verde"},
        {"key": "lilas", "label": "Lilás"},
    ]


def fix_selection(source):
    if SELECTION_MARKER in source:
        return source

    backend = '''    // Seleção confirmada de tema
    property bool einkThemesOpen: false
    property string einkThemeName: "papel"
    property string einkThemePending: ""
    property bool einkThemeReady: false

    function selectEinkTheme(key): void {
        if (!einkThemeReady || einkThemePending !== "" || key === einkThemeName)
            return;
        einkThemePending = key;
        einkThemeFile.setText(key + "\\n");
    }

    FileView {
        id: einkThemeFile
        path: Theme.configHome + "/quickshell/folio-hypr/eink-theme"
        onLoaded: {
            central.einkThemeName = text().trim() || "papel";
            central.einkThemeReady = true;
        }
        onSaved: {
            central.einkThemeName = central.einkThemePending;
            central.einkThemePending = "";
            central.einkMessage = "";
            if (central.eink) central.applyEink();
        }
        onSaveFailed: {
            central.einkThemePending = "";
            central.einkMessage = "Falha ao salvar o tema.";
        }
    }

'''
    old_controls = '''                                        text: modelData.label
                                        active: central.einkThemeName === modelData.key
                                        Accessible.name: "Tema e-ink " + modelData.label
                                        onClicked: einkThemeFile.setText(modelData.key + "\\n")
'''
    new_controls = '''                                        text: (active ? "✓ " : "") + modelData.label
                                        active: central.einkThemeName === modelData.key
                                        enabled: central.einkThemeReady && central.einkThemePending === ""
                                        Accessible.name: modelData.label + (active ? ", selecionado" : "")
                                        onClicked: central.selectEinkTheme(modelData.key)
'''
    if source.count(QML_THEME) != 1 or source.count(old_controls) != 1:
        raise ValueError("Não encontrei os controles de seleção do e-ink para atualizar.")
    source = source.replace(QML_THEME, f"    {THEME_MARKER}\n" + backend, 1)
    source = source.replace(old_controls, new_controls, 1)
    old_blue = json.dumps({"key": "azul", "label": "Azul"}, ensure_ascii=False)
    new_blue = json.dumps({"key": "azul", "label": "Azul / Creme"}, ensure_ascii=False)
    return source.replace(old_blue, new_blue, 1)


def refresh_theme_list(source):
    picker_model = re.compile(
        r'(^[ \t]+// Paletas de duas cores\n'
        r'[ \t]+GridLayout \{\n'
        r'[ \t]+columns: 3\n'
        r'[ \t]+Layout.fillWidth: true\n'
        r'[ \t]+Repeater \{\n'
        r'[ \t]+model: )\[[^\n]*\]',
        re.MULTILINE,
    )
    presets = (*DUOTONES, *THEMES, *EXTRA_DUOTONES)
    model = json.dumps([{"key": key, "label": label} for key, label, *_ in presets], ensure_ascii=False)
    updated, count = picker_model.subn(lambda match: match[1] + model, source)
    if count != 1:
        raise ValueError("Não encontrei a lista de temas do painel e-ink.")
    return updated


def update_renderer_controls(source, screen):
    marker = "    // Folio E-ink 2.0\n"
    declaration = re.compile(r"^    readonly property bool einkScreenRenderer: (?:true|false)\n", re.M)
    line = f"    readonly property bool einkScreenRenderer: {str(screen).lower()}\n"
    source, count = declaration.subn(line, source, count=1)
    if count:
        return source
    heading = 'Heading { text: "Apps sem e-ink" }'
    if source.count(marker) != 1 or source.count(heading) != 1:
        raise ValueError("Não encontrei os controles de exceções do e-ink.")
    source = source.replace(marker, marker + line, 1)
    source = source.replace(
        heading,
        'Heading { text: central.einkScreenRenderer ? "Tela inteira (inclui todos os apps)" : "Apps sem e-ink" }',
        1,
    )
    for control in ("einkApps", "einkSave"):
        source, count = re.subn(
            rf"^( +)id: {control}$",
            lambda match: match[0] + "\n" + match[1] + "visible: !central.einkScreenRenderer",
            source,
            count=1,
            flags=re.M,
        )
        if count != 1:
            raise ValueError("Não encontrei os controles de exceções do e-ink.")
    return source


def install(mode=None):
    if not PANEL.is_file():
        raise ValueError(f"Central rápida do Folio G14 ausente: {PANEL}")
    original = PANEL.read_text()
    patched = move_exceptions_into_menu(add_themes(patched_panel(original)))
    patched = refresh_theme_list(fix_selection(add_duotone_picker(patched)))
    previous = renderer()
    mode = mode or previous
    patched = update_renderer_controls(patched, mode == "tela")
    if mode == "janela":
        require_plugin()
    if previous != mode:
        if previous == "janela" and hyprctl("repl", f"type({PLUGIN} and hl.plugin.HyprWindowShade.layershader)") == "function":
            apply_window(False)
        apply_screen(False)
    SHADER.parent.mkdir(parents=True, exist_ok=True)
    if not THEME.exists():
        with THEME.open("x", encoding="utf-8") as file:
            file.write("papel\n")
    elif THEME.read_text().strip() in REMOVED_THEMES:
        write_atomic(THEME, "papel\n")
        print("O tema salvo foi removido. Papel foi selecionado.")
    update_shader(screen=mode == "tela")
    write_atomic(RENDERER, mode + "\n")
    write_atomic(CONTROLLER, Path(__file__).read_text())
    if not EXCEPTIONS.exists():
        with EXCEPTIONS.open("x", encoding="utf-8") as file:
            file.write("helium\n")
    if patched != original:
        timestamp = datetime.now().strftime("%Y%m%d-%H%M%S-%f")
        backup = PANEL.with_name(f"{PANEL.name}.before-eink-atualizacao-{timestamp}")
        copy2(PANEL, backup)
        write_atomic(PANEL, patched, PANEL.stat().st_mode & 0o777)
        print(f"Cópia do painel anterior: {backup}")
    print("E-ink atualizado. Reinicie desktop-shell-hypr.service na sua sessão.")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    options = parser.add_mutually_exclusive_group()
    options.add_argument("--apply", choices=("on", "off"))
    options.add_argument("--modo", choices=("tela", "janela"), help="altera onde o filtro de cor é aplicado")
    args = parser.parse_args()
    try:
        if not which("hyprctl"):
            raise ValueError("Execute dentro da sessão Hyprland do G14.")
        if args.apply is None:
            install(args.modo)
        else:
            apply(args.apply == "on")
    except (ValueError, OSError, subprocess.TimeoutExpired) as error:
        print(error, file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
