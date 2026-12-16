# Auditoria de desempenho do cliente — Meu Acervo V2

Data: 15/12/2026  
Branch: `fix/v1.0.1-estabilidade-performance`  
Escopo desta revisão: inicialização Flutter, roteamento e navegação por abas, renderização do acervo, armazenamento local, importação/biblioteca EPUB, ciclo de vida do leitor, TTS, persistência de posição e testes de desempenho existentes.

## Objetivo

Priorizar fluidez percebida e estabilidade de frame. A conclusão do CI não substitui profiling em dispositivo real. Nenhuma métrica de tempo é declarada como medida nesta revisão; os alvos abaixo são critérios propostos para a homologação.

## Achados e alterações realizadas

### P0 — reconstrução do leitor EPUB em atualizações de TTS

**Problema observado:** o callback de progresso do `FlutterTts` atualizava a página inteira por `setState`. O callback pode ocorrer várias vezes durante a fala. A página raiz constrói novamente a árvore que contém o `EpubViewer`, embora a mudança necessária seja apenas no rodapé (palavra atual/estado da fala). O timer do relógio também fazia `setState` na página inteira.

**Correção aplicada:** as atualizações de TTS e do relógio agora incrementam um `ValueNotifier` dedicado ao rodapé. O `ValueListenableBuilder` reconstrói apenas os controles inferiores; a árvore do viewer não precisa ser reconstruída por cada palavra pronunciada ou atualização do relógio. Nesta branch, as barras superior e inferior também passaram a ser overlays com animação de opacidade/deslocamento, sem entrar e sair do layout do viewer.

**Validação necessária:** executar leitura TTS contínua e observar no Flutter DevTools que o viewer não reconstrói a cada callback; conferir paginação e seleção de texto durante TTS.

### P0 — hash SHA-256 síncrono durante a construção do leitor

**Problema observado:** `EpubReaderController.contentHash` calculava SHA-256 diretamente ao ser acessado. Os getters de CFI e locations são consultados durante o `build` da página. Para um EPUB de até 25 MiB, esse trabalho pode ocupar a thread de UI e causar atraso perceptível na abertura.

**Correção aplicada:** o controller reutiliza o hash validado já salvo no registro. Para registros antigos sem hash, a abertura calcula o SHA-256 por `compute`, fora da thread de UI. A migração de metadados antigos também passa a persistir o hash obtido durante a inspeção.

**Teste adicionado:** garante que o controller reutiliza o hash salvo, sem recalculá-lo.

### P1 — importação EPUB em lote e reconstrução da biblioteca

**Problema observado:** cada rebuild da biblioteca convertia todos os valores do Hive em mapas e ordenava novamente a coleção, inclusive em mudanças que não alteram a lista (por exemplo, alternar layout ou filtro).

**Correção aplicada:** a lista normalizada e ordenada agora é armazenada em cache. O cache é invalidado quando livros são importados/removidos/alterados, quando o leitor retorna ou quando a migração de metadados termina. Trocar layout ou filtro reutiliza a ordenação. A seleção de arquivos agora usa `openFiles`, permitindo escolher vários EPUBs numa operação. Nesta branch, cada EPUB é gravado temporariamente e processado imediatamente antes de preparar o próximo; o lote não acumula os bytes de todos os arquivos na fila Hive. No Android e demais plataformas com sistema de arquivos, o binário final é armazenado em arquivo de suporte e o Hive mantém apenas metadados, hash e caminho; somente o livro aberto é carregado em memória. No Web, os bytes continuam no armazenamento local do navegador. A inspeção ZIP/XML e o hash continuam fora da UI; duplicatas são identificadas por SHA-256. Falhas individuais não cancelam o restante do lote; falhas de persistência permanecem pendentes para retomada.

**Validação necessária:** verificar lista e grade, filtro de status, importação, remoção, retorno do leitor e progresso atualizado.

### P1 — busca local do acervo visitante

**Problema observado:** o filtro recalculava `toLowerCase` de título, autor, estante, ISBN e chave de edição para cada exemplar a cada atualização da busca. Para coleções grandes, isso gera trabalho e alocações repetidas na UI.

