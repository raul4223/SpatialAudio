<p align="center"><img src="Docs/Icon.png" width="136" alt="Ícone do SpatialAudio"></p>
<h1 align="center">SpatialAudio</h1>
<p align="center">Use o controle de Áudio Espacial dos AirPods com músicas e vídeos de outros apps do Mac.</p>
<p align="center"><a href="https://github.com/raul4223/SpatialAudio/releases/latest"><b>Baixar para Mac</b></a> · <a href="#como-usar">Como usar</a> · <a href="#desenvolvimento">Compilar e personalizar</a> · <a href="LICENSE">Licença MIT</a></p>

<p align="center"><img src="Docs/Artwork.png" width="476" alt="Esfera e silhueta nos temas claro e escuro"></p>

O SpatialAudio fica na barra de menus. Ele encaminha a saída estéreo de outros apps para o renderizador de mídia do macOS. Quando o sistema oferece **Transformar em Estéreo Espacial**, você escolhe o efeito no menu dos AirPods. O áudio continua estéreo na entrada do renderizador.

## Requisitos

- Mac com Apple Silicon (arm64) e macOS 27 ou posterior.
- AirPods compatíveis com Áudio Espacial. Testado com AirPods Pro a 48 kHz.
- Saída estéreo de 44,1 ou 48 kHz e permissão de captura do áudio do sistema.

O recurso depende do Mac, dos fones e do conteúdo. Alguns players usam outra saída e mídias protegidas podem ficar em silêncio. A fila de reprodução de cerca de 200 ms pode afetar a sincronia de vídeos. **Desligar** restaura o som original.

## Instalação

1. Em [Releases](https://github.com/raul4223/SpatialAudio/releases/latest), baixe o arquivo `SpatialAudio-…-arm64.zip` em **Assets**. O arquivo `SHA256SUMS` permite conferir a integridade com `shasum -a 256 -c SHA256SUMS` na pasta dos dois arquivos.
2. Descompacte o ZIP, arraste **SpatialAudio.app** para **Aplicativos** e abra essa cópia.
3. Procure o ícone de uma pessoa com ondas sonoras na barra de menus.

**Primeira abertura** — A distribuição atual usa assinatura local ad hoc, sem certificado Developer ID nem notarização da Apple. O macOS pode bloquear o app baixado. Consulte as [orientações de segurança da Apple](https://support.apple.com/pt-br/102445) ou compile o projeto localmente. A assinatura das atualizações é independente da verificação inicial do macOS.

## Como usar

1. Selecione os AirPods como saída de som do Mac.
2. No SpatialAudio, clique em **Ligar**. Autorize a captura do áudio do sistema quando solicitado.
3. Reproduza uma música ou vídeo. Abra o menu dos AirPods **do macOS** e procure **SpatialAudio**. Escolha **Fixo** ou **Cabeça Rastreada** se estiver disponível.
4. Use **Desligar** ou **Sair** para encerrar o encaminhamento. Fechar o painel mantém a reprodução. O app interrompe a captura quando o Mac repousa ou a saída muda.

O indicador **Em reprodução** confirma a passagem do áudio. Confira o efeito no [menu dos AirPods](https://support.apple.com/pt-br/guide/airpods/dev00eb7e0a3/web). Se a saída estiver incompatível durante uma chamada, experimente selecionar o microfone do Mac no app da chamada.

## Privacidade e atualizações

Na abertura normal o encaminhamento começa desligado. O app processa o áudio em memória, sem gravar em disco ou enviar para a rede. Não usa o microfone nem sensores de movimento. O [indicador de captura](https://support.apple.com/pt-br/guide/mac-help/mchl50f94f8f/27/mac/27) e as permissões são controlados pelo macOS. Uma nova versão pode exigir novo consentimento.

A versão de Releases usa [Sparkle](https://sparkle-project.org/documentation/) para consultar o GitHub aproximadamente uma vez por dia enquanto o app está aberto. O menu **Atualizações** permite desativar a busca automática ou buscar uma versão manualmente. Quando aparecer **Atualizar**, abra o menu e escolha **Ver nova versão**. A instalação exige sua confirmação e reinicia o app. O feed e os pacotes são assinados com Ed25519.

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
| `Sources/Panel.swift`, `Sources/Artwork.swift` | Painel SwiftUI, camadas da esfera e ondas que reagem ao áudio |
| `Tests/Icon.swift`, `Resources/` | Geração do ícone em dez resoluções e imagens usadas pelo app |
| `Sources/Audio.mm`, `Sources/ApplePlayback.hpp` | [Tap do Core Audio](https://developer.apple.com/documentation/coreaudio/capturing-system-audio-with-core-audio-taps) e reprodução por AVSampleBufferAudioRenderer |
| `Sources/Updates.swift`, `Scripts/` | Busca de atualizações e geração dos arquivos de distribuição |

`./test.sh --probe` também identifica a saída de áudio. `.build/SpatialAudio.app/Contents/MacOS/SpatialAudio --check-panel` testa a abertura e o posicionamento sem capturar som. Os modos de diagnóstico `--check-short` e `--check-apple` iniciam captura real e devem ser usados apenas com autorização do ouvinte.

Veja [como publicar versões e configurar um canal para seu fork](Docs/Releases.md).

## Licença

O projeto é distribuído sob a [licença MIT](LICENSE). Você pode usar, modificar e redistribuir o código mantendo o aviso de licença. O pacote inclui a licença do Sparkle e de suas dependências. Os símbolos do sistema são carregados pelo macOS. Projeto independente, sem vínculo com a Apple.
