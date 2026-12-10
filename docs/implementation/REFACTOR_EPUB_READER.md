# Refatoração da biblioteca e do leitor EPUB

## Objetivo

Separar a biblioteca local da experiência de leitura e retirar do widget de página as responsabilidades de persistência e estado operacional que não dependem de BuildContext.

## Estrutura atual

- apps/client/lib/features/epub/presentation/pages/epub_library_page.dart
  - Composição da biblioteca local, filtros, alternância de grade/lista e navegação.
  - Importação e remoção são acionadas pela página; os dados continuam persistidos no Hive.
- apps/client/lib/features/epub/presentation/pages/epub_reader_page.dart
  - Composição da experiência de leitura, integração de callbacks da engine, diálogos, folhas de configuração e apresentação de anotações.
  - Não instancia diretamente a engine EPUB nem o motor TTS; delega a execução de voz ao EpubReaderAudioController.
- apps/client/lib/features/epub/presentation/controller/epub_reader_controller.dart
  - Instancia e mantém EpubController, EpubSource e FlutterTts.
  - Mantém as preferências correntes do leitor.
  - Centraliza leitura e gravação de preferências por livro, padrão de aparência da conta e perfis nomeados.
  - Centraliza gravação de localizações, posição CFI/progresso e sincronização remota com debounce.
  - Faz flush da posição ao encerrar o controller.
- apps/client/lib/features/epub/presentation/widgets/epub_book_cover.dart
  - Widget reutilizável de capa, incluindo placeholder e fallback de erro.
- apps/client/lib/features/epub/presentation/widgets/epub_reader_footer.dart
  - Rodapé reutilizável do leitor, isolando progresso, navegação de página, capítulo, relógio e estado de leitura em voz alta.
- apps/client/lib/features/epub/presentation/controller/epub_reader_audio_controller.dart
  - Coordena extração do texto da página, configuração de voz e velocidade, divisão em blocos, reprodução, pausa, retomada e parada.
  - Mantém o estado de reprodução e recebe callbacks do motor TTS sem acessar BuildContext.
  - A página permanece responsável pela seleção visual da voz e por apresentar mensagens de erro.

## Contratos preservados

- Hive permanece como fonte local da biblioteca, dos metadados e da posição de leitura.
- Preferências por livro continuam usando a chave epub_reader_settings_<bookId>.
- Os padrões da conta e perfis nomeados mantêm as chaves legadas.
- O EpubPositionSync continua opcional; a leitura local não depende de sessão ou conectividade.
- O estado de progresso é gravado localmente antes de qualquer tentativa de sincronização.
- A página continua sendo responsável por interações que exigem contexto visual, como diálogos, snackbars, navegação e folhas modais.

## Testes

Foi adicionado epub_reader_controller_test.dart para cobrir preferências padrão, persistência por livro, CRUD de perfis, rejeição de nomes duplicados e padrão de aparência da conta.

Os testes de navegação/configuração foram atualizados para importar EpubReaderPage do arquivo próprio.

## Validação pendente

O ambiente atual não disponibilizou execução de runner nos workflows recentes do GitHub Actions: os jobs encerraram sem steps registrados e sem logs de execução. Portanto, não se deve considerar flutter analyze, dart format, testes ou build APK validados até que um runner execute o workflow.

## Próxima etapa de decomposição

A página do leitor ainda contém lógica de apresentação e orquestração que depende diretamente de BuildContext e do ciclo de vida do widget: folhas de configuração, seleção de texto, menus, anotações, marcadores e callbacks da engine. A próxima extração deve priorizar esses domínios por responsabilidade, com contratos explícitos e testes, evitando colocar BuildContext dentro de controllers.
