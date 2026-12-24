<p align="center"><img src="Docs/Icon.png" width="136" alt="Ícone do SpatialAudio"></p>
<h1 align="center">SpatialAudio</h1>
<p align="center">Use o controle de Áudio Espacial dos AirPods com músicas e vídeos de outros apps do Mac.</p>
<p align="center"><a href="https://github.com/raul4223/SpatialAudio/releases/latest"><b>Baixar DMG para Mac</b></a> · <a href="#como-usar">Como usar</a> · <a href="#desenvolvimento">Compilar e personalizar</a> · <a href="LICENSE">Licença Apache 2.0</a></p>

<p align="center"><img src="Docs/Artwork.png" width="476" alt="Esfera de areia em 3D com ondas azuis nos temas claro e escuro"></p>

O SpatialAudio pode ficar na barra de menus, na Mesa ou nos dois lugares. Ele encaminha a saída estéreo de outros apps para o renderizador de mídia do macOS. Quando o sistema oferece **Transformar em Estéreo Espacial**, você escolhe o efeito no menu dos AirPods. O áudio continua estéreo na entrada do renderizador.

## Requisitos

- Mac com Apple Silicon (arm64) e macOS 27 ou posterior.
- AirPods Pro, AirPods Max, AirPods 3 ou posterior, Beats 360, Beats Fit Pro, Beats Studio Pro, Beats Solo 4 ou Powerbeats Pro 2. O botão fica indisponível com outras saídas. Testado com AirPods Pro a 48 kHz.
- Saída estéreo de 44,1 ou 48 kHz e permissão de captura do áudio do sistema.

O recurso depende do Mac, dos fones e do conteúdo. Alguns players usam outra saída e mídias protegidas podem ficar em silêncio. A fila do app é de cerca de 100 ms e volta a 200 ms se houver uma falha. O renderizador do macOS soma o próprio atraso, o que pode afetar a sincronia de vídeos. **Desligar** restaura o som original.

**Dolby Atmos e multicanal nativos têm prioridade.** Quando um app toca áudio com mais de dois canais pelo macOS, como o Apple Music em Dolby Atmos, o SpatialAudio deixa esse app fora da captura e mostra **Áudio nativo**. Quando ele volta a tocar em estéreo, o encaminhamento é retomado em cerca de um segundo. A detecção usa informações que o driver dos AirPods publica no macOS e que não fazem parte do SDK. Players que convertem o som para estéreo por conta própria são tratados como estéreo.

## Instalação