**Correção aplicada:** o texto pesquisável de cada exemplar passa a ser normalizado e indexado uma vez por carregamento. Para 1.000 ou mais exemplares, ordenação, agrupamento e índice são preparados em isolate. O filtro percorre os dados indexados e normaliza a consulta apenas uma vez por atualização.

**Teste adicionado:** carrega 1.200 exemplares e verifica a busca sem diferenciar maiúsculas/minúsculas, exercitando o caminho em isolate.

## Arquitetura e riscos identificados

### Navegação entre abas

- O projeto já utiliza `StatefulShellRoute.indexedStack`, a estratégia correta para preservar o estado das abas e evitar reconstrução completa a cada troca.
- A navegação global é relativamente enxuta e mantém a shell persistente.
- A lentidão de troca de abas deve ser investigada junto ao custo de build da página de destino, trabalho assíncrono disparado ao entrar nela e tarefas de fundo concorrentes; não há evidência para atribuir o problema apenas ao roteador. Esta branch ainda não contém medição de p50/p95 em aparelho físico.
- O acervo autenticado usa paginação de 50 itens e `LibraryView` usa slivers lazy, o que reduz o número de cards construídos.
- A biblioteca visitante carrega e agrupa dados localmente. A indexação aplicada reduz custo repetido de busca, mas filtros de dezenas de milhares de exemplares ainda precisam de profiling real.

### Persistência do acervo

- Quando o `LibraryVault` está disponível, `OfflineLibrary` usa patches incrementais para alterações comuns, evitando regravar o documento inteiro.
- O caminho alternativo baseado em Hive serializa o estado completo; acima de 500 itens, a codificação é enviada a isolate. A preparação/transferência dos dados e o custo de serialização ainda devem ser medidos em aparelhos com armazenamento mais lento.
- A tela de trabalho escuta revisões do armazenamento e pode recarregar acervos e exemplares após uma reconciliação de IDs locais com IDs remotos. Esse comportamento protege consistência, mas precisa ser observado durante sincronizações volumosas para evitar recargas repetidas.
- Não alterar formato, IDs, sincronização ou semântica de persistência sem testes de preservação e migração.

### Leitor EPUB

- O viewer usa engine WebView nativa/plugin; custo de renderização HTML/CSS, paginação e geração de locations depende também do tamanho e da estrutura interna do EPUB.
- A geração de locations e a reconciliação remota podem ocorrer após a abertura. É necessário medir separadamente o primeiro conteúdo visível, a primeira paginação utilizável e a conclusão da geração de locations.
- Mudanças de fluxo recriam o viewer por necessidade da engine; isso deve continuar restrito a mudanças de layout/flow, não a atualizações de estado do rodapé.
- A posição é persistida com debounce de 700 ms e sincronizada com atraso; preservar esse comportamento de durabilidade enquanto se mede latência de gravação.
- A extração de texto para TTS, mudanças de fonte/tema, rotação, seleção, notas e navegação de capítulos precisam ser testadas em livros curtos e longos.

### Trabalho de fundo

- O registro do Workmanager foi retirado do caminho crítico: agora é agendado após o primeiro frame. A inicialização do Supabase continua antes do `runApp`, pois a sessão autenticada e o cliente são dependências do shell atual; o tempo restante do bootstrap ainda precisa ser medido antes de alterar esse contrato.
- A migração de metadados/capas de EPUBs legados agora aguarda dois segundos após abrir a biblioteca, pausa enquanto há importação ou abertura do leitor e cede tempo entre os registros. Isso reduz a disputa imediata por CPU/I/O sem abandonar a migração.
- A migração de capas/metadados de EPUBs antigos percorre os registros e inspeciona arquivos sequencialmente em isolates. Embora não bloqueie diretamente o primeiro frame, pode competir por CPU e I/O enquanto o usuário navega. Medir seu impacto antes de redesenhar o processamento.
- `CoverThumbnail` observava o `CoverPreviewsController` inteiro. Uma invalidação de capa notificava todos os thumbnails visíveis, embora apenas uma edição tivesse mudado. **Correção aplicada:** listenables por edição, invalidação seletiva e retenção limitada de revisões sem listeners; a atualização da capa correspondente permanece imediata.
- Importação, hashing, ZIP/XML e leitura de capas precisam permanecer fora da thread de UI.
- Não usar caches sem limite para bytes de capas ou documentos; validar pressão de memória em sessões longas.

