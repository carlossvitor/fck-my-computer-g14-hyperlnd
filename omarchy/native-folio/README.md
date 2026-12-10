# Folio Native no Omarchy

O tema `folio-native` usa a paleta escura e o fundo pontilhado do Folio. A barra,
os painéis de Wi-Fi, energia, monitor, áudio e Bluetooth continuam sendo os
plugins originais do Omarchy. O plugin `carlos.folio-views` desenha as visões
**WORDS, ORBIT, DIAL, NUMERAL e PLATE** no próprio processo `omarchy-shell`; não
executa `qs -c folio-omarchy`.

Esta é uma recriação nativa inicial do visual. As animações e os textos são
novos, inspirados nas visões do Folio, e não reproduzem ainda todos os dados e
detalhes do Folio original.

## Instalar no G14

Na sessão Omarchy, atualize o checkout e execute:

```bash
GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1 git -C "$HOME/Downloads/folio-omarchy-github" pull --ff-only
bash "$HOME/Downloads/folio-omarchy-github/omarchy/native-folio/install.sh"
```

O instalador guarda os arquivos existentes em
`~/.local/state/folio-native/backups/`, restaura a barra original do Omarchy,
desativa os temporizadores da integração antiga e seleciona o novo tema.

Clique nas palavras na parte inferior do desktop para mudar de visão. O botão
**VIEWS** na barra passa para a próxima visão; o clique direito volta.

## Conferir

```bash
omarchy theme current
omarchy-shell shell ping
hyprctl layers | rg 'namespace: (carlos-folio-views|omarchy-bar)'
pgrep -af 'quickshell|qs -'
```

A camada `carlos-folio-views` deve estar abaixo das janelas, e só o processo
principal `omarchy-shell` precisa estar rodando para as visões.

## Voltar ao visual anterior

Escolha outro tema com **Super+Ctrl+T**, desative o plugin com
`omarchy plugin disable carlos.folio-views` e, se quiser, restaure o
`shell.json` salvo no diretório de backup mostrado pelo instalador.
