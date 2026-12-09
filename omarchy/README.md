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

- Para instalar só o tema: Omarchy e `git`.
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
somente o tema. Não exigem o ZIP, uma conta GitHub nem a instalação anterior
do Folio. O clone ignora a configuração local que troca URLs HTTPS por SSH.

```bash
GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1 git clone https://github.com/carlossvitor/fck-my-computer-g14-hyperlnd.git "$HOME/Downloads/folio-omarchy-github"
bash "$HOME/Downloads/folio-omarchy-github/omarchy/install.sh" --theme-only
```

Depois, pressione **Super+Ctrl+T**: **Folio** aparece na lista de temas do
Omarchy. O modo `--theme-only` troca as cores e o fundo; a barra continua a do
Omarchy. Para atualizar o tema após mudanças no GitHub:

```bash
GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1 git -C "$HOME/Downloads/folio-omarchy-github" pull --ff-only
bash "$HOME/Downloads/folio-omarchy-github/omarchy/install.sh" --theme-only
```

## Trocar também a barra ao escolher o tema

Se a base original do Folio estiver em `~/.config/quickshell/folio`, instale a
integração da barra uma vez pelo mesmo clone:

```bash
bash "$HOME/Downloads/folio-omarchy-github/omarchy/install.sh" --with-bar
```

Depois disso, escolher **Folio** em Super+Ctrl+T inicia a barra Folio e oculta
somente a barra do Omarchy. Escolher outro tema encerra a barra Folio e restaura
a barra do Omarchy. O menu, os painéis, as notificações e a tela de bloqueio do
Omarchy continuam funcionando. A troca da barra usa os ganchos `theme-set` e
`post-boot` do Omarchy. Essa opção não altera os atalhos nem a configuração de
teclado do Hyprland.

Para instalar também a captura Glyph e a visão geral Win+T do piloto, use o
modo completo:

```bash
bash "$HOME/Downloads/folio-omarchy-github/omarchy/install.sh"
```

O repositório público contém a integração e o tema, mas não a base original do
Folio. Sem `~/.config/quickshell/folio/shell.qml`, é possível instalar apenas
as cores e o fundo.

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
4. No modo `--with-bar` ou completo, confirme que Folio mostra a barra Folio e
   outro tema restaura a barra Omarchy.
5. No modo completo, confira o Shiftray ao lado dos ícones de bandeja.

O código foi conferido fora de uma sessão Omarchy. O resultado da barra,
captura e atalhos ainda precisa ser confirmado no G14 com Omarchy instalado.

Referências: [temas](https://omarchy.org/manual/making-your-own-theme/),
[configuração Hyprland](https://omarchy.org/manual/dotfiles/),
[barra do Omarchy](https://omarchy.org/manual/the-top-bar/).
