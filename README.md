# Hyprland no G14

## Omarchy

Há agora um [tema Folio para Omarchy](omarchy/README.md), com a base da barra
incluída e instaladores separados para a barra Folio, captura Glyph e visão
geral Win+T. Use o instalador
em `omarchy/install.sh` somente dentro de uma sessão Omarchy; a sessão piloto
Hyprland descrita abaixo continua independente.

Este repositório reúne a configuração Hyprland, as adaptações do Folio e a
captura de tela do Glyph que Carlos testou no G14. A base do Folio e as demais
configurações originais estão no repositório privado
`carlossvitor/fckmycomputer-g14`. O instalador da sessão piloto copia o Folio já presente em
`~/.config/quickshell/folio`; portanto, este pacote ainda depende dessa
instalação para funcionar.

O instalador cria duas sessões **paralelas** às sessões SwayFX:
`Hyprland G14 (AMD)` e `Hyprland G14 (HDMI)`. O instalador não remove o SwayFX nem o
Folio original. A opção HDMI precisa do modo Standard/Hybrid do Shiftray.

## O que está portado neste candidato

- Escala 1,5 da tela interna; monitor externo em modo preferido.
- GPU AMD isolada ou AMD + NVIDIA, conforme a sessão escolhida.
- Atalhos principais do SwayFX, áudio, brilho da tela e do teclado, Shiftray,
  áreas de trabalho e grupos manuais. O mapa completo está
  em `BINDINGS.md`.
- Win+Q fecha a janela, Win+E abre a pasta pessoal no gerenciador padrão, Win+S captura a tela e Win+R
  entra no modo de redimensionamento. Win+Z move a janela com o mouse e
  Win+X redimensiona.
- A janela sob o mouse recebe o foco. O anel animado do `Ring.qml` do Folio
  acompanha a janela ativa, inclusive quando ela é a única janela na área de
  trabalho. As margens externas de 14 px e o espaço de 6 px entre janelas
  seguem os dotfiles do Glyph e deixam mais área útil, como no print.
  Win+Enter abre Kitty no mosaico, dividindo a área com as outras janelas.
- Cópia separada do Folio, com adaptadores Hyprland para janelas, áreas de
  trabalho, escala, saída da sessão e menu de energia.
- Shiftray inicia recolhido na bandeja do Folio, ao lado do Bluetooth quando
  esse ícone estiver disponível. Clique no ícone para abrir o painel flutuante
  no canto superior direito, abaixo da barra.
- Win+T abre uma visão geral das janelas de todas as áreas de trabalho, com
  prévias ao vivo pelo Hymission. A faixa lateral mostra as áreas de trabalho:
  arraste uma prévia até outra área para mover a janela.
- Menu, Pomodoro e notas/tarefas da cópia atual do Folio. A variável do cofre
  Obsidian é copiada da unidade de serviço existente.
- Ferramenta de captura do Glyph em processo separado, sem a barra nem o
  launcher do Glyph. Print, Win+S e Win+Shift+S abrem a seleção de região,
  janela ou tela, com edição e cópia. A gravação exige `gpu-screen-recorder`.
  O instalador inclui a lupa pontilhada e seu shader.
- Bloqueio antes da suspensão, retomada da escala e do Folio, desligamento de
  tela aos 5 minutos, suspensão aos 15 e temporizador de desligamento já
  instalado no sistema.

## Ainda precisa ser conferido no G14

Hyprland, Quickshell e os protocolos de bloqueio/monitor exigem teste na GPU e
na sessão reais. As funções próprias do SwayFX (por exemplo bordas internas)
podem ter diferença visual. `record-window`, `folio-init.py`, o atalho
`kitty-pelo-cursor.py` e a interface do `nm-wayland` ainda têm comandos
específicos do Sway; não conte com eles nesta primeira sessão. O desligamento
automático exige que o timer `folio-idle-poweroff@` e a regra sudoers do backup
estejam instalados no G14.

## Instalação para teste

Clone este repositório no G14 e execute, sem sudo antes do comando. A variável
de ambiente evita que a configuração local do Git troque HTTPS por SSH:

```fish
GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1 git clone https://github.com/carlossvitor/fck-my-computer-g14-hyperlnd.git ~/Downloads/fck-my-computer-g14-hyperlnd
bash ~/Downloads/fck-my-computer-g14-hyperlnd/install.sh
```

Se o piloto anterior já está instalado, execute o atualizador:

```fish
bash ~/Downloads/fck-my-computer-g14-hyperlnd/update.sh
```

Na sessão Hyprland, o atualizador instala `hyprpm` pelo pacman, depois instala
e habilita o Hymission.
Esse plugin é compilado para a versão do Hyprland instalada no G14. Se a
compilação falhar, o atualizador mostra o comando para tentar novamente após
corrigir a dependência indicada pelo `hyprpm`.

