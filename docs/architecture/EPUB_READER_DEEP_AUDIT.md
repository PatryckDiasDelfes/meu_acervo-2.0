# Auditoria aprofundada — EPUB Reader (V3)

**Branch auditada:** `v3`  
**Escopo:** `apps/client/lib/features/epub` — composição do leitor, controllers, serviços, widgets, persistência local/remota e testes existentes.  
**Tipo de auditoria:** inspeção estática do código e dos testes versionados. Não foram executados Flutter tests, analyze, builds, emulador ou aparelho físico nesta auditoria. Nenhum código funcional foi alterado.

## 1. Resumo executivo

O leitor já possui extrações úteis: controller de leitura/persistência, controller de apresentação, controller de sessão, controller e coordinator de anotações, controller de áudio, adaptador de plataforma, serviços, diálogos e widgets. Portanto, a correção arquitetural não deve ser uma extração mecânica.

O principal problema é que `EpubReaderPage` continua sendo o orquestrador de quase todos os casos de uso e possui **1.004 linhas físicas**, excedendo em 504 linhas o teto arquitetural de 500. Há ainda uma inconsistência de UX já verificável no código dos sliders: diversos controles só propagam a alteração ao soltar o dedo; outros persistem e sincronizam a cada movimento. Isso não oferece uma política uniforme de atualização ao vivo e pode explicar parte da sensação de atraso durante ajustes.

A recomendação é decompor o leitor por fluxos coesos, mantendo a Page como composição visual, sem introduzir camadas ou abstrações artificiais.

## 2. Achados priorizados

### P1 — Page excede o teto arquitetural e concentra coordenação excessiva

**Evidência:** `presentation/pages/epub_reader_page.dart`, 1.004 linhas.  
A Page mantém estado de visualização e sessão, instancia todos os controllers, coordena callbacks da engine, chama diálogos, aplica preferências, trata plataforma, controla TTS, seleção de texto, navegação, ciclo de vida, reconciliação remota, posição e relógio.

A Page também contém dezenas de métodos de caso de uso e handlers. Isso torna difícil testar fluxos isoladamente e aumenta o risco de regressão ao alterar qualquer parte do leitor.

**Recomendação:** não reduzir linhas por compactação. Extrair orquestradores de fluxo com responsabilidades claras:
- `ReaderLifecycleCoordinator`: inicialização/encerramento, lifecycle, orientação e restauração de recursos do sistema.
- `ReaderNavigationCoordinator`: sumário, busca, footnotes, navegação por CFI e ações de navegação.
- `ReaderSelectionCoordinator`: seleção, cópia, compartilhamento, consulta, tradução e ações de anotação.
- `ReaderControlsController` (ou nome equivalente): visibilidade das barras e gesto de toque central.
- `ReaderPositionCoordinator`: callbacks de localização, revisão de geração, reconciliação e flush de posição.

Esses componentes só devem ser criados se a extração reduzir acoplamento real e permitir testes independentes. A Page deve ficar preferencialmente entre 100–300 linhas e obrigatoriamente abaixo de 500.

### P1 — Sliders têm comportamento de atualização inconsistente

**Evidências:**
- `widgets/epub_reader_slider_control.dart`: quando `onChangeEnd` é informado, `onChanged` não é chamado; o valor local do slider muda, mas o estado do leitor só é atualizado no fim do gesto.
- `widgets/epub_reader_font_settings_tab.dart`: tamanho da fonte, espaçamento entre linhas e espaçamento entre parágrafos usam `onChanged: (_) {}` e aplicam a preferência em `onChangeEnd`.
- `widgets/epub_reader_more_settings_tab.dart`: opacidade/altura da régua, velocidade TTS e outros sliders também usam callback vazio durante o arraste e aplicam no fim.
- O controle de brilho no `settings_sheet` também usa callback vazio durante o arraste e só aplica ao soltar.
- Em contraste, a margem vertical usa `onChanged` diretamente, o que dispara atualização de preferência, persistência em SharedPreferences e sincronização de volume durante o arraste.