## Próximas otimizações recomendadas

1. Instrumentar tempos de troca de aba, abertura do acervo, abertura do EPUB, primeiro frame do viewer, primeira paginação e mudança de página com `Timeline`/DevTools.
2. Rodar profiling em modo profile/release em aparelho físico de entrada e em Web; não usar somente Flutter test/debug para decidir desempenho.
3. Medir o custo da migração de EPUBs legados e limitar/adiar tarefas de fundo enquanto o leitor estiver ativo, se os traces confirmarem disputa por CPU/I/O.
4. Medir a busca de visitante com 1.000, 5.000 e 20.000 exemplares; se o filtro ainda exceder o orçamento de frame, mover filtragem/agrupamento para isolate com controle de geração e cancelamento lógico.
5. Medir serialização do fallback Hive e operações de sincronização; só então decidir sobre particionamento, índices ou migração de persistência.
6. Verificar se as páginas de perfil, social, configurações e leitura fazem requisições redundantes ao voltar à aba; manter cache com invalidação explícita, sem dados fictícios.
7. Criar um benchmark reproduzível com dataset sintético, registrando tamanho de dados, dispositivo, versão do Flutter, modo de build e percentis p50/p95.

## Instrumentação disponível para a homologação

Os eventos abaixo aparecem no timeline do Flutter DevTools, sem enviar dados de uso para serviços externos:

- `app.bootstrap`: inicialização até o primeiro frame, incluindo inicialização local, preferências e sessão Supabase.
- `guest-library.load`: leitura, ordenação, agrupamento e indexação do acervo visitante.
- `epub.import.batch`: ciclo completo da seleção, preparação, fila e persistência de um lote.
- `epub.open`: preparação e navegação até o leitor EPUB.

A homologação deve registrar dispositivo, versão do Android/Flutter, modo profile ou release, tamanho do acervo/livro e percentis p50/p95. Os traces instrumentam os caminhos críticos, mas não substituem medições em aparelho físico nem provam, sozinhos, os limites de desempenho propostos.

## Critérios propostos de aceite

- Troca entre abas já visitadas: p95 abaixo de 100 ms no aparelho de referência, sem frame travado perceptível.
- Interações de paginação e controles do leitor: p95 abaixo de 100 ms; frames regulares dentro do orçamento de 16,7 ms em 60 Hz, registrando separadamente frames de WebView.
- Nenhuma atualização de progresso TTS ou relógio deve reconstruir o widget do viewer.
- Acervo de 20.000 registros deve construir apenas os itens visíveis e manter busca responsiva; medir p50/p95 em vez de presumir aprovação.
- Abertura de EPUB deve apresentar feedback imediato, não bloquear a UI durante hashing/inspeção e preservar a posição, notas e progresso.
- Nenhuma otimização pode perder exemplares, alterar IDs, misturar dados de visitante/conta ou descartar posição de leitura.

## Fila persistente de importação EPUB

- A seleção é preparada em uma fila Hive separada por identidade de biblioteca, sem misturar visitante e contas.
- Cada arquivo é validado por extensão/tamanho e gravado na fila antes do processamento. A fila é limitada a 100 MiB no total e 25 MiB por EPUB para evitar crescimento ilimitado do armazenamento local.
- O processamento é sequencial e remove o item da fila somente depois de persistir o livro ou confirmar duplicidade/arquivo inválido. Falhas de armazenamento permanecem pendentes para nova tentativa.
- Ao abrir a biblioteca, itens pendentes são retomados automaticamente. O usuário pode pausar o lote; itens já preparados permanecem salvos e serão retomados na próxima abertura ou operação de importação.
- O livro é gravado antes da remoção do item temporário. Se o processo for encerrado entre essas duas operações, o SHA-256 impede a criação de uma cópia ao retomar.
- Limite conhecido: se o aplicativo for encerrado enquanto ainda está copiando um arquivo selecionado para a fila, esse arquivo específico ainda não está persistido; os itens já preparados estão protegidos. A seleção original do sistema operacional não pode ser garantida após encerramento forçado.
- A fila temporária ocupa espaço local adicional até a conclusão. A interface deve mostrar falhas de espaço e não descartar itens pendentes silenciosamente.