Ele atualiza os atalhos, o efeito de foco, a captura Glyph e a inicialização da
sessão. Saia e entre novamente para iniciar o Shiftray na bandeja. A captura exige
`grim`, `vips`, `wl-copy`
e `xdg-user-dir`; o atualizador informa se algum estiver ausente.

Saia da sessão e escolha `Hyprland G14 (AMD)` no SDDM. Para HDMI, use
`Standard/Hybrid` no Shiftray e escolha `Hyprland G14 (HDMI)`.

Confirme nesta ordem: tela e escala, Kitty, Folio, abrir Apps, janelas e áreas
de trabalho, áudio/brilho, trava, suspensão/retomada, grupo Win+G e HDMI.
Se a sessão falhar, volte ao SDDM e escolha a sessão SwayFX anterior. O
instalador guarda uma cópia de qualquer instalação piloto anterior em
`~/.local/state/g14-hypr-migration/`.

Para diagnosticar uma falha na sessão Hyprland:

```fish
hyprctl configerrors
systemctl --user status desktop-shell-hypr.service g14-hypr-idle.service --no-pager
journalctl --user -b -u desktop-shell-hypr.service -n 40 --no-pager
```

A migração só deve substituir a sessão padrão depois desse teste e de portar
as funções listadas como pendentes.

## Painéis do Folio na sessão G14

Em uma sessão G14 já instalada, inclusive a partir de
`9c78b4ff78f045b170335ca413e64d8536f4bbd7`, execute como usuário normal:

```bash
bash update.sh --panels-only
```

Esse modo atualiza os arquivos dos painéis em `~/.config/quickshell/folio-hypr`
e reinicia `desktop-shell-hypr.service` se o serviço estiver ativo. Para uma
instalação nova, `install.sh` já inclui os painéis. A sessão usa Quickshell com
`Quickshell.Networking`, NetworkManager, UPower, asusctl/asusd, Python 3,
brightnessctl e Hyprland com configuração Lua. O menu de rede também pode abrir
`nmtui` no Kitty.