**Impacto:** o usuário vê o indicador se mover, mas não necessariamente vê a tipografia/engine/prévia/valor persistido acompanharem o gesto. Nos sliders ligados diretamente a `updatePreferences`, há o risco oposto: muitas operações assíncronas e gravações por segundo.

**Recomendação:** implementar uma política explícita de preview ao vivo + commit:
1. atualizar imediatamente o valor visual local e a prévia do painel;
2. aplicar ao viewer apenas a operação que possa ser atualizada com segurança e sem recriar o WebView;
3. agrupar/coalescer atualizações caras durante o arraste;
4. persistir a preferência em uma gravação controlada no fim do gesto (ou debounce curto);
5. garantir que o valor final seja aplicado mesmo se o usuário soltar rapidamente ou fechar o painel;
6. não executar sincronização de teclas de volume para preferências que não alteram essa configuração.

Testar o comportamento em tamanho de fonte, line-height, espaçamento de parágrafo, margem vertical, brilho, velocidade TTS e régua. A estratégia deve ser consistente, mas não precisa tratar todos os sliders como se tivessem o mesmo custo.

### P1 — Controller de apresentação mistura atualização de UI, persistência e sincronização de plataforma

**Evidência:** `controller/epub_reader_display_controller.dart`.
- `updatePreferences` altera o estado e chama `onChanged`, inicia `applyDisplaySettings` sem aguardar, persiste SharedPreferences e sempre chama `syncVolumePageTurning`.
- `applyDisplaySettings` aplica tamanho de fonte e tema via engine; a alteração de fluxo reconstrói o viewer.
- `loadSettings` inicia aplicação visual sem aguardar e aguarda chamadas de plataforma sequencialmente.

**Riscos:** trabalho de plataforma desnecessário em mudanças que não afetam volume; corridas entre persistência e fechamento; falhas de engine são apenas registradas em debug e não são comunicadas ao chamador; ausência de testes unitários específicos para o controller de apresentação.

**Recomendação:** separar a comparação de preferências em grupos (renderização, fluxo, plataforma, persistência), sincronizar apenas quando o campo relevante mudar e expor resultado/erro de aplicação visual de forma testável. Manter uma única fila/coalescência para updates do viewer, sem chamadas concorrentes à engine.

### P1 — TTS tem lógica assíncrona relevante sem testes dedicados identificados

**Evidência:** `controller/epub_reader_audio_controller.dart` gerencia handlers globais do plugin, chunking de até 3.500 caracteres, geração de operação, pausa/retomada, progresso de palavra e extração do texto da página.

A implementação tenta proteger contra conclusões tardias com `_generation`, mas os handlers registrados no plugin não carregam um identificador da operação. Um callback tardio de uma fala anterior pode, em princípio, atualizar flags/trecho falado da operação atual. O tratamento de erro também não expõe a mensagem recebida e o handler de conclusão depende de offsets/chunks internos.

**Recomendação:** criar testes com fake do TTS e engine para: início, texto vazio, múltiplos chunks, stop durante extração, stop durante fala, pausa/retomada, troca de página, troca de velocidade, erro do plugin, callbacks atrasados e dispose. Confirmar o contrato real de `awaitSpeakCompletion` e dos handlers no plugin usado antes de alterar a implementação.

### P1 — Ciclo de vida e encerramento precisam de testes de ordem e idempotência

**Evidência:** `EpubReaderPage` implementa `WidgetsBindingObserver`, alterna modo imersivo, orientação, brilho, teclas de volume, cronômetro, flush de posição e TTS. Em `dispose`, chama `_readerController.dispose()`, `_stopReaderAudio()`, sincronização de volume e restauração de brilho sem uma coordenação única de encerramento.

O controller de posição tem flush, retry com backoff e proteção para gravações pendentes. É uma parte valiosa que deve ser preservada.

