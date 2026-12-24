# Auditoria de desempenho — V5 (fase Mobile Android)

Data: 24/12/2026  
Base: branch `V5`  
Alvo desta fase: aplicativo Flutter Android em aparelho físico. Web fica fora do escopo de desempenho enquanto não for utilizada.

## 1. Estado da evidência

A análise atual é estática, complementada por testes automatizados. Ainda não há trace de Flutter DevTools nem medições coletadas em aparelho físico. Os pontos abaixo são hipóteses priorizadas, não causas-raiz confirmadas.

## 2. Alterações já aplicadas

### Busca compartilhada

Arquivo: `apps/client/lib/shared/widgets/library_screen.dart`

O debounce passou de 180 ms para 300 ms. Isso consolida pausas curtas durante a digitação e reduz chamadas/reconstruções redundantes. Testes cobrem o limite de 299/300 ms e a reinicialização do temporizador quando a pessoa continua digitando.

### Instrumentação de frames

Arquivo: `apps/client/lib/core/performance/frames.dart`

Com `PROFILE_FRAMES=true`, o app registra janelas de 120 frames contendo:
- quantidade de frames acima do orçamento;
- frames severos, acima de duas vezes o orçamento;
- média, p50, p95 e pior duração de build/raster;
- taxa de atualização estimada, orçamento em microssegundos e RSS quando disponível.

A sumarização é isolada em função pura e coberta por testes. A instrumentação fica desativada por padrão e não altera o comportamento normal do app.

### Inicialização

O ponto de entrada já oferece `PROFILE_STARTUP=true`, com medida do tempo até o primeiro frame rasterizado e eventos de Timeline para bootstrap. Esses eventos podem ser correlacionados no DevTools com a inicialização dos serviços conectados.

## 3. Hipóteses que serão medidas no Android

### P1 — Busca e filtragem

Arquivo: `apps/client/lib/features/guest_library/presentation/controllers/book_list_controller.dart`

O índice de texto é pré-calculado e há reaproveitamento incremental por prefixo, mas a filtragem e a remontagem de grupos ainda são síncronas. Medir com 100, 1.000 e 5.000 exemplares; incluir 10.000 apenas se houver massa de dados disponível. Não mover processamento para isolates nem reescrever o índice sem evidência de jank.

### P2 — Reconstruções da área de acervo autenticado

Arquivo: `apps/client/lib/features/collection/presentation/pages/workspace_page.dart`

A página escuta o `WorkspacePageController` e observa campos do `LibraryController`. Medir durante digitação, atualização da lista, sincronização e retorno de rota. Se os traces mostrarem rebuilds amplos, extrair subárvores com escopo menor preservando o estado único e o funcionamento offline.

### P3 — Trabalho em segundo plano de EPUB

Arquivo: `apps/client/lib/features/epub/pages/epub_library_page.dart`

A migração de metadados legados e a retomada de importações podem competir por CPU/I/O. Medir navegação com fila EPUB pendente e com biblioteca legada. Se houver impacto reproduzível, limitar/pausar o trabalho quando a tela estiver inativa, sem perder a retomada.

### Ponto positivo — Lista virtualizada

Arquivo: `apps/client/lib/shared/widgets/library_view.dart`

Listas e grades usam slivers com builders; os itens são construídos sob demanda. Não há evidência estática de montagem simultânea de todos os cartões.

## 4. Procedimento de medição Android

Executar em aparelho físico, conectado via USB ou com execução equivalente:

```bash
cd apps/client
flutter run --profile --dart-define=PROFILE_FRAMES=true --dart-define=PROFILE_STARTUP=true
```

No Flutter DevTools, gravar traces separados para:

1. Inicialização a frio até a primeira tela utilizável; repetir cinco vezes.
2. Busca por título/autor/ISBN, digitando continuamente e apagando o texto.
3. Rolagem rápida e lenta do acervo, em lista e grade.
4. Alternância repetida entre Acervo, Home, Leitura, Perfil e Configurações.
5. Os mesmos fluxos com sincronização ativa.
6. Navegação enquanto a biblioteca EPUB retoma importações ou migração pendente.

Registrar modelo do aparelho, versão Android, taxa de atualização, modo de build, tamanho do acervo e estado de rede/bateria. Comparar profile com profile; não usar debug como referência de desempenho.

## 5. Critérios de avaliação

- Considerar o orçamento de frame real da tela: aproximadamente 16,7 ms em 60 Hz e 8,3 ms em 120 Hz.
- Examinar p95 e frames severos, não apenas a média.
- Meta inicial: pelo menos 95% dos frames dentro do orçamento nos cenários de digitação, rolagem e navegação, sem bloqueios longos perceptíveis.
- Inicialização: comparar mediana e pior caso das cinco execuções; separar primeiro frame da conclusão do bootstrap conectado.
- Não aceitar regressão de navegação, catálogo, EPUB ou modo offline.
- Toda correção de gargalo deve vir acompanhada de teste de regressão e nova medição no mesmo aparelho/cenário.

## 6. Limites e decisão técnica

O debounce de 300 ms reduz trabalho redundante; não prova que a lentidão geral foi resolvida. Os testes automatizados validam lógica, não fluidez física. Não declarar o app otimizado nem fazer refatorações amplas de performance antes de obter traces Android reproduzíveis.