## Validação adicional da importação em lote

- Teste unitário em `epub_import_queue_persistence_test.dart`: prepara quarenta registros (vinte conteúdos únicos e vinte duplicatas), valida a deduplicação por SHA-256 e confirma a persistência dos bytes após fechar e reabrir a caixa Hive. Ele não substitui o teste ponta a ponta do seletor de arquivos.
- O CI também valida `dart format`, análise estática, bateria Flutter e builds Android/Web; a homologação só será considerada aprovada depois que essas etapas passarem.
- A seleção real por plataforma (Android/Web), importação ponta a ponta de 40 arquivos, falha de armazenamento no meio do lote e retomada após encerramento forçado ainda precisam ser validados no dispositivo/navegador de destino.
- A gravação individual por `box.put` é intencional: um erro em um arquivo posterior não desfaz os anteriores. O lote é sequencial para limitar pico de memória; não deve ser convertido em `Future.wait` sem teste de pressão de memória.

## Limites desta revisão

Esta foi uma revisão estática orientada aos caminhos críticos de navegação, biblioteca, persistência e EPUB. Formatter, analyzer, testes e builds estão sendo validados pela CI desta branch; profiling e homologação em dispositivo físico permanecem pendentes. Não há benchmark de aparelho real nesta entrega.


### Inicialização offline-first

O bootstrap agora renderiza a experiência local no primeiro frame e inicia `Supabase.initialize` somente após esse frame. Se a inicialização conectada falhar, a biblioteca local permanece disponível e o estado é informado na Home. O worker de sincronização só é iniciado após o cliente conectado ficar pronto. Isso remove a inicialização do Supabase do caminho crítico de apresentação, mas ainda não comprova o tempo total em dispositivo: medir cold start e warm start em Android físico continua obrigatório.

## Revisão de navegação e leitura no PR 38

O início do app espera Hive e preferências em paralelo. As rotas selecionam só o estado de autenticação ou o identificador da conta. O acervo conectado reutiliza a lista de exemplares ativos na paginação sem filtros após a primeira consulta. Escritas e substituições do acervo invalidam a lista. No acervo visitante, a ordenação prepara títulos em minúsculas uma vez por exemplar e a busca usa os resultados anteriores quando a consulta se torna mais específica na mesma estante.

Em apps/client, flutter test benchmark/navigation_test.dart com 20 mil exemplares registrou 95 ms antes e 54 ms depois no primeiro agrupamento. Cinco buscas progressivas levaram 24.444 e 8.261 microssegundos, respectivamente. Dez leituras do resultado pronto passaram de 298 para 392 microssegundos. São amostras locais de processamento em teste, com atribuição direta da lista. Não medem FPS, memória ou latência de navegação no aparelho.

## Paginação e paginômetro

O Foliate abre por padrão livros novos em Android e Web. Uma posição clássica anterior continua acessível pelo leitor clássico. O menu da biblioteca permite escolher o leitor. A página lógica e o total lógico são localizações do Foliate baseadas no tamanho das seções. O número de telas do capítulo depende da diagramação. A estimativa de tempo é do motor. Nenhum desses números alimenta a contagem.

O paginômetro local do Foliate usa o hash do arquivo, índice da seção e intervalos de texto UTF-16 no corpo do capítulo. Uma página fixa sem intervalo usa a seção como unidade. Por conta e aparelho, o Hive guarda cobertura e totais diários juntos por capítulo. A posição sincronizada não importa contagens. O registro físico manual permanece separado. Outro arquivo, mesmo com título idêntico, tem histórico próprio.

A regra operacional estima leitura após oito segundos contínuos com o leitor ativo e sem diálogo. Trechos já cobertos são descontados. Mais da metade da tela precisa ser inédita para somar uma unidade. A cobertura é consolidada mesmo quando a fração nova é menor. Não há crédito por saltos intermediários ou por períodos incompletos ao encerrar o app. Reabrir recupera os registros já gravados. Permanência é uma aproximação, não prova de atenção. A contagem não é compartilhada entre dispositivos nem realizada no leitor clássico.

