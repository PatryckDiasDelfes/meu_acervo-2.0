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
- apps/client/lib/features/epub/presentation/widgets/epub_reader_slider_control.dart
  - Controle deslizante reutilizável com semântica acessível e limites explícitos para os ajustes do leitor.
- apps/client/lib/features/epub/presentation/widgets/epub_reader_font_settings_tab.dart
  - Aba de tipografia isolada da página, recebendo valores e callbacks para família, tamanho, espaçamentos e prévia.
- apps/client/lib/features/epub/presentation/widgets/epub_reader_layout_settings_tab.dart
  - Aba de layout isolada, cobrindo temas de página, fluxo, margens, alinhamento, orientação e formatação original do EPUB por meio de callbacks.
- apps/client/lib/features/epub/presentation/controller/epub_reader_audio_controller.dart
  - Coordena extração do texto da página, configuração de voz e velocidade, divisão em blocos, reprodução, pausa, retomada e parada.
  - Mantém o estado de reprodução e recebe callbacks do motor TTS sem acessar BuildContext.
  - A página permanece responsável pela seleção visual da voz e por apresentar mensagens de erro.
- apps/client/lib/features/epub/presentation/controller/epub_reader_annotation_controller.dart
  - Centraliza a persistência e leitura de marcadores, anotações, destaques e sublinhados no Hive.
  - Centraliza a restauração e remoção de destaques/sublinhados na engine EPUB.
  - Preserva o formato legado dos registros e os campos `cfi`, `text`, `note`, `type`, `color`, `progress` e `createdAt`.

## Contratos preservados

- Hive permanece como fonte local da biblioteca, dos metadados e da posição de leitura.
- Preferências por livro continuam usando a chave epub_reader_settings_<bookId>.
- Os padrões da conta e perfis nomeados mantêm as chaves legadas.
- O EpubPositionSync continua opcional; a leitura local não depende de sessão ou conectividade.
- O estado de progresso é gravado localmente antes de qualquer tentativa de sincronização.
- A página continua sendo responsável por interações que exigem contexto visual, como diálogos, snackbars, navegação e folhas modais. A aba de tipografia e os controles deslizantes são widgets de apresentação independentes, sem acesso ao controller ou ao Hive.

## Testes

Foram adicionados testes para `epub_reader_controller.dart` (preferências, perfis e padrão de aparência) e `epub_reader_annotation_controller.dart` (leitura compatível, atualização de notas, ausência de CFI e livro removido).

Os testes de navegação/configuração foram atualizados para importar EpubReaderPage do arquivo próprio.

## Validação pendente

O ambiente atual não disponibilizou execução de runner nos workflows recentes do GitHub Actions: os jobs encerraram sem steps registrados e sem logs de execução. Portanto, não se deve considerar flutter analyze, dart format, testes ou build APK validados até que um runner execute o workflow.

## Próxima etapa de decomposição

A página do leitor ainda contém lógica de apresentação e orquestração que depende diretamente de BuildContext e do ciclo de vida do widget: parte das folhas de configuração, seleção de texto, menus e diálogos. As abas de tipografia e layout e o controle deslizante comum já foram extraídos; a próxima extração deve priorizar temas/perfis e opções avançadas, mantendo callbacks explícitos e evitando colocar BuildContext dentro de controllers.


## Abstrações arquiteturais adicionais

- `presentation/services/epub_reader_theme_resolver.dart`
  - Resolve cores de fundo/frente e CSS da engine a partir de preferências explícitas e do brilho do tema do aplicativo.
  - Não depende de BuildContext, Hive ou estado de widget.
- `presentation/services/epub_reader_platform_adapter.dart`
  - Isola a ponte MethodChannel para controles de volume e brilho no Android.
  - Trata ausência de plugin/canal como recurso opcional, sem interromper a leitura.
- `presentation/controller/epub_reader_session_controller.dart`
  - Mantém a estimativa de tempo restante e detecta reinício de sessão quando o usuário retorna a uma posição anterior.
  - Recebe o relógio por injeção para permitir testes determinísticos.
- `EpubReaderPage`
  - Delega resolução visual, recursos nativos e métricas temporais às abstrações acima; continua responsável pelo ciclo de vida Flutter e pela apresentação de diálogos/snackbars.


- `presentation/dialogs/epub_reader_annotation_dialogs.dart`
  - Centraliza as folhas de marcadores, anotações e edição de notas.
  - Recebe o controller de anotações e a engine por injeção; recebe BuildContext por método, sem armazená-lo.
- `presentation/dialogs/epub_reader_navigation_dialogs.dart`
  - Centraliza sumário, busca no conteúdo EPUB e apresentação de notas de rodapé.
  - Recebe callbacks para navegação e mensagens, sem acoplar a página ao layout dos diálogos.
- A página passou de 2.448 para aproximadamente 1.785 linhas nesta rodada, com responsabilidades extraídas para controllers, services e dialogs. A redução de linhas é um indicador secundário; os contratos e a preservação de comportamento são os critérios principais.


- `presentation/widgets/epub_reader_settings_sheet.dart`
  - Extrai a folha completa de personalização (Fonte, Layout, Temas e Mais).
  - Define `EpubReaderSettingsBindings` como contrato explícito de leitura de estado e callbacks; a folha não acessa controller, Hive ou armazenamento.
  - Os getters consultam o estado corrente da página, evitando manter uma cópia independente das preferências.
- A extração da folha de configurações reduziu a página de 1.785 para aproximadamente 1.162 linhas. Considerando o início desta rodada (2.448 linhas), a redução acumulada é superior a 50%.
