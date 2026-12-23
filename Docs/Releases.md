# Publicação de versões

A compilação comum com `./build.sh` mantém as personalizações locais fora do canal de atualizações. Para distribuir um fork, altere o identificador do app em `Info.plist`, a URL do feed em `build.sh`, o endereço do repositório em `Scripts/release.sh` e os links do README. Use uma chave própria para o fork.

## Configuração inicial do canal

1. Execute `source Scripts/sparkle.sh` em Bash na raiz do projeto. O script baixa a versão fixada do Sparkle e confere o SHA-256 do arquivo.
2. Execute `"$sparkle/bin/generate_keys" --account "$(plutil -extract CFBundleIdentifier raw Info.plist)"` e copie **somente a chave pública** para o campo `SUPublicEDKey` em `build.sh`.
3. Guarde a chave privada no Acesso às Chaves do macOS. Faça um backup seguro fora do repositório. Não substitua a chave de um canal publicado sem planejar a [rotação](https://sparkle-project.org/documentation/).

## Cada versão

1. Atualize `CFBundleShortVersionString` no formato X.Y.Z e aumente o número inteiro `CFBundleVersion`. Confira também o requisito de sistema e as notas de lançamento. Use um checkout limpo no Mac com Apple Silicon.
2. Ejete qualquer disco SpatialAudio e rode `Scripts/release.sh` em uma sessão gráfica. O Finder precisa de permissão de automação para organizar a janela do DMG. O script testa o código, compila com `--updates`, verifica a chave e prepara um diretório novo em `.build` com DMG, ZIP, `appcast.xml` assinado e `SHA256SUMS`. Confira o caminho impresso ao final.
3. No diretório gerado, execute `shasum -a 256 -c SHA256SUMS`. Extraia o ZIP em uma pasta vazia e verifique o app com `codesign --verify --deep --strict SpatialAudio.app`. Teste o painel sem captura. Abra o DMG, confira o fundo e o atalho para Aplicativos e verifique o app no volume montado. Ejete o volume.
4. Publique o commit e uma tag `vX.Y.Z`. Crie uma release estável no GitHub com essa tag e os quatro arquivos juntos. Destaque o DMG para instalação manual. Use o ZIP gerado, sem compactá-lo outra vez. Uma alteração no ZIP ou no feed invalida a assinatura.
5. Marque a release como a mais recente. Confira o download público dos quatro arquivos e use **Atualizações → Buscar Atualizações** na cópia instalada. Para validar a migração, teste também a partir da versão publicada anterior com Sparkle.

O feed usa a URL estável `releases/latest/download/appcast.xml`. Cada versão aponta para o próprio ZIP em `releases/download/vX.Y.Z/`. Não publique como mais recente uma release sem feed.

`Scripts/release.sh` assina com o certificado local "SpatialAudio Self Signed", criado uma única vez por `Scripts/identity.sh`. Guarde uma cópia da chave exportada do Acesso às Chaves. Sem ela, um certificado novo faz o macOS pedir a permissão de áudio outra vez. `./build.sh` sozinho continua usando assinatura ad hoc. Para distribuição com Developer ID, configure a assinatura dos componentes internos e do app, o runtime reforçado e a [notarização](https://developer.apple.com/developer-id/) antes da geração do pacote final.
