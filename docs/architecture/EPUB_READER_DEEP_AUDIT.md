# Auditoria aprofundada — EPUB Reader (V3)

**Branch auditada:** `v3`  
**Escopo:** `apps/client/lib/features/epub` — composição do leitor, controllers, serviços, widgets, persistência local/remota e testes existentes.  
**Tipo de auditoria:** inspeção estática do código e dos testes versionados. Não foram executados Flutter tests, analyze, builds, emulador ou aparelho físico nesta auditoria. Nenhum código funcional foi alterado.

## Atualização para a V3.2

A análise abaixo descreve a branch original `v3`. Na V3.2, a página clássica
já delega a composição da sessão a `EpubClassicReaderSession`.
`EpubReaderDisplayController` agrupa atualizações de renderização e separa
a prévia dos sliders da persistência da preferência. O Foliate registra
intervalos de conteúdo para o paginômetro. O modo clássico salva a posição
e exibe um aviso de que sua leitura fica fora da contagem.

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


---

## 9. Estrutura arquitetural oficial definida para a feature EPUB

**Decisão arquitetural — 17/12/2026**

A estrutura abaixo passa a ser o padrão-alvo obrigatório para a feature EPUB na branch `v3` e referência para futuras features. A organização deve deixar explícitos os limites entre páginas, componentes visuais, coordenação de estado/casos de uso, domínio, engine e infraestrutura.

### 9.1 Árvore de diretórios desejada

```text
features/
└── epub/
    ├── pages/
    │   ├── epub_library_page.dart
    │   ├── epub_reader_page.dart
    │   └── epub_library_statistics_page.dart
    │
    ├── widgets/
    │   ├── library/
    │   ├── reader/
    │   └── settings/
    │
    ├── controllers/
    │   ├── reader/
    │   │   ├── epub_reader_controller.dart
    │   │   ├── epub_reader_display_controller.dart
    │   │   ├── epub_reader_audio_controller.dart
    │   │   ├── epub_reader_lifecycle_controller.dart
    │   │   ├── epub_reader_navigation_controller.dart
    │   │   ├── epub_reader_location_coordinator.dart
    │   │   ├── epub_reader_text_selection_controller.dart
    │   │   └── ...
    │   └── library/
    │
    ├── data/
    │   ├── datasources/
    │   ├── repositories/
    │   ├── models/
    │   └── ...
    │
    ├── domain/
    │   ├── entities/
    │   ├── services/
    │   └── ...
    │
    ├── engine/
    │   ├── adapters/
    │   ├── models/
    │   └── ...
    │
    └── services/
        ├── platform/
        ├── export/
        └── ...
```

A árvore representa a organização-alvo, não afirma que todos os diretórios já existem. Diretórios vazios ou camadas sem necessidade real não devem ser criados apenas para preencher o desenho.

### 9.2 Responsabilidade e limites de cada diretório

| Diretório | Responsabilidade permitida |
|---|---|
| `pages/` | Composição das telas, ligação entre widgets/controllers e encaminhamento de eventos de ciclo de vida do Flutter quando necessário. Não deve concentrar regras de negócio, persistência ou coordenação complexa. |
| `widgets/` | Componentes de interface reutilizáveis e específicos da feature, sem acesso direto a persistência ou sincronização. Subpastas por contexto visual, como `reader/`, `library/` e `settings/`. |
| `controllers/` | Estado, validação, casos de uso e orquestração de fluxos. Subpastas por contexto funcional, como `reader/` e `library/`. Controllers devem ter dependências explícitas e testes próprios. |
| `data/` | Persistência e acesso a fontes externas. Criar `datasources/`, `repositories/` e `models/` quando houver responsabilidades concretas que justifiquem cada divisão. |
| `domain/` | Regras e conceitos independentes de Flutter, plugins, Hive, Supabase e detalhes de interface. Entidades, políticas e serviços de domínio quando necessários. |
| `engine/` | Contratos e adaptadores do mecanismo de leitura EPUB, isolando o plugin/implementação concreta do restante da feature. |
| `services/` | Integrações transversais específicas da feature, principalmente plataforma e exportação, quando não forem responsabilidade de data ou domínio. Não deve virar uma pasta genérica para esconder dependências sem limite claro. |

