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

## Validação

O run 88 do workflow `APK Android - dev-off e exportação` concluiu a resolução de dependências, mas falhou na etapa `dart format --output=none --set-exit-if-changed lib test`. O formatador identificou 37 arquivos fora do padrão (incluindo arquivos de outras áreas do cliente); por isso, análise estática, testes EPUB e build foram ignorados. Essa execução não fornece evidência de erro de compilação. A formatação global ainda precisa ser regularizada e o workflow precisa ser executado novamente antes de considerar análise, testes ou APK aprovados.

## Próximas etapas de decomposição

A página principal está abaixo de 50% do tamanho inicial desta rodada. O shell visual e a barra superior já foram extraídos para widgets independentes; ainda podem ser isolados os fluxos de seleção/compartilhamento de texto e a composição dos callbacks do viewer. Essas extrações devem preservar o ciclo de vida da engine e manter diálogos dependentes de contexto na camada de apresentação.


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
- A página passou de 2.448 para aproximadamente 1.159 linhas nesta rodada, com responsabilidades extraídas para controllers, services, dialogs e widgets de apresentação. A redução de linhas é um indicador secundário; os contratos e a preservação de comportamento são os critérios principais.


- `presentation/widgets/epub_reader_settings_sheet.dart`
  - Extrai a folha completa de personalização (Fonte, Layout, Temas e Mais).
  - Define `EpubReaderSettingsBindings` como contrato explícito de leitura de estado e callbacks; a folha não acessa controller, Hive ou armazenamento.
  - Os getters consultam o estado corrente da página, evitando manter uma cópia independente das preferências.
- A extração da folha de configurações reduziu a página de 1.785 para aproximadamente 1.162 linhas. Considerando o início desta rodada (2.448 linhas), a redução acumulada é superior a 50%.


## Shell visual e barra superior

- `presentation/widgets/epub_reader_shell.dart`
  - Encapsula o Scaffold, SafeArea, Stack do viewer, régua de leitura e slot do rodapé.
  - Recebe AppBar, viewer, cores, dimensões e estado de visibilidade por parâmetros; não conhece controllers, preferências ou persistência.
- `presentation/widgets/epub_reader_app_bar.dart`
  - Encapsula título, menu de ferramentas, ações de seleção, destaque, sublinhado, cópia, marcador e personalização.
  - Recebe callbacks da página; não executa navegação, persistência ou abertura de diálogos por conta própria.
- `EpubReaderPage`
  - Continua dona do ciclo de vida da engine e do estado da sessão.
  - Mantém a visibilidade imersiva dos controles: AppBar e rodapé continuam ocultos quando `_controlsVisible` é falso.
  - A régua permanece condicionada à preferência e ao suporte de controles Android.
- A extração preserva os callbacks existentes do viewer e a ordem visual dos elementos. A validação automatizada permanece pendente devido à falha de formatação global descrita acima.


## Decomposição complementar da experiência de leitura

- `presentation/controller/epub_reader_annotation_coordinator.dart`
  - Orquestra criação de marcadores, gravação/restauração de anotações e exportação, conectando engine, controller de persistência e serviço de exportação.
  - Recebe callbacks de estado/feedback; não armazena BuildContext.
- `presentation/controller/epub_reader_display_controller.dart`
  - Assume o estado local de tipografia/layout, hidratação e persistência das preferências, atualização da engine, resolução de tema, sincronização das teclas de volume e controle de brilho.
  - Recebe funções de ciclo de vida, brilho do sistema e localização atual por injeção; não armazena BuildContext nem acessa widgets.
- `presentation/widgets/epub_reader_viewer.dart`
  - Encapsula o adaptador visual de `EpubViewer`, recebendo controller, fonte, configuração de exibição e callbacks tipados.
  - A página continua dona do estado e das reações aos eventos; o widget não persiste dados nem conhece preferências.
- `presentation/widgets/epub_reader_selection_actions.dart`
  - Centraliza o menu de ações do trecho selecionado e a apresentação contextual no Android.
  - Mantém as ações como callbacks, sem executar regras de negócio dentro do widget.
- `presentation/services/epub_reader_text_selection_service.dart`
  - Isola cópia, compartilhamento nativo com fallback para clipboard, validação de palavra para dicionário e abertura de tradução/consulta externa.
  - Não depende de BuildContext; retorna resultados explícitos para a página apresentar feedback.
- `presentation/services/epub_reader_annotation_export_service.dart`
  - Isola a geração e gravação do arquivo Markdown, mantendo a página responsável apenas por obter as anotações e comunicar o resultado.
- `presentation/dialogs/epub_reader_profile_dialogs.dart`
  - Centraliza nomeação e confirmação de exclusão de perfis/temas.
- `presentation/dialogs/epub_reader_audio_dialogs.dart`
  - Centraliza a seleção visual de voz TTS; a página continua responsável por aplicar a voz ao controller e persistir a preferência.
- `test/features/epub/epub_reader_text_selection_service_test.dart`
  - Adiciona testes determinísticos para validação de palavras, caracteres acentuados, pontuação e limite de tradução.

## Estado da página após a decomposição

A página principal passou de aproximadamente 2.448 linhas no início desta rodada para cerca de 734 linhas após a extração do controller de preferências, do coordenador de anotações e da remoção de estado duplicado (redução aproximada de 70%). O número de linhas é apenas um indicador: a separação de responsabilidades e a preservação do comportamento continuam sendo os critérios principais.

A página ainda mantém intencionalmente a orquestração de estado, ciclo de vida Flutter, preferências em uso, integração entre controllers e callbacks de navegação. Essas responsabilidades dependem do contexto e do estado da sessão; movê-las indiscriminadamente para widgets ou serviços criaria acoplamento e duplicação de estado.