**Risco:** operações assíncronas de encerramento podem competir com callbacks tardios do viewer/plataforma. A auditoria estática não comprova que haja falha, mas o fluxo merece testes específicos.

**Recomendação:** definir sequência de encerramento documentada e idempotente: bloquear novos eventos, interromper TTS, flush local, cancelar timers/listeners, restaurar recursos do sistema e só então finalizar dependências. Testar dispose repetido, app em background com posição pendente e retorno ao foreground.

### P2 — Responsabilidade e nomenclatura não seguem integralmente a convenção Feature-First acordada

**Evidência:** EPUB usa `presentation/controller/` (singular), `presentation/services/`, `presentation/dialogs/` e `presentation/widgets/`, em vez da estrutura acordada na raiz da feature com `pages/`, `widgets/`, `controllers/` e `data/` quando necessário.

Isso não é defeito funcional e não justifica mover tudo de uma vez. A divergência aumenta o custo de navegação e fiscalização arquitetural.

**Recomendação:** na refatoração gradual, consolidar a estrutura acordada: `features/epub/pages`, `widgets`, `controllers`, `data/models`, `data/repositories`, `data/datasources` quando houver necessidade real. Serviços de apresentação podem virar métodos/colaboradores de controllers ou permanecer em uma pasta claramente justificada, sem criar `data` artificial.

### P2 — A Page conhece detalhes de infraestrutura e implementação

**Evidência:** imports diretos de `flutter_epub_viewer`, `hive_ce`, `flutter/services`, `EpubPositionSync` e uso de `Box<dynamic>`, além de múltiplos dialogs/services/widgets.

**Impacto:** dependências concretas vazam para a camada de composição e dificultam testes sem WebView/plugin/Hive.

**Recomendação:** introduzir contratos apenas onde reduzam dependências concretas e viabilizem testes. A engine pode ficar atrás de um adaptador de leitura; persistência e sync devem continuar sob controllers/repositories de dados. Evitar abstrair widgets Flutter simples sem benefício.

### P2 — Paginação EPUB está visível, mas não equivale a paginômetro

**Evidência:** o rodapé recebe `chapterPage` e `chapterTotalPages` da engine e exibe “Página X de Y do capítulo”; o progresso global usa `location.progress`. O `EpubReaderSessionController` calcula tempo restante a partir de progresso e tempo ativo.

Na área do leitor inspecionada, não foi identificado um registro de páginas únicas efetivamente lidas nem uma regra de deduplicação ao revisitar páginas. Isso não prova ausência de paginômetro em outras partes do aplicativo; indica que o contrato entre engine, posição e métricas precisa ser rastreado antes de implementar.

**Recomendação:** manter três métricas semanticamente distintas:
- paginação EPUB: posição atual/total calculada pela engine (por capítulo ou pelo documento, conforme suporte real);
- progresso percentual: fração de avanço no documento;
- paginômetro: páginas únicas efetivamente visitadas, com identidade estável e deduplicação, sem incrementar ao revisitar a mesma página.

Definir a chave de página a partir de CFI/locations do EPUB, não apenas do índice visual que pode mudar com fonte, margens, orientação ou fluxo. A paginação recalculada após mudança de layout não deve inflar o paginômetro. Exigir testes de avançar, voltar, revisitar, reabrir, alterar fonte/fluxo e trocar de dispositivo.

### P2 — Reconciliação remota tem proteção de concorrência, mas cobertura precisa ser ampliada

**Evidência:** `EpubReaderController.reconcilePosition` não inicia quando há posição pendente; valida hash do conteúdo; compara a posição local antes/depois da chamada remota e evita sobrescrever navegação local mais recente. `EpubPositionSync` verifica a conta ativa e usa timeouts.

**Recomendação:** adicionar testes para timeout, usuário trocado durante a requisição, edição substituída/hash divergente, movimento local durante reconciliação, retorno remoto vazio e falha no upload. A posição local deve continuar sendo fonte operacional e não pode ser perdida por uma falha de rede.

## 3. Mapa atual de responsabilidades