### 9.3 Regras obrigatórias

1. A Page deve permanecer preferencialmente entre 100 e 300 linhas físicas e nunca ultrapassar 500 linhas sem justificativa documentada.
2. Não compactar código, encadear instruções artificialmente ou criar arquivos minúsculos apenas para atingir o limite.
3. Cada controller deve ter uma responsabilidade coesa, dependências explícitas e testes que protejam seu contrato.
4. Widgets não devem executar operações de persistência ou sincronização diretamente.
5. A camada de domínio não deve depender de Flutter, plugins ou armazenamento concreto.
6. A engine deve ser acessada por limites/adaptadores claros; não espalhar detalhes do plugin EPUB pelas Pages.
7. A pasta `data/` é condicional: não criar models, repositories ou datasources artificiais quando o código não precisar deles.
8. Mover arquivos e atualizar imports em mudanças coordenadas, preservando APIs públicas e comportamento.
9. Não misturar a consolidação estrutural com mudanças funcionais grandes. Primeiro concluir e testar as extrações da etapa 3; depois reorganizar.
10. A mesma convenção deve ser considerada para novas features do produto, adaptando apenas subpastas que tenham necessidade real.

### 9.4 Mapeamento de migração da estrutura atual

| Estrutura atual | Destino arquitetural |
|---|---|
| `presentation/pages/` | `features/epub/pages/` |
| `presentation/widgets/` | `features/epub/widgets/`, organizados por contexto |
| `presentation/controller/` | `features/epub/controllers/`, plural, com subpastas `reader/` e `library/` |
| `presentation/dialogs/` | Widgets de diálogo em `widgets/` ou apresentação de fluxo coordenada por controller; não manter pasta de dialogs como camada paralela sem justificativa |
| `presentation/services/` | `services/`, `data/` ou `domain/`, conforme a responsabilidade real de cada serviço |
| `data/` atual | `data/`, com subdivisão somente quando necessária |
| `domain/` atual | `domain/`, refinado por entidades e serviços quando houver ganho concreto |
| `engine/` atual | `engine/`, refinado para contratos/adapters/models quando aplicável |

### 9.5 Sequência de adoção

- [ ] Concluir as extrações funcionais da etapa 3, com testes focados após cada fluxo.
- [ ] Corrigir e validar a concorrência de posição/reconciliação remota.
- [ ] Extrair navegação e ações de leitura restantes, preservando contratos.
- [ ] Revisar a Page e reduzir sua responsabilidade antes da movimentação de diretórios.
- [ ] Consolidar a árvore Feature-First em uma mudança coordenada, atualizando imports e testes.
- [ ] Aplicar verificação automatizada para impedir Pages acima de 500 linhas.
- [ ] Só então avançar para a etapa de paginação EPUB versus paginômetro.

---

## 10. Registro de execução — correção da concorrência de posição

**Branch:** `v3`  
**Commits:** `6439ebc`, `01ffa3e`, `754ea5e` (prefixos)

A inspeção do `EpubReaderLocationCoordinator` confirmou uma condição de corrida: a revisão local só era incrementada a partir da segunda relocação. Assim, uma primeira posição emitida pela engine enquanto a reconciliação remota estava pendente não invalidava a resposta remota.

Correções aplicadas:

1. Toda relocação local agora incrementa a revisão, inclusive a primeira.
2. A operação de reconciliação captura também a geração do viewer e descarta respostas pertencentes a uma geração anterior.
3. Erros de operações assíncronas obsoletas não são propagados como erros da sessão atual.
4. Foram adicionados testes com `Completer` para cobrir a primeira navegação local durante uma reconciliação pendente e a troca de geração do viewer durante a requisição.