## Segunda rodada de medições no PR 38

Em apps/client, execute `flutter test --no-pub -r expanded benchmark/filtered_pages_test.dart`. O cenário abre uma conta com armazenamento simulado, 20 mil exemplares e autores alternados. Cada rodada percorre 200 páginas de 50 resultados e verifica todos os IDs. O relógio exclui a abertura da conta. Na mesma máquina, a implementação anterior levou 709, 661 e 668 ms. Com CopyPages levou 78, 24 e 52 ms. A mediana caiu 92%. O cursor avança conforme a demanda e retém referências de apenas uma consulta por conta. Alterações persistidas, reversões e substituições de dados descartam o cursor. O primeiro filtro sem resultados ainda pode percorrer a coleção inteira.

O cofre serializa um registro de cada vez, reutiliza os bytes no cálculo da assinatura e na criptografia e mantém as alterações cifradas até a transação. A mudança preserva o formato de armazenamento e a recuperação. Não foi medido o pico de memória.

No Chromium, três séries de 64 blocos de 128 KiB de dados sintéticos levaram 526, 424 e 356 ms com Uint8Array.from e atob, 20, 20 e 20 ms com Uint8Array.fromBase64 e 35, 33 e 34 ms com o laço de compatibilidade. O teste isola a conversão JavaScript e exclui o transporte pela ponte Android e a renderização. O teste tooling/foliate/smoke.py compara os bytes reconstruídos nos dois caminhos e abre um EPUB de teste.

Para a próxima avaliação, medir em modo profile no aparelho de referência. Separar abertura fria, troca de abas, digitação, rolagem com capas e abertura de EPUBs com imagens. Registrar p50 e p95 de tempo de quadro, memória antes e depois de dez ciclos e tempo até o primeiro texto. Priorizar consulta paginada no armazenamento ou leitura de EPUB por arquivo conforme o gargalo observado.

## Validação da 1.0.2

- Execute em apps/client os testes de navegação e consulta com `flutter test benchmark/navigation_test.dart benchmark/filtered_pages_test.dart`. Os números medem lógica em memória em modo de teste. Compare o mesmo aparelho e a mesma compilação. O CI também verifica resultados e ordem.
- Em dispositivo real, rode `flutter run --profile --dart-define=PROFILE_FRAMES=true` com as configurações de homologação. No DevTools, filtre Logging por `acervo.performance`. A cada 120 quadros renderizados, veja quantos excederam o orçamento da tela em construção ou rasterização, o pior tempo em microssegundos e a memória residente do processo. Inspecione também o processo WebView no Android. Uma tela parada não gera amostras. Compare em Performance os tempos de abertura, rolagem, retorno entre abas e troca de capítulos, com e sem rede.
- Com 2 mil exemplares ou mais, a consulta sem filtros usa um índice SQLite temporário de ordinais por acervo. A primeira página e buscas filtradas usam o cursor local. A sincronização ainda mantém os documentos decifrados em memória. O índice é descartado após mudanças.
- O Foliate no Android valida o SHA-256 em fluxo antes de abrir arquivos locais com hash conhecido. Lê o ZIP por intervalos de até 128 KiB. A verificação ainda percorre todo o arquivo. O leitor clássico, arquivos legados sem hash e o navegador mantêm a abertura anterior. Execute `python tooling/foliate/smoke.py` em ambiente com Playwright e Chromium.
- Aplique a migração 20261218000000 primeiro em homologação. Abra o mesmo arquivo em duas instalações da mesma conta, avance rapidamente e permaneça em um trecho por oito segundos. Feche o leitor, reabra no outro aparelho, altere fonte e volte ao trecho. Confira os totais após reconectar e reabrir. A fila transfere trechos novos por livro em lotes de até 100 na abertura, após um minuto com registros ou na saída. Posição e páginas físicas são independentes. O histórico anterior permanece local porque os totais diários antigos não possuem eventos individuais para reconstrução.
- No workflow APK Android, a opção split gera arquivos separados por ABI em debug. Para comparar tamanho, instale somente a arquitetura do aparelho. O padrão continua universal.