| Componente | Responsabilidade observada | Avaliação |
|---|---|---|
| `EpubReaderPage` | composição + coordenação de todos os fluxos | sobrecarregada; maior prioridade |
| `EpubReaderController` | engine/source, hash, preferências, perfis, posições, sync e dispose | concentra domínios diferentes, mas contém lógica crítica de persistência que deve ser preservada |
| `EpubReaderDisplayController` | preferências visuais e aplicação na engine/plataforma | bom recorte, mas precisa separar/coalescer efeitos |
| `EpubReaderAudioController` | TTS e chunking | recorte correto; falta cobertura |
| `EpubReaderSessionController` | estimativa temporal e tempo ativo | responsabilidade coesa |
| `EpubReaderAnnotationController` | persistência compatível de notas/marcadores e aplicação na engine | acoplamento ao Hive e engine; testar efeitos |
| `EpubReaderAnnotationCoordinator` | orquestração de anotação/exportação | recorte coerente |
| `EpubReaderViewer` | adaptador visual fino da engine | adequado |
| `EpubReaderShell` | layout imersivo e barras sobrepostas | adequado; preservar para evitar reflow |
| `EpubReaderSettingsSheet` | painel e composição de abas | adequado, mas contrato de atualização precisa evoluir |
| `EpubReaderFooter` | apresentação de progresso/paginação/relógio/TTS | adequado; não deve calcular métricas |

## 4. Cobertura de testes observada

Foram identificados 26 arquivos de teste na pasta `apps/client/test/features/epub`. Entre os mais diretamente relacionados ao leitor:
- controller de leitura/persistência;
- controller de anotações;
- controller de sessão;
- preferências e compatibilidade;
- factory de display settings;
- footer;
- navegação/configurações;
- painel de configurações;
- exportação e seleção de texto;
- resolução de tema e posição.

**Lacunas identificadas na listagem/inspeção:**
- não foi identificado teste dedicado para `EpubReaderAudioController`;
- não foi identificado teste dedicado para `EpubReaderDisplayController`;
- não foi identificado teste dedicado para a Page com viewer real (a maioria dos testes de widget injeta `readerViewOverride`);
- não foi identificado teste explícito para o fluxo de toque central/visibilidade de controles;
- não foi identificado teste para geração obsoleta do viewer após rebuild por troca de fluxo;
- não foi identificado teste de reconciliação remota sob concorrência;
- não foi identificado teste de contagem de páginas únicas/paginômetro no conjunto EPUB listado.

A existência dos testes não foi tomada como prova de execução ou aprovação.

## 5. Plano de refatoração recomendado

### Etapa A — Congelar contratos e criar testes de caracterização
1. Registrar contratos dos callbacks da engine, persistência, preferências, lifecycle e TTS.
2. Criar fakes para engine, plataforma, TTS, relógio e persistência.
3. Cobrir abertura, erro, retry, mudança de fluxo, posição, lifecycle, TTS e sliders.
4. Executar os testes existentes e novos antes de mover código.

### Etapa B — Corrigir o fluxo de sliders
1. Adotar preview imediato no painel.
2. Coalescer operações da engine durante o arraste.
3. Persistir no commit final/debounce.
4. Eliminar sincronização de plataforma desnecessária.
5. Validar atualização contínua no dispositivo Android real.

### Etapa C — Extrair coordenação da Page
Ordem sugerida:
1. controles/gestos e visibilidade;
2. seleção e ações de texto;
3. navegação e diálogos;
4. lifecycle/recursos do sistema;
5. posição/reconciliação.

Após cada extração: format, analyze, testes focados e regressão dos testes EPUB. Não fazer extrações simultâneas grandes.

### Etapa D — Consolidar controllers e convenção Feature-First
1. Avaliar divisão do controller principal entre engine/session, preferências e posição/persistência.
2. Mover arquivos apenas quando os novos limites estiverem estáveis.
3. Normalizar `controllers/` plural e estrutura da feature, sem mover código por estética.
4. Aplicar regra de CI que falhe para Page acima de 500 linhas.