**Validação:** os testes foram adicionados ao repositório, mas ainda não foram executados por Flutter. O CI #886 consultado anteriormente permanecia pendente e não disponibilizava jobs. Portanto, a correção está aplicada no código, mas aguarda `dart format`, `flutter analyze` e execução dos testes para ser considerada validada.

**Próximo passo da etapa 3:** extrair a coordenação de navegação (sumário, busca, footnotes e navegação por CFI) para um controller/coordinator coeso, mantendo diálogos e widgets como apresentação. Depois, revisar e extrair as ações de leitura restantes, uma por vez.


## 11. Registro de execução — extração da navegação

A coordenação básica da navegação foi extraída para `EpubReaderNavigationController`.

Responsabilidades agora concentradas no controller:
- manter a lista de capítulos carregados pela engine;
- expor uma cópia não modificável dessa lista;
- normalizar e encaminhar consultas de pesquisa;
- ignorar consultas vazias;
- centralizar navegação por CFI, ignorando valores vazios.

A `EpubReaderPage` agora injeta os callbacks da engine no controller, encaminha os capítulos carregados para ele e usa seus métodos ao abrir sumário e pesquisa. `EpubReaderNavigationDialogs` continua responsável exclusivamente pela apresentação dos diálogos e pela interação visual, sem ser duplicado pelo controller.

Arquivos adicionados:
- `presentation/controller/epub_reader_navigation_controller.dart`
- `test/features/epub/epub_reader_navigation_controller_test.dart`

A Page passou de 953 para 956 linhas físicas nesta extração; portanto, a mudança não foi uma tentativa de atingir o limite de tamanho. O ganho é o isolamento das chamadas de navegação e do estado de capítulos, preparando as próximas extrações. A Page continua acima do limite e ainda requer redução real de responsabilidades.

**Validação pendente:** os testes do controller foram adicionados, mas ainda não executados localmente ou confirmados pelo CI. A próxima extração da etapa 3 deve focar nas ações de leitura que ainda permanecem na Page, evitando duplicar seleção de texto e anotações já extraídas.


### Complemento da proteção de posição — 17/12/2026

A revisão adicional identificou também o caso em que a navegação local ocorre **antes** do início da reconciliação remota. O coordenador agora mantém o indicador `_hasLocalNavigation` e não inicia a reconciliação quando uma posição local já foi observada. Isso complementa a invalidação por revisão durante uma requisição pendente e a proteção por geração do viewer.

Foi acrescentado teste para confirmar que, após uma navegação local já registrada, a função de reconciliação remota sequer é chamada. A bateria de testes de concorrência agora cobre: posição local anterior à reconciliação, primeira navegação local durante a requisição e troca de geração durante a requisição.


## 12. Registro de execução — integração com recursos do sistema

Foi extraído o `EpubReaderSystemController`, responsável por centralizar:
- tratamento das teclas físicas de volume, respeitando preferência habilitada, paginação ativa e estado de erro;
- entrada e restauração do modo imersivo no Android;
- aplicação e restauração do bloqueio de orientação;
- injeção dos efeitos de sistema para permitir testes sem depender de canais nativos.

A Page mantém apenas o ciclo de vida dos recursos e encaminha os eventos ao controller. O controller não persiste preferências nem decide regras visuais; recebe o estado atual por callbacks e executa somente a integração com o sistema operacional.

Foram adicionados testes para teclas de volume, estados em que a navegação por volume deve ser ignorada, restauração da orientação e ausência de chamadas de orientação na Web.

**Validação:** a extração está registrada no código e os testes foram adicionados. A execução de `flutter analyze`, testes Flutter e builds ainda depende de CI verde. A falha anterior de CI ocorreu no `dart format` antes dessas etapas; não representa aprovação da compilação.


## 13. Registro de execução — consolidação Feature-First

A estrutura da feature EPUB foi consolidada com as implementações organizadas por responsabilidade:

