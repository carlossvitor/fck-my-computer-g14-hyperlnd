# Folio para Omarchy

O diretório `theme/` contém a paleta original do Folio para o sistema de temas
do Omarchy. `install.sh` registra o tema **folio** no seletor, gera um fundo
escuro pontilhado e aplica a paleta à barra, menus, terminal e demais programas
que o Omarchy já colore.

O modo completo também copia a instalação local do Folio para um processo
Quickshell separado, inicia a captura do Glyph e instala a visão geral Hymission
em Win+T, com a faixa lateral para arrastar janelas entre workspaces. A barra
do Omarchy fica oculta, mas seus menus, painéis, notificações e bloqueio
continuam ativos. Os espaços de 14/6 px e o foco pelo mouse acompanham o piloto
Hyprland do G14. O Shiftray, quando instalado, inicia recolhido na bandeja.

## Requisitos

- Omarchy com configuração Hyprland em Lua (`~/.config/hypr/*.lua`).
- Para o modo completo: o Folio original em `~/.config/quickshell/folio`, com
  `shell.qml`; sessão Omarchy/Hyprland aberta; `qs`, `hyprpm`, `grim`, `vips`,
  `wl-copy` e `xdg-user-dir`. O instalador do Hymission usa `sudo pacman` para
  `hyprpm` e `gtk4-layer-shell`, se necessário.
- A base privada do Folio não é incluída neste repositório. No G14 onde o
  piloto foi testado, ela já está instalada.

## Instalar no G14

Dentro da sessão Omarchy, no clone deste repositório:

```bash
bash omarchy/install.sh
```

Para instalar só a aparência, sem Folio, Glyph e Hymission:

```bash
bash omarchy/install.sh --theme-only
```

Depois, **Folio** aparece no seletor de temas do Omarchy. O modo completo
substitui os atalhos padrões do Omarchy: Win+T (flutuar janela), Print, Win+S
e Win+Shift+S. Win+T passa a abrir a visão geral; os atalhos de captura passam
a abrir o Glyph. Os outros atalhos do Omarchy permanecem.

O instalador guarda cópias dos arquivos que modifica em
`~/.local/state/folio-omarchy/backups/`. Ele não altera a sessão Hyprland G14
do piloto nem a instalação original do Folio. Para ver erros do compositor e
dos dois processos:

```bash
hyprctl configerrors
systemctl --user status folio-omarchy.service glyph-shot-omarchy.service --no-pager
```

## Verificação

1. Escolha **Folio** no seletor e confira o fundo e as cores.
2. Pressione Win+T com duas janelas abertas; arraste uma prévia para outra
   área na faixa lateral.
3. Pressione Print e faça uma captura pelo Glyph.
4. Confirme a barra Folio e o Shiftray ao lado dos ícones de bandeja.

O código foi conferido fora de uma sessão Omarchy. O resultado da barra,
captura e atalhos ainda precisa ser confirmado no G14 com Omarchy instalado.

Referências: [temas](https://omarchy.org/manual/making-your-own-theme/),
[configuração Hyprland](https://omarchy.org/manual/dotfiles/),
[barra do Omarchy](https://omarchy.org/manual/the-top-bar/).