1. Baixe o arquivo `SpatialAudio-…-arm64.dmg` na [versão mais recente](https://github.com/raul4223/SpatialAudio/releases/latest).
2. Abra o DMG e arraste **SpatialAudio** para a pasta **Aplicativos** na própria janela.
3. Aguarde a cópia terminar, ejete o disco **SpatialAudio** e abra o app em **Aplicativos**.

**Já tem o app?** No painel, escolha **Atualizações → Buscar Atualizações…**. O Sparkle baixa o ZIP assinado e pede confirmação antes de instalar. Se preferir atualizar pelo DMG, encerre o app antes de substituir a cópia anterior.

Para conferir o download, execute `shasum -a 256` seguido do caminho do arquivo e compare o resultado com a linha correspondente em `SHA256SUMS` na mesma versão.

**Primeira abertura** — A partir da 0.8.1, o app usa um certificado próprio autoassinado, sem Developer ID nem notarização da Apple. Ele mantém a mesma identidade entre versões, para o macOS lembrar a permissão de áudio. O macOS pode bloquear o app baixado. Consulte as [orientações de segurança da Apple](https://support.apple.com/pt-br/102445) ou compile o projeto localmente. A assinatura das atualizações é independente da verificação inicial do macOS.

## Como usar

Na primeira abertura, uma introdução reconhece os fones e acompanha estes passos. Nenhum deles é obrigatório. Para rever, escolha **⋯ → Mostrar introdução**.

1. Selecione os AirPods como saída de som do Mac.
2. No painel, clique em **Ligar**. No widget compacto, use o botão circular de energia. Autorize a captura do áudio do sistema quando solicitado.
3. Reproduza uma música ou vídeo. Abra o menu dos AirPods **do macOS** e procure **SpatialAudio**. Escolha **Fixo** ou **Cabeça Rastreada** se estiver disponível.
4. Use **Desligar** ou **Sair** para encerrar o encaminhamento. Fechar o painel mantém a reprodução. O app interrompe a captura quando o Mac repousa ou a saída muda e retoma quando os mesmos fones voltam. Depois de **Desligar**, ele não retoma.

O indicador **Em reprodução** confirma a passagem do áudio. Confira o efeito no [menu dos AirPods](https://support.apple.com/pt-br/guide/airpods/dev00eb7e0a3/web). Se a saída estiver incompatível durante uma chamada, experimente selecionar o microfone do Mac no app da chamada.

### Exibição

O painel mostra o modelo conectado girando em 3D dentro de uma esfera de areia. Os grãos e as ondas se movem com o som. A animação dos fones vem do próprio macOS, e os modelos sem ela aparecem com uma imagem do sistema. A esfera é carregada ao abrir o painel e descarregada ao fechar. Com **Reduzir Movimento** ativado no macOS, ela fica parada.

<p align="center">
  <img src="Docs/Widget-off.png" width="144" alt="Widget desligado com esfera prateada">
  &nbsp;&nbsp;
  <img src="Docs/Widget-on.png" width="144" alt="Widget ligado com esfera verde-menta e silhueta prateada">
</p>

Clique em **⋯** no painel ou no widget para escolher **Apenas barra de menus**, **Apenas widget na Mesa** ou **Ambos** (padrão). A troca preserva a sessão de áudio. O ícone usa o contraste da barra do macOS. As cinco caixas em volta da esfera ficam cheias quando ligado, e um **!** indica pausa ou problema.

- Arraste uma borda ou um canto para redimensionar livremente. Arraste a esfera ou uma área vazia para mover. O app lembra a posição, o tamanho e o modo.
- Em **⋯ → Tamanho do widget**, escolha **Mínimo** (104 × 104 pontos), **Compacto** (144 × 144) ou **Padrão** (374 × 180). Nos tamanhos menores, passe o ponteiro sobre o widget para revelar **⋯** ou use o botão direito. Um selo ao lado do botão indica pausa, problema ou áudio nativo.
- Quando o áudio está ligado, a esfera e as ondas ficam em verde-menta e a silhueta prateada ganha um reflexo nas bordas. Ao desligar, o ícone volta a ficar todo prateado.
- O widget é uma janela do SpatialAudio com Liquid Glass atrás das janelas normais. Ele aparece enquanto o app está aberto. Para consultar as permissões e atualizações, escolha **Abrir painel** no widget ou abra o app de novo pelo Finder.
- Para mostrar o SpatialAudio após entrar no Mac, marque **Abrir ao iniciar sessão**. O áudio começa desligado.
- Marque **Ligar ao conectar os fones** para iniciar o áudio automaticamente. A opção vem desmarcada.

### Atalhos

- **⌃⌥⌘S** liga e desliga em qualquer app. Desmarque em **⋯** se houver conflito.
- **Option-clique** no ícone da barra liga e desliga sem abrir o painel.
- No app Atalhos ou no Terminal, abra `spatialaudio://toggle`, `spatialaudio://on`, `spatialaudio://off` ou `spatialaudio://open`.

## Privacidade e atualizações

Na abertura normal o encaminhamento começa desligado. O app processa o áudio em memória, sem gravar em disco ou enviar para a rede. Não usa o microfone nem sensores de movimento. O [indicador de captura](https://support.apple.com/pt-br/guide/mac-help/mchl50f94f8f/27/mac/27) e as permissões são controlados pelo macOS. Uma nova versão pode exigir novo consentimento.

A versão de Releases usa [Sparkle](https://sparkle-project.org/documentation/) para consultar o GitHub aproximadamente uma vez por dia enquanto o app está aberto. O menu **Atualizações** permite desativar a busca automática ou buscar uma versão manualmente. Quando aparecer **Atualizar**, abra o menu e escolha **Ver nova versão**. A instalação exige sua confirmação e reinicia o app. O feed e o ZIP de atualização são assinados com Ed25519.

## Desenvolvimento

Use as Command Line Tools com o SDK do macOS 27 e Swift. Para personalizar, faça um fork e substitua o endereço pelo do seu repositório.

```sh
git clone https://github.com/raul4223/SpatialAudio.git
cd SpatialAudio
./test.sh
./build.sh
open .build/SpatialAudio.app
```

Feche outra cópia do app antes de abrir o build local. O build padrão funciona sem baixar dependências, não substitui a cópia em Aplicativos e não recebe atualizações do projeto original.

| Arquivo | Função |
| --- | --- |
| `Sources/Panel.swift`, `Sources/Artwork.swift` | Painel SwiftUI e arte do widget, com ondas que reagem ao áudio |
| `Sources/Widget.swift`, `Sources/Display.swift` | Widget da Mesa, modos de exibição e início de sessão |
| `Tests/Icon.swift`, `Resources/` | Geração do ícone em dez resoluções e imagens usadas pelo app |
| `Sources/Audio.mm`, `Sources/ApplePlayback.hpp` | [Tap do Core Audio](https://developer.apple.com/documentation/coreaudio/capturing-system-audio-with-core-audio-taps) e reprodução por AVSampleBufferAudioRenderer |
| `Sources/Model.swift`, `Sources/Recovery.swift` | Estado do app, retomada automática e novas tentativas |
| `Sources/Headphones.swift` | Fones compatíveis, com imagem e animação do modelo lidas do próprio macOS |
| `Sources/Welcome.swift`, `Sources/Tour.swift` | Introdução e etapas que avançam sozinhas |
| `Sources/Orb.swift` | Esfera de areia em 3D do painel e da introdução, com SceneKit |
| `Sources/Mark.swift` | Símbolo do app, usado no ícone e na barra de menus |
| `Resources/en.strings` | Textos em inglês. O português fica no código |
| `Sources/Priority.swift` | Regra que mantém o áudio multicanal nativo fora da captura |
| `Sources/Updates.swift`, `Scripts/` | Busca de atualizações e geração dos arquivos de distribuição |

`./test.sh --probe` também identifica a saída de áudio. `.build/SpatialAudio.app/Contents/MacOS/SpatialAudio --check-panel` testa o painel, a posição do widget, o ícone e os três modos sem capturar som. Os modos de diagnóstico `--check-short` e `--check-apple` iniciam captura real e devem ser usados apenas com autorização do ouvinte.

Veja [como publicar versões e configurar um canal para seu fork](Docs/Releases.md).

## Licença

O projeto é distribuído sob a [licença Apache 2.0](LICENSE). Você pode usar, modificar e redistribuir o código, desde que inclua uma cópia da licença, mantenha os avisos de autoria e indique os arquivos que alterou. As versões até a 0.8.3 foram publicadas sob a licença MIT. O pacote inclui a licença do Sparkle e de suas dependências. Os símbolos do sistema são carregados pelo macOS. Projeto independente, sem vínculo com a Apple.