- `pages/`: páginas da biblioteca, estatísticas e leitor;
- `widgets/library/`, `widgets/reader/`, `widgets/settings/` e `widgets/dialogs/`: componentes visuais agrupados por contexto;
- `controllers/reader/`: controllers e coordenadores da sessão de leitura;
- `services/export/`, `services/display/` e `services/platform/`: integrações específicas;
- `data/`, `domain/` e `engine/`: mantidos no nível da feature, sem subdivisões artificiais.

Os caminhos antigos de `presentation/` foram preservados temporariamente como arquivos de compatibilidade que apenas reexportam as implementações novas. Isso evita quebrar rotas, testes e consumidores existentes durante a transição. A implementação canônica está nos novos diretórios; os facades antigos devem ser removidos em uma etapa posterior, depois que todos os consumidores externos forem migrados.

A Page principal passou a importar diretamente controllers, widgets, diálogos e serviços pelos novos caminhos. O tema foi mantido em `services/display/`, pois depende de tipos visuais do Flutter e não pertence ao domínio puro.

**Validação:** a migração estrutural foi preparada como uma única alteração de árvore Git para preservar os arquivos e seus conteúdos. A conclusão da validação depende do CI executar formatação, análise, testes e builds sobre o novo commit.


## 14. Revisão da Page — extração da apresentação de erro

O bloco visual de falha de abertura do EPUB foi extraído para `EpubReaderErrorView`. A Page agora fornece apenas a mensagem e os callbacks de recuperação/retorno; o widget não conhece controller, persistência, engine ou ciclo de vida.

Foi adicionado teste de widget para verificar a mensagem de erro e o encaminhamento das duas ações. A Page continua acima da meta de 500 linhas e a revisão não deve ser considerada concluída até que as responsabilidades restantes sejam avaliadas e extraídas com testes.


## 15. Registro de execução — coordenação das ações de áudio

As ações de interface de leitura em voz alta foram extraídas para `EpubReaderAudioActionsController`. O controller coordena seleção de voz, atualização das preferências, pausa, retomada e alternância iniciar/parar. O motor TTS continua isolado em `EpubReaderAudioController`; a apresentação do seletor de voz permanece em `EpubReaderAudioDialogs`, injetada por callback.

A Page apenas injeta as operações e encaminha as ações do painel de configurações. Foram adicionados testes para seleção/persistência de voz, ausência de vozes, pausa/retomada indisponíveis e alternância de fala.

**Validação:** os testes foram adicionados, mas ainda aguardam execução pelo CI. A Page foi reduzida pela remoção da orquestração de áudio, sem transferir a implementação do motor TTS para a camada visual.


## 16. Registro de execução — ações do texto selecionado

As ações de copiar, compartilhar e consultar/traduzir o texto selecionado foram separadas em `EpubReaderSelectionActionsController`. O controller de seleção continua responsável por executar as operações; o novo coordenador converte seus resultados em mensagens para a interface. A Page injeta a seleção atual e encaminha os callbacks do menu.

Foram adicionados testes para confirmação de cópia, fallback de compartilhamento, resultados inválidos/longos/falha de consulta e sucesso sem mensagem adicional.


## 17. Registro de execução — ações de perfis de leitura

A Page deixou de orquestrar diretamente criação, renomeação, exclusão de perfis e aplicação/salvamento de padrões de aparência da conta. Essas ações passaram para `EpubReaderProfileActionsController`, com diálogos, persistência, atualização de preferências e feedback injetados. A camada visual fornece somente callbacks de apresentação e ciclo de vida.

Foram adicionados testes para operações de perfil, duplicidade de nomes, confirmação de exclusão e padrões de aparência. A migração dos imports internos dos controllers para os caminhos Feature-First também foi avançada, reduzindo dependências das fachadas legadas em `presentation/`.


## 18. Registro de execução — imports canônicos e consumidores migrados

As rotas e os testes da feature passaram a importar as Pages, Controllers, Widgets e Services pelos caminhos Feature-First. Também foram corrigidas dependências internas de engine e widgets que ainda atravessavam as fachadas antigas de `presentation/`.

