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

- Para instalar só o tema: Omarchy, `git` e GitHub CLI (`gh`) autenticado na
  conta com acesso ao repositório privado.
- Para o modo completo: Omarchy com configuração Hyprland em Lua
  (`~/.config/hypr/*.lua`).
- Para o modo completo: o Folio original em `~/.config/quickshell/folio`, com
  `shell.qml`; sessão Omarchy/Hyprland aberta; `qs`, `hyprpm`, `grim`, `vips`,
  `wl-copy` e `xdg-user-dir`. O instalador do Hymission usa `sudo pacman` para
  `hyprpm` e `gtk4-layer-shell`, se necessário.
- A base privada do Folio não é incluída neste repositório. No G14 onde o
  piloto foi testado, ela já está instalada.

## Instalar o tema a partir do GitHub

Na sessão Omarchy, estes comandos baixam o repositório privado e instalam
somente o tema. Não exigem o ZIP nem a instalação anterior do Folio. Como o
repositório é privado, entre na conta `carlossvitor` pelo GitHub CLI antes de
clonar. Uma senha digitada no prompt do `git clone` não autentica no GitHub.
O clone abaixo ignora a configuração local que troca URLs HTTPS por SSH.

```bash
gh auth login --hostname github.com --git-protocol https --web
GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1 gh repo clone carlossvitor/fck-my-computer-g14-hyperlnd "$HOME/Downloads/folio-omarchy-github"
bash "$HOME/Downloads/folio-omarchy-github/omarchy/install.sh" --theme-only
```

Depois, pressione **Super+Ctrl+T**: **Folio** aparece na lista de temas do
Omarchy. Para atualizar o tema após mudanças no GitHub:

```bash
GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1 git -c 'credential.helper=!gh auth git-credential' -C "$HOME/Downloads/folio-omarchy-github" pull --ff-only
bash "$HOME/Downloads/folio-omarchy-github/omarchy/install.sh" --theme-only
```

## Instalação completa no G14 já configurado

Se a base original do Folio já estiver em `~/.config/quickshell/folio`, o mesmo
clone também permite instalar a barra, o Glyph e a visão geral:

```bash
bash "$HOME/Downloads/folio-omarchy-github/omarchy/install.sh"
```

O modo completo substitui os atalhos padrões do Omarchy: Win+T (flutuar
janela), Print, Win+S e Win+Shift+S. Win+T passa a abrir a visão geral; os atalhos de captura passam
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
2. Somente no modo completo, pressione Win+T com duas janelas abertas; arraste
   uma prévia para outra área na faixa lateral.
3. No modo completo, pressione Print e faça uma captura pelo Glyph.
4. No modo completo, confirme a barra Folio e o Shiftray ao lado dos ícones
   de bandeja.

O código foi conferido fora de uma sessão Omarchy. O resultado da barra,
captura e atalhos ainda precisa ser confirmado no G14 com Omarchy instalado.

Referências: [temas](https://omarchy.org/manual/making-your-own-theme/),
[configuração Hyprland](https://omarchy.org/manual/dotfiles/),
[barra do Omarchy](https://omarchy.org/manual/the-top-bar/).
