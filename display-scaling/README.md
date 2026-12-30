# Modos de tela esticados no G14

Os plugins são opcionais. Compile com os cabeçalhos da mesma versão do
Hyprland em execução. São necessários um compilador C++23 e os módulos
`pkg-config` de Hyprland, Lua e libdrm.

A partir da pasta `display-scaling`, execute:

```bash
plugin_dir="$HOME/Projects/folio-screen-scaling"
install -d "$plugin_dir"
g++ -std=c++23 -shared -fPIC $(pkg-config --cflags hyprland lua libdrm) \
    logical.cpp -o "$plugin_dir/logical.so"
g++ -std=c++23 -shared -fPIC $(pkg-config --cflags hyprland lua libdrm) \
    scaling.cpp -o "$plugin_dir/scaling-lua.so" $(pkg-config --libs libdrm)
install -m 0644 logical.frag "$plugin_dir/logical.frag"
```

O painel **Display** oferece o modo conforme a saída disponível. Em
`eDP-1`, o plugin ajusta o escalonamento DRM. Em `eDP-2`, a opção usa a
saída interna sozinha em 2880×1800 a 120 Hz e aplica a área lógica de
1650×1200. A prévia pode ser revertida com Escape.