A migração das páginas da biblioteca corrigiu imports relativos para os diretórios reais `widgets/library/`, e a folha de configurações agora usa diretamente `widgets/settings/` e `services/display/`. As fachadas antigas continuam temporariamente disponíveis para consumidores externos ainda não identificados; sua remoção fica condicionada a uma varredura completa de referências no repositório.

## 19. Fechamento da revisão arquitetural e validação CI — 17/12/2026

### Builds do HEAD 1c5f4c9

A execução `50186819496` terminou com conclusão `success`, no commit `1c5f4c9ee68b9811e5427c6e453eb4735c13bafb`. Todas as etapas do job Flutter foram concluídas com sucesso:

- `flutter pub get --enforce-lockfile`;
- `dart format --output=none --set-exit-if-changed lib test`;
- `flutter analyze`;
- bateria completa de testes Flutter;
- regressão de navegação e consultas;
- build Android Debug;
- publicação do APK de homologação;
- build Android App Bundle release (não assinado no CI);
- build Web Release.

Os jobs de API, Supabase, fluxo do catálogo/acervo e verificação de segredos também concluíram com sucesso. O workflow publicou o artefato `meu-acervo-1.0.2-debug-apk` (134.792.403 bytes; validade indicada até 31/12/2026). Esse resultado valida o HEAD acima, não commits posteriores.

### Varredura de imports legados

A varredura dos 50 arquivos Dart de teste fora de `features/epub/` encontrou dois consumidores externos que ainda importavam `features/epub/presentation/pages/epub_library_page.dart`:

- `test/features/offline/offline_router_test.dart`;
- `test/widget_test.dart`.

Ambos foram migrados para `features/epub/pages/epub_library_page.dart`, em commits posteriores ao HEAD validado pelo CI. Os principais pontos de integração da aplicação também foram inspecionados: `core/router/app_router.dart` já usa o caminho canônico; `main.dart` e os consumidores de leitura verificados não dependem da fachada antiga.

A busca de código do GitHub retornou resultado incompleto (`incomplete_results=true`) e, portanto, não serve como prova de ausência global de referências. Por segurança, os 39 arquivos de compatibilidade em `presentation/` permanecem preservados. A remoção só deve ocorrer após uma varredura local/reprodutível de todos os arquivos Dart do repositório e de todos os testes, com resultado zero de imports antigos. Não remover fachadas com base em uma busca incompleta.

### Revisão residual da Page

A contagem direta do arquivo `pages/epub_reader_page.dart` no HEAD auditado é de **798 linhas físicas** (a descrição anterior da PR mencionava 794; a contagem do conteúdo atual prevalece). A Page já delega persistência, engine, navegação, seleção, áudio, perfis, posição, ciclo de vida e integração de sistema a componentes específicos, mas ainda mantém composição e coordenação de preferências, ciclo de vida, callbacks de sessão e construção do viewer.

A Page continua acima do limite arquitetural de 500 linhas. Não foi feita divisão mecânica nem extração artificial apenas para atingir uma contagem. A revisão identifica esse ponto como **pendência arquitetural explícita**, que exige uma extração adicional coesa, com testes de caracterização, antes de classificar a arquitetura como integralmente aprovada.

### Estado de aprovação

- CI do HEAD `1c5f4c9`: aprovado, incluindo Android e Web.
- Dois imports externos em testes: migrados em commits posteriores.
- Fachadas antigas: mantidas temporariamente por falta de prova automatizada de ausência global de consumidores.
- `EpubReaderPage`: ainda acima de 500 linhas; revisão de redução não concluída.
- PR #39: permanece aberta e sem merge.

**Parecer:** a validação de build do commit `1c5f4c9` está aprovada. O refactor arquitetural completo ainda não recebe aprovação final enquanto a revisão residual da Page e a varredura global reprodutível das fachadas não forem encerradas. A próxima execução de CI deve validar o HEAD atualizado, após os commits de migração dos testes e a atualização desta documentação.