Os painéis seguem os cartões, a tipografia monoespaçada e os controles por
seção dos [plugins do Omarchy](https://github.com/omacom/omarchy/tree/quattro/shell/plugins/panels),
com as cores da paleta do Folio usada pelo fastfetch. Os indicadores da barra são textos. Escape e
clique fora fecham o painel. Tab percorre
os controles e J/K também avançam ou voltam pelos controles com foco.

- **Wi-Fi** mostra a conexão, tráfego, endereços, DNS e redes próximas. Os
  seletores de DNS alteram somente a conexão ativa do NetworkManager. O clique
  direito em uma rede conhecida oferece a opção de esquecê-la. A senha pessoal
  segue pela API do Quickshell. Redes corporativas podem ser configuradas no
  editor do NetworkManager.
- **Bateria** mostra o estado, saúde, capacidade, potência e as últimas amostras
  de carga desta sessão. A porcentagem aparece na barra. Quando o firmware expõe o limite de
  carga, o cartão oferece 60%, 80%, 100% e carga única pelo asusd. O perfil de energia é lido do kernel, assim como
  no Shiftray. As preferências por fonte de alimentação continuam com Shiftray
  e asusd.
- **Tela** separa escala, resolução e frequência. O mapa permite selecionar
  uma tela, girá-la e arrastar a selecionada para reposicioná-la. O brilho da
  tela interna usa a interface de backlight disponível no kernel. Confirme as
  mudanças em 15 segundos. Escape e o fechamento do painel pedem a reversão.
  O serviço `g14-display-watch.service` reaplica os ajustes confirmados
  quando o monitor volta a ser detectado. Se o HDMI não aparecer,
  confira Standard/Hybrid no Shiftray.
- **Codex** mostra o percentual restante nas janelas de 5 horas e 7 dias,
  com o horário da última leitura. Os dados vêm dos eventos da sessão local
  do Codex em `${CODEX_HOME:-~/.codex}/sessions` e são atualizados conforme
  novas leituras aparecem. Uma janela expirada fica sem valor até chegar
  uma nova leitura.

O modo opcional de 1650×1200 esticado usa os [plugins de tela](display-scaling/README.md).
Use `bash update.sh` na sessão G14 para atualizar também os atalhos, os
serviços de tela e suspensão e os comandos de aparência.

O comando de atualização imprime o diretório de backup, com nome
`~/.local/state/g14-hypr-migration/folio-panels-XXXXXXXX`. Para desfazer, use
o caminho exato impresso pela atualização que deseja reverter:

```bash
bash update.sh --restore-panels ~/.local/state/g14-hypr-migration/folio-panels-XXXXXXXX
```

A reversão restaura os arquivos anteriores, remove os componentes adicionados
por essa atualização e reinicia a barra se estiver ativa.

## Folio como gerenciador de arquivos

O [Folio Files](https://github.com/omacom/folio) abre pastas. Para instalá-lo
e torná-lo o padrão do seu usuário, rode na pasta do repositório:

```fish
bash scripts/install-folio-files.sh
```

O script reutiliza o Folio se já estiver instalado. Quando o pacote está
disponível nos repositórios configurados no pacman, instala por eles.
No CachyOS sem o repositório Omarchy, baixa o pacote estável x86_64 e
confere seu SHA-256 antes de instalar.

Depois de atualizar os atalhos da sua sessão, **Win+E** abre sua pasta
pessoal no gerenciador padrão. Para verificar a associação diretamente,
rode `xdg-mime query default inode/directory`. O resultado deve ser
`folio.desktop`.

## Modo e-ink no Folio

O botão **Modo e-ink** fica na segunda fileira de **Controles rápidos** da Central rápida. O clique esquerdo liga ou desliga o filtro. O clique direito abre os temas. No modo por janela, também mostra a lista de apps que ficam com as cores originais. O fundo e os painéis do Folio também recebem o filtro.

O modo por janela com exceções usa Hyprland 0.57.x e o [HyprWindowShade](https://github.com/ManofJELLO/HyprWindowShade). Se o plugin ainda não estiver instalado, use o `hyprpm` na sessão Hyprland, como usuário normal:

```bash
hyprpm add https://github.com/ManofJELLO/HyprWindowShade
hyprpm enable HyprWindowShade
hyprpm reload -n
```

Com o Folio instalado, rode os comandos abaixo na pasta do repositório. Se o botão **Modo e-ink** ainda não existir, instale-o primeiro com `bash scripts/reinstalar-folio-eink-g14.sh`.

```bash
python3 scripts/folio-eink.py && systemctl --user restart desktop-shell-hypr.service
```

Temas disponíveis: **Papel**, **Creme / Vermelho**, **Rosa / Vermelho**, **Azul / Creme**, **Musgo**, **Ameixa** e **Argila**. A atualização mantém a lista de exceções e seleciona Papel caso o tema salvo tenha sido removido. Se o painel precisar ser alterado, o instalador guarda uma cópia do arquivo anterior.

Esta versão reconhece `[[EMPTY]]` como ausência de filtro global no Hyprland.

### Tela inteira

Use este modo se o filtro por janela recortar o IntelliJ com a tela a 150%.
O Hyprland aplica as cores depois de compor a imagem da tela inteira.
O botão da Central rápida continua ligando e desligando o e-ink, e o menu
continua trocando as paletas. Este modo usa uma curva de contraste mais forte
e colore todos os apps, inclusive os que estão na lista de exceções.

```bash
python3 scripts/folio-eink.py --modo tela && systemctl --user restart desktop-shell-hypr.service
```

Para voltar ao modo que respeita as exceções salvas, use `--modo janela`
e reinicie o mesmo serviço. Quando executado sem `--modo`, o instalador
mantém o modo salvo.

## Aparência e scratchpad do Codex

Use **Super + Ctrl + T** para abrir Aparência do Folio. As setas navegam pelos
temas e Enter aplica a prévia com o fundo exibido. Dynamic oferece os cinco
fundos interativos e Wallpaper mostra as imagens do tema.

Para importar um tema Omarchy disponível no seu computador:

```sh
~/.local/bin/folio-theme import /caminho/tema --name nome-do-tema
```

O instalador inclui a paleta Folio original. A importação lê o TOML e copia
os wallpapers estáticos da pasta fornecida. As paletas são usadas pelo Folio,
Kitty, Hyprland, Folio Files e pelo esquema `folio` do Neovim.

No Kitty, inclua `include folio-theme.conf` no `kitty.conf`. Para uma instalação
existente do LazyVim, copie os arquivos Lua de `appearance/lazyvim/lua/` para
os diretórios correspondentes da sua configuração e adicione
`require("config.folio-theme").setup()` depois de iniciar o LazyVim.

Deslize três dedos para cima para abrir o Codex na metade superior da tela e
três para baixo para esconder. É necessário ter `codex` e `kitty` no PATH.
**Super + Enter** abre outro terminal ao lado enquanto o scratchpad tem foco.

A Central do Folio G14 mostra os controles sem o seletor de filtros e-ink.
Em Bateria, o UPower fornece amostras das últimas 24 horas. Passe o mouse
sobre uma barra para ver o intervalo, o nível e as variações de carga.

A busca de temas recebe o foco assim que o painel abre. Digite para filtrar
e use as setas para navegar pelos resultados.

O Hyprland G14 mantém SDR ao entrar em tela cheia para evitar a troca
automática para HDR e o salto de brilho.

Para o Fastfetch acompanhar a paleta do Kitty, use esta configuração dentro
de `display` no seu `config.jsonc` ou perfil `reliquia.jsonc`:

```json
"color": { "keys": "39", "output": "39", "title": "39" }
```
