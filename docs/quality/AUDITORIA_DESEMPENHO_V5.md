# Auditoria de desempenho — V5

Data: 24/12/2026  
Base de análise: branch `V5`  
Escopo: Flutter Mobile e Web, digitação, navegação e listas do acervo.

## 1. Estado da evidência

Esta auditoria é estática, baseada na leitura do código. Ainda não há captura de DevTools/Flutter Performance de um aparelho real nem métricas comparativas de Web. Portanto, os pontos abaixo são classificados como gargalos potenciais observados no código, não como causa-raiz medida de todos os atrasos relatados.

## 2. Achados

### P1 — Busca compartilhada disparava atualizações com intervalo curto

Arquivo: `apps/client/lib/shared/widgets/library_screen.dart`

O campo compartilhado pelo visitante e pelo usuário autenticado aplicava debounce de 180 ms. No fluxo autenticado, cada pausa podia disparar uma nova consulta de exemplares à API; no visitante, cada pausa recalculava os grupos filtrados e reconstruía a tela.

**Ação aplicada:** debounce aumentado para 300 ms. A busca continua automática, mas consolida pausas curtas e reduz consultas/reconstruções durante a digitação.

**Regressão adicionada:** testes verificam o tempo de espera e que a digitação contínua produz apenas uma consulta com o texto final.

### P2 — Filtragem local ainda executa no isolate principal

Arquivo: `apps/client/lib/features/guest_library/presentation/controllers/book_list_controller.dart`

O índice de texto é pré-calculado ao carregar os exemplares e a busca por prefixo reaproveita resultados anteriores. Ainda assim, a filtragem e a remontagem dos grupos são síncronas. Em coleções muito grandes, isso pode consumir o orçamento de um frame, sobretudo no Web, onde o worker atual executa a transformação no mesmo isolate.

**Ação:** não alterar sem benchmark. Próxima etapa é medir 1.000, 5.000 e 10.000 exemplares e, se houver jank, reduzir o trabalho por tecla ou criar índice de grupos incremental compatível com Web e Mobile.

### P3 — Reconstrução da página autenticada

Arquivo: `apps/client/lib/features/collection/presentation/pages/workspace_page.dart`

A página escuta o `WorkspacePageController` e chama `setState` quando ele notifica. Também observa um conjunto de campos do `LibraryController` via `context.select`. Isso pode reconstruir uma parte ampla da tela em atualizações de estado.

**Ação:** manter como hipótese até medir. Se confirmado, separar cabeçalho, lista, sincronização e ações em subárvores com escopo de rebuild menor, sem duplicar estado nem quebrar o modo offline.

### P4 — Trabalho em segundo plano na área de leitura

Arquivo: `apps/client/lib/features/epub/pages/epub_library_page.dart`

A biblioteca EPUB agenda migração de metadados legados após dois segundos e retoma importações pendentes. A migração cede tempo entre registros e inspeciona arquivos com `compute`, mas a branch de navegação mantém páginas vivas. Em bibliotecas antigas grandes, esse trabalho pode competir por CPU/I/O com outras telas.

**Ação:** medir com EPUBs legados e importações pendentes. Se houver impacto, pausar ou limitar o trabalho quando a rota estiver inativa e retomá-lo quando a tela voltar.

### Ponto positivo — Lista virtualizada

Arquivo: `apps/client/lib/shared/widgets/library_view.dart`

A lista e a grade usam slivers com builders; os cartões visíveis são construídos sob demanda. Não há evidência de que todos os cartões estejam sendo montados simultaneamente.

## 3. Instrumentação disponível

O app já possui instrumentação opcional em `core/performance/frames.dart`.

Executar em aparelho Android físico:

```powershell
flutter run --profile --dart-define=PROFILE_FRAMES=true --dart-define=PROFILE_STARTUP=true
```

Registrar no Flutter DevTools > Performance:
1. Inicialização a frio e primeira abertura do Acervo.
2. Digitação contínua na busca com 1.000, 5.000 e 10.000 exemplares.
3. Alternância repetida entre Acervo, Home, Leitura, Perfil e Configurações.
4. Navegação durante sincronização e durante migração/importação EPUB.
5. Repetir os cenários no Web em build de produção.

O monitor de frames registra janelas de 120 frames e contabiliza frames cujo maior tempo de build/raster ultrapassa o orçamento estimado pela taxa de atualização da tela. Para 60 Hz, o orçamento de referência é aproximadamente 16,7 ms; para 120 Hz, aproximadamente 8,3 ms.

## 4. Critérios de aceite

- Nenhum erro novo em `flutter analyze` ou nos testes.
- Busca não deve gerar rajadas de consultas a cada tecla; texto final deve prevalecer quando respostas antigas terminarem depois.
- Em 60 Hz, pelo menos 95% dos frames dos cenários de digitação e navegação devem ficar dentro de 16,7 ms, sem travamentos longos perceptíveis.
- Nenhum bloqueio da thread principal causado por leitura, indexação, decodificação de capa ou sincronização.
- Visitante e autenticado mantêm os mesmos componentes e sequência de uso.
- Offline continua funcional; nenhum trabalho de otimização pode exigir rede.
- Validar separadamente Android físico e Web de produção.

## 5. Limitações atuais

A alteração do debounce é uma redução segura de trabalho redundante, não uma comprovação de que todo o atraso foi eliminado. A causa-raiz global só pode ser confirmada com traces de execução nos dispositivos e cenários reais. Não declarar a experiência otimizada até comparar as métricas antes/depois.