### Etapa E — Paginômetro e validação final
1. Rastrear o modelo de progresso/páginas efetivamente lidas no restante do app.
2. Definir identidade estável para página lida.
3. Implementar deduplicação e persistência local.
4. Testar paginação e paginômetro separadamente.
5. Validar EPUB2/EPUB3, capítulos longos, notas de rodapé, fontes, temas, rolagem/paginação, TTS e retomada em Android físico.

## 6. Critérios de aceite

- [ ] `EpubReaderPage` abaixo de 500 linhas, preferencialmente 100–300, sem compactação artificial.
- [ ] Pages apenas compõem UI; regras e estado ficam em controllers.
- [ ] Sliders refletem mudanças durante o gesto sem travar a engine nem gravar a cada frame.
- [ ] TTS robusto a stop/pause/resume, callbacks tardios e mudança de página.
- [ ] Barras sobrepostas continuam sem alterar o viewport/reflow do EPUB.
- [ ] Posição local é salva com segurança e não é sobrescrita por sync atrasado.
- [ ] Paginação EPUB, percentual e paginômetro são métricas independentes.
- [ ] Paginômetro não duplica páginas revisitadas nem infla após alteração de fonte/layout.
- [ ] Testes unitários/widget e análise estática aprovados.
- [ ] Teste em aparelho Android real e com arquivos EPUB representativos aprovado.

## 7. Limitações desta auditoria

Esta é uma auditoria estática da branch `v3`. Não houve execução de `flutter test`, `flutter analyze`, build Android/Web, profiling, inspeção de logs, testes com arquivos EPUB reais ou uso em dispositivo físico. Portanto, os riscos descritos são achados de código e hipóteses de falha a validar, não incidentes reproduzidos. Nenhuma alteração funcional foi feita.


---

## 8. Registro de execução da refatoração — 17/12/2026

O trabalho foi iniciado na branch isolada `v3`, sem merge para `main` ou para a branch vigente.

### Extrações já aplicadas

1. **Controles e gestos:** `EpubReaderControlsController` passou a concentrar visibilidade, toque central e restauração após seleção. A Page delega esses eventos ao controller.
2. **Posição e reconciliação:** `EpubReaderLocationCoordinator` passou a coordenar relocations, conclusão da geração de locations e reconciliação remota, preservando as proteções por revisão e geração do viewer.
3. **Lifecycle e relógio:** `EpubReaderLifecycleController` passou a controlar atividade em foreground/background e o timer do relógio do rodapé. A Page continua recebendo o evento Flutter de lifecycle e encaminha as transições.

Foram adicionados testes unitários para os controllers de controles, localização/reconciliação e lifecycle/relógio. A Page principal foi reduzida de aproximadamente 1.004 para 944 linhas físicas no estado consultado, ainda acima do teto arquitetural de 500.

### Validação e bloqueios

A execução de CI consultada para o commit `c11e9bf` concluiu API, fluxo de catálogo/acervo, segredos e Supabase com sucesso, mas o job Flutter falhou em `dart format --output=none --set-exit-if-changed lib test`. Por isso, `flutter analyze`, testes Flutter e builds foram ignorados nessa execução.

Após essa falha foram aplicadas correções de formatação na inicialização do controller de controles e novas extrações/testes foram adicionados. Não há, até o momento deste registro, evidência de uma execução completa e aprovada de Flutter para o HEAD mais recente. Não considerar os testes novos aprovados até a execução do pipeline.

### Próxima sequência

1. Obter uma execução verde de formatação, análise, testes e builds para o HEAD atual.
2. Continuar extraindo os fluxos restantes da Page, um por vez, com testes específicos.
3. Só então consolidar a convenção Feature-First e a estrutura de diretórios.
4. Depois implementar o paginômetro independente da paginação EPUB.

Nenhuma mudança de código funcional foi aplicada às branches de produção; o PR de acompanhamento permanece sem merge.
