# Folio para Omarchy

O diretório `theme/` contém a paleta original do Folio para o sistema de temas
do Omarchy. `install.sh` registra o tema **folio** no seletor, gera um fundo
escuro pontilhado e aplica a paleta à barra, menus, terminal e demais programas
que o Omarchy já colore.

O modo completo também instala a base Folio incluída neste repositório em um
processo Quickshell separado, inicia a captura do Glyph e instala a visão geral
Hymission
em Win+T, com a faixa lateral para arrastar janelas entre workspaces. A barra
do Omarchy é substituída por um plugin sem superfície, mas seus menus, painéis, notificações e bloqueio
continuam ativos. Os espaços de 14/6 px e o foco pelo mouse acompanham o piloto
Hyprland do G14. O Shiftray, quando instalado, inicia recolhido na bandeja.

## Requisitos

- Para instalar só o tema: Omarchy e `git`.
- Para o modo completo: Omarchy com configuração Hyprland em Lua
  (`~/.config/hypr/*.lua`).
- Para a barra: sessão Omarchy/Hyprland aberta e `qs` instalado. O instalador
  usa `omarchy/folio-base` deste repositório, sem depender de outro diretório.
- Para o modo completo: `hyprpm`, `grim`, `vips`,
  `wl-copy` e `xdg-user-dir`. O instalador do Hymission usa `sudo pacman` para
  `hyprpm` e `gtk4-layer-shell`, se necessário.

## Instalar o tema e a barra a partir do GitHub

Na sessão Omarchy, estes comandos baixam o repositório público e instalam o
tema com a barra Folio. Não exigem o ZIP, uma conta GitHub nem a instalação
anterior do Folio. O clone ignora a configuração local que troca URLs HTTPS
por SSH.

```bash
GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1 git clone https://github.com/carlossvitor/fck-my-computer-g14-hyperlnd.git "$HOME/Downloads/folio-omarchy-github"
bash "$HOME/Downloads/folio-omarchy-github/omarchy/install.sh" --with-bar
```

Depois, pressione **Super+Ctrl+T**: **Folio** aparece na lista de temas do
Omarchy. Para atualizar após mudanças no GitHub:

```bash
GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1 git -C "$HOME/Downloads/folio-omarchy-github" pull --ff-only
bash "$HOME/Downloads/folio-omarchy-github/omarchy/install.sh" --with-bar
```

## Como a troca funciona

Escolher **Folio** em Super+Ctrl+T inicia a barra Folio e seleciona o plugin
`folio.empty-bar` no lugar da barra nativa. Escolher outro tema encerra a barra
Folio e restaura o plugin da barra que estava selecionado antes. O menu, os
painéis, as notificações e a tela de bloqueio do
Omarchy continuam funcionando. A troca da barra usa os ganchos `theme-set` e
`post-boot` do Omarchy. Essa opção não altera os atalhos nem a configuração de
teclado do Hyprland.
O plugin selecionado fica salvo em `shell.json`, inclusive após reiniciar o
shell ou mudar a escala do monitor. O instalador valida o plugin antes de
instalá-lo. Se a barra Folio não iniciar, o script restaura a barra anterior.

Para atualizar somente a integração da barra após instalar pelo GitHub:

```bash
GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1 git -C "$HOME/Downloads/folio-omarchy-github" pull --ff-only
bash "$HOME/Downloads/folio-omarchy-github/omarchy/repair-bar.sh"
```

Na barra Folio, clicar em **WI-FI** abre o painel de rede do Omarchy; clicar
em **bat** abre o painel de energia do Omarchy. O estado exibido na barra vem
dos mesmos serviços de rede e bateria do sistema. Os atalhos originais
Super+Ctrl+N e Super+Ctrl+P continuam disponíveis.

Para instalar só as cores e o fundo, mantendo a barra Omarchy, use
`bash "$HOME/Downloads/folio-omarchy-github/omarchy/install.sh" --theme-only`.

Para instalar também a captura Glyph e a visão geral Win+T do piloto, use o
modo completo:

```bash
bash "$HOME/Downloads/folio-omarchy-github/omarchy/install.sh"
```

O repositório público contém a base da barra Folio necessária para essa
instalação. O arquivo pessoal `who.json` da instalação original não é publicado.

O modo completo aplica os atalhos do piloto Hyprland documentados em
[`BINDINGS.md`](../BINDINGS.md) sobre os padrões do Omarchy. Inclui launcher
Folio, Helium, gerenciador de arquivos padrão (Win+E), janelas, áreas de trabalho, grupos, Glyph, Hymission,
teclas de mídia e atalhos ASUS. Atalhos do Omarchy sem equivalente no piloto
permanecem; Super+Ctrl+T continua abrindo o seletor de temas. Os atalhos que
chamam programas externos, como Helium, 1Password e os scripts ASUS do G14,
dependem de eles estarem instalados nessa máquina. `--with-bar` não modifica
atalhos; execute o modo completo para aplicar o mapa do piloto. Os atalhos de
launcher em Super+Tab, ajuda, bloqueio e energia voltam aos controles do Omarchy
quando a barra Folio não está em execução. Super+Espaço sempre abre o menu do
Omarchy; Super+Shift+V abre o histórico da área de transferência do Omarchy.
O instalador também remove os
atalhos padrão ligados a códigos físicos das teclas 1–0, `-`, crase e `/`,
que de outra forma poderiam disparar junto com os atalhos Folio.

Para atualizar somente os atalhos em uma instalação já feita, sem reinstalar
a barra, Glyph e Hymission:

```bash
bash "$HOME/Downloads/folio-omarchy-github/omarchy/apply-bindings.sh"
```

## Teclado US Internacional

Se `input.lua` mostra `error loading module 'hypr.input'` depois de editar o
exemplo comentado do Omarchy, use este script do repositório para gravar uma
configuração mínima de **US Internacional com teclas mortas**:

```bash
bash "$HOME/Downloads/folio-omarchy-github/omarchy/keyboard-us-intl.sh"
```

Ele salva o `input.lua` anterior em `~/.local/state/folio-omarchy/backups/`,
substitui as opções pessoais de entrada do arquivo e recarrega o Hyprland.
Confira que `hyprctl configerrors` não mostra erros e que a variante exibida é
`intl`. Teste apóstrofo seguido de `a`: o resultado deve ser `á`.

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