## Validação desta rodada

As execuções 95, 123, 125, 129 e 153 registraram falhas sucessivas de formatação/análise durante a regularização da branch. A formatação foi aplicada em 41 arquivos no commit `90923487f4d9eb4c500789579c2497412e2e07e2`; o workflow temporário usado para isso foi removido. Na execução 157, dependências, formatação e análise estática passaram. A suíte apontou quatro falhas de UI (expectativas desatualizadas na página de estatísticas e espera excessiva na rota offline); os testes foram ajustados. Na execução 162, dependências, formatação, análise estática e a suíte offline/EPUB passaram. A geração do APK estava em andamento; exportação e publicação ainda aguardavam conclusão.

## Revisão de estabilidade e comportamento — dezembro de 2026

### Correções aplicadas nesta revisão

- A abertura do leitor passou a usar o navegador raiz. Isso cobre o shell global de navegação em vez de deixar a barra inferior/rail do aplicativo visível atrás do leitor.
- Os controles de leitura começam ocultos. Um toque na região central do conteúdo revela AppBar e rodapé; um novo toque volta ao modo imersivo.
- A sincronização de posição na nuvem deixou de bloquear a primeira renderização. O leitor abre com a posição local e reconcilia em segundo plano; uma posição local pendente ou alterada durante a requisição impede que a resposta remota a sobrescreva.
- O progresso é atualizado mesmo quando o motor emite uma relocação durante a aplicação de ajustes. Esses eventos atualizam a interface, mas não são contabilizados como avanço real nem persistidos como navegação do usuário.
- Quando o motor informa que as localizações estão prontas, a página consulta a posição corrente para recuperar o progresso caso o primeiro evento de relocação tenha sido perdido.
- Estimativas de tempo restante deixam de contar o período em que o aplicativo está em segundo plano.
- A seleção de uma família tipográfica ou ajuste de tipografia desativa automaticamente a opção de preservar integralmente os estilos do editor do EPUB. Perfis e padrões da conta preservam esse ajuste.
- A busca no livro verifica se o diálogo continua montado antes de atualizar seu estado depois de uma operação assíncrona.

### Causa identificada para a rolagem vertical no Android

A inspeção do código-fonte da versão 2.2.1 de `flutter_epub_viewer` revelou que, no Android, o pacote ativa um manipulador de swipe personalizado sempre que `useSnapAnimationAndroid` está desativado. Esse manipulador chama `preventDefault()` durante o movimento de toque e foi projetado para a navegação paginada; no fluxo contínuo, ele também intercepta o gesto vertical que deveria rolar o conteúdo.

A aplicação agora configura o motor de forma diferente por fluxo:
- **Paginado:** mantém o swipe horizontal personalizado, sem a animação Android que pode suprimir eventos de progresso.
- **Rolagem contínua no Android:** desativa o swipe personalizado e mantém `snap: false`, permitindo que o WebView processe a rolagem vertical nativamente.
- **Mudança entre fluxos:** recria o visualizador com as configurações iniciais corretas e restaura o CFI corrente. Alterar somente `setFlow` não era suficiente, porque o pacote decide a estratégia de gestos na criação do visualizador.

A fábrica de configurações tem testes unitários para os três cenários. Isso verifica a configuração enviada ao pacote; ainda é necessário validar o gesto em um dispositivo Android real.

### Limitações conhecidas do motor EPUB

- A versão 2.2.1 documenta que a navegação por capítulo pode ultrapassar a posição solicitada no fluxo contínuo. A rolagem vertical e a navegação por capítulo são problemas distintos; a correção do gesto não elimina essa limitação do pacote.
- Não existe contagem de páginas para o livro inteiro. O motor fornece percentual global e, no modo paginado, página/total do capítulo atual. Números impressos do próprio livro também não estão disponíveis na maioria dos arquivos.
- No Web, o EPUB é renderizado em um iframe acima da cena Flutter. A documentação do pacote alerta que diálogos, rotas e folhas modais sobre o visualizador podem não receber interação; controles web que precisem funcionar sobre o livro devem ficar ao lado do visualizador, por exemplo em uma barra ou painel lateral.
- As opções de fonte são famílias CSS e fallbacks do sistema operacional/navegador; elas não representam arquivos de fonte incorporados ao leitor. Para garantir a mesma tipografia em todas as plataformas será necessário empacotar fontes e disponibilizá-las ao documento renderizado.
- No Web, o pacote precisa transferir e preparar o arquivo inteiro em memória. Em dispositivos com pouca memória ou livros ilustrados grandes, a experiência pode continuar mais pesada do que no Android/iOS, onde o servidor local permite carregar capítulos e recursos sob demanda.

### Validação desta revisão

A revisão adicionou testes para navegação raiz, modo imersivo, aplicação de fontes, perfis, estimativa de tempo ativo e configuração de rolagem Android. A execução completa de `flutter analyze`, `flutter test` e builds Android/Web deve ser confirmada no workflow da branch `dev-off`; testes de widget não substituem um teste de integração com WebView e um EPUB real em dispositivo.

- O toque que revela/oculta os controles agora é distinguido de arrastos: o leitor compara posição e duração entre `onTouchDown` e `onTouchUp`. Rolagem, swipe horizontal e seleção por toque prolongado não devem alternar a interface.
- A troca de fluxo recria o visualizador com o CFI atual e exibe um indicador de carregamento durante a reabertura. A página não envia comandos de tema/tamanho à instância antiga do WebView depois de iniciar a substituição.
- Falhas de abertura deixam de manter um indicador infinito: o leitor mostra um estado persistente com mensagem, tentativa de reabertura e retorno à biblioteca.
