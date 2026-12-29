# Auditoria e plano de correção — paridade do acervo visitante e autenticado

**Status:** auditoria arquitetural inicial; paridade ainda não comprovada.  
**Branch:** `feature/library-parity-contract`, baseada no head da rodada F3–F5.  
**Regra:** não integrar em `main`; não alterar a persistência existente nem descartar dados durante a migração.

## 1. Diagnóstico confirmado no código

Os dois modos compartilham alguns elementos visuais, mas não compartilham hoje um único fluxo de aplicação.

| Área | Visitante | Autenticado | Diferença / risco |
|---|---|---|---|
| Persistência | `GuestLibrary` sobre Hive | `LibraryRepository` / API NestJS / PostgreSQL | Adaptadores distintos, como esperado. |
| Estado da tela | `BookListController` | `LibraryController` e controladores auxiliares | Estado, cache, paginação e invalidação implementados separadamente. |
| Listagem visual | `LibraryView`, `LibraryBookCard` e partes do cabeçalho compartilhadas | Os mesmos componentes em parte da tela | Compartilhar o card não garante paridade dos fluxos. |
| Busca | Índice local em memória; campos título, autor, edição, editora, ISBN e estante | SQL remoto; título, autor, rótulo da edição, editora, ISBN e estante | Campos são aproximadamente correspondentes, mas não há contrato executável único entre Dart e SQL. |
| Ordenação | Índice local ordenado pelo título | SQL ordena por título, rótulo, edição, registro e ordinal | Critério e estabilidade não são idênticos. |
| Agrupamento por edição | Chave `GuestCopy.editionKey` (ISBN ou título/autor) | `Edition.id` | Identidades podem produzir grupos diferentes. |
| Agrupamento por série | Texto `inventory.series` informado no exemplar | `Edition.workId` do catálogo | Identificadores têm semânticas diferentes; a mesma coleção pode aparecer agrupada de forma diferente. |
| Resumo de volumes | Não usa a projeção editorial `SeriesCollection` | Usa `SeriesCollection` e intervalos editoriais | O resumo e a classificação não têm equivalência. |
| Cadastro/edição | `BookFormPage` compartilhado com persistência Hive | O mesmo `BookFormPage`, com callback de persistência conectada/API | A tela e a sequência visual já são compartilhadas; a divergência está no contrato de dados e nos casos de uso/adaptadores, não na existência de telas distintas. |
| Organização/inventário | Operações locais em `GuestLibrary` e `Organizer` | Endpoints e controladores de coleção/inventário | Necessário comparar regras, limites, conflitos, desfazer e estados de erro. |
| Sincronização | Dados locais permanecem no dispositivo | API e armazenamento protegido | O login precisa mesclar, detectar duplicatas e preservar a origem local; não pode substituir um conjunto pelo outro. |

### Evidência específica da busca

O índice visitante em `BookListController._index` prepara os campos localmente. A consulta autenticada em `CollectionService.copies` aplica `strpos(lower(concat_ws(...)), lower(q))` sobre campos equivalentes. A intenção é próxima, mas os critérios de ordenação e a implementação do contrato estão duplicados. A classe Dart `LibrarySearch` já centraliza normalização e agrupamento genérico, porém não representa ainda o contrato completo usado pela consulta SQL.

### Evidência específica das séries

A biblioteca autenticada agrupa por `workId` e calcula cobertura editorial com `SeriesCollection`. O visitante agrupa pelo texto de `inventory.series`. Não é seguro converter automaticamente um texto livre em um `workId`, nem inferir identidade de obra a partir de ISBN/título. A solução precisa persistir uma identidade canônica de obra quando ela existir e preservar o nome manual como metadado separado.

## 2. Arquitetura-alvo

Separar três responsabilidades sem duplicar regras:

1. **Domínio/aplicação compartilhados:** modelos de leitura da coleção, normalização, busca, ordenação, agrupamento, filtros, validações e casos de uso para cadastrar, editar, remover/restaurar, mover, organizar estantes, conservação e metadados de inventário.
2. **Porta de persistência:** contrato único de operações do acervo, com resultados e erros tipados. O domínio não conhece Hive, HTTP, Supabase nem widgets.
3. **Adaptadores:** implementação local/Hive para visitante e implementação remota/API para conta. Os adaptadores podem diferir em paginação, disponibilidade offline e sincronização, mas não podem redefinir regras de negócio.

A interface de cadastro/edição, os componentes de confirmação e os estados de sucesso/erro devem ser compartilhados. O contexto de sessão injeta o adaptador apropriado; não deve escolher uma segunda implementação de tela/regra.

## 3. Identidade editorial e exemplares

- Obra, edição e exemplar continuam sendo entidades distintas.
- Adicionar ao registro local um `workId` opcional e versionado, preservando arquivos locais antigos. Quando ausente, manter a obra como não identificada; nunca fabricar um ID a partir do título.
- A identidade manual de série deve permanecer separada do `workId`. Pode servir para agrupamento manual, mas não deve ser confundida com identidade catalográfica.
- A projeção de série deve aplicar a mesma precedência e as mesmas regras nos dois modos: identidade de obra conhecida; agrupamento manual explicitamente solicitado; por fim, edição isolada.
- Intervalos de volumes originais continuam vindo apenas de metadados editoriais explícitos. Remix, especial e box não entram automaticamente na sequência.
- Cada exemplar físico pertence a exatamente um acervo por vez. Mover é uma operação atômica; falha não pode deixar cópia nos dois acervos nem em nenhum.

## 4. Contrato de paridade e matriz de aceite

Criar uma suíte de contrato parametrizada que execute os mesmos cenários sobre o adaptador local e o adaptador remoto, com o mesmo conjunto lógico de dados. Comparar resultados normalizados, não IDs técnicos de armazenamento.

| Cenário | Verificação obrigatória |
|---|---|
| Cadastro por ISBN, busca e manual | Mesmos campos, validações, sequência de telas e resultado lógico. |
| Quantidade e exemplares | Mesma quantidade, identidades físicas distintas e sem duplicação acidental. |
| Capa | Mesmo fallback, persistência e recuperação; offline não perde a capa local. |
| Busca | Mesmo conjunto de resultados para título, autor, edição, editora, ISBN e estante; caixa, espaços e termos ausentes. |
| Filtros e ordenação | Mesmos resultados e ordem estável, incluindo combinação de filtros. |
| Agrupamento | Mesmas edições/obras quando há identidade canônica; itens sem identidade permanecem separados. |
| Estantes | Criar, renomear, mover, remover e desfazer sem divergência. |
| Conservação/inventário | Mesmos limites, valores, histórico e comportamento para campos vazios. |
| Edição/exclusão/restauração | Mesmo estado final; falhas não apagam nem duplicam exemplares. |
| Transferência entre acervos | Um exemplar em um único acervo; conflito preserva estado anterior. |
| Offline | Visitante continua operável sem rede; conta preserva alterações locais pendentes. |
| Login e sincronização | Mesclagem determinística, deduplicação explicável e relatório de conflitos; nunca sobrescrever silenciosamente. |

## 5. Sequência de implementação

### P0 — caracterização
- Mapear todos os fluxos e operações de cada modo.
- Criar fixtures equivalentes e testes de contrato para busca, ordenação, agrupamento e operações.
- Registrar comportamento atual antes de alterar controladores.

### P1 — domínio compartilhado
- Introduzir o modelo/projeção canônica de coleção.
- Unificar regras de busca, filtros, ordenação e agrupamento.
- Corrigir identidade de obra local com migração retrocompatível.
- Expor os metadados de identidade necessários no contrato remoto, respeitando RLS.

### P2 — casos de uso e persistência
- Definir a porta comum de acervo.
- Adaptar Hive e API sem migrar ou apagar dados existentes.
- Unificar cadastro, edição, organização, inventário e movimentação no nível de aplicação.
- Garantir idempotência, conflito explícito e propriedade única do exemplar.

### P3 — interface compartilhada
- Reutilizar as mesmas telas/formulários, widgets e sequência de confirmação.
- Manter apenas diferenças legítimas de sessão, sincronização e estado offline.
- Verificar acessibilidade, navegação e estados vazio/carregando/erro.

### P4 — sincronização e regressão
- Implementar/validar merge visitante-conta sem sobrescrita silenciosa.
- Executar testes de contrato nos dois adaptadores, API, banco/RLS, Android e Web.
- Só declarar paridade após todos os cenários passarem.

## 6. Validação técnica da branch

- `shared_preferences_platform_interface` é dependência direta de desenvolvimento do app Flutter, pois testes de navegação a importam explicitamente.
- `apps/client/pubspec.yaml` e `apps/client/pubspec.lock` devem permanecer sincronizados; o CI executa `flutter pub get --enforce-lockfile` e `flutter analyze` antes da bateria completa.
- A correção de dependência não comprova paridade funcional; os bloqueios abaixo continuam obrigatórios.

## 7. Bloqueios de aceite atuais

- [x] Busca da listagem alinhada: normalização/trim, mesmos campos pesquisáveis e filtro de estante no SQL e no visitante.
- [x] Ordenação ascendente/descendente alinhada por título, rótulo, ISBN e ID físico; a API recebe a direção explicitamente.
- [ ] Identidade canônica de obra disponível em novos cadastros visitantes. O formulário preserva `workId` quando já existe, mas as fontes externas de ISBN não fornecem o ID interno do catálogo; não é seguro inventá-lo.
- [x] Metadados manuais de série/volume/total expostos na listagem autenticada e consumidos pela projeção de séries.
- [x] O mesmo `BookFormPage` permanece compartilhado; nenhuma tela paralela foi criada.
- [ ] Matriz completa de operações executada nos dois adaptadores.
- [ ] Merge visitante-conta validado sem perda ou duplicação.
- [ ] CI completa verde e revisão final.

**Conclusão:** o estado atual não atende à exigência de equivalência. O compartilhamento parcial de widgets e utilitários é uma base útil, mas insuficiente. A implementação deve avançar por etapas pequenas e verificáveis, mantendo o modo visitante funcional e a conta autenticada protegida durante toda a migração.


## 8. Execução da Rodada 1 — implementação parcial em 25/12/2026

A Rodada 1 foi iniciada na branch `feature/library-parity-contract`. Nenhuma alteração foi feita em `main` e nenhum PR foi integrado.

### Etapa 1 — identidade canônica

- [x] `workId` opcional segue preservado no modelo Hive e em snapshots antigos.
- [x] O `BookFormPage` compartilhado devolve o `workId` da edição original/semente no mesmo objeto `BookEdit`, e o adaptador visitante o persiste.
- [ ] A fonte de busca ISBN externa usada no modo visitante não fornece `workId` canônico. Não inferir identidade por título/autor/ISBN; conectar uma fonte catalográfica confiável continua pendente.
- [ ] Validar o fluxo autenticado de cadastro para garantir que o callback conectado consuma a mesma identidade sem recriar uma obra.

### Etapa 2 — regras compartilhadas

- [x] Criada identidade de edição compartilhada: ISBN normalizado; na ausência dele, título/autor normalizados; por último, ID técnico da edição.
- [x] O visitante usa a mesma função de identidade de edição da conta; a leitura de capas com a chave legada foi preservada.
- [x] A ordenação ascendente/descendente usa título, rótulo da edição, ISBN e ID físico nos dois modos.
- [x] O SQL da listagem normaliza os mesmos campos pesquisáveis do contrato Dart e recebe filtro de estante.
- [x] O endpoint autenticado devolve série/volume/total; o modelo `Copy` recebe os campos e a projeção `SeriesCollection` usa a série manual quando não existe `workId`.
- [x] O OpenAPI foi corrigido para remover campos obrigatórios duplicados e documentar `shelf` e `descending`.
- [ ] Identidade canônica para novo cadastro visitante continua limitada: `BookLookup` usa fontes externas que não conhecem o UUID interno de `catalog.works`. O fluxo preserva IDs já conhecidos e mantém a série manual como fallback; não converte ISBN/título em UUID.
- [ ] Executar testes de integração SQL com os mesmos fixtures usados no Dart e validar ordenação sob a collation do banco.
- [ ] Executar testes de integração SQL com os mesmos fixtures usados no Dart e validar ordenação sob a collation do banco.

### Etapa 3 — cadastro/edição e experiência

- [x] Confirmado no código que visitante e autenticado reutilizam o mesmo `BookFormPage`; nenhuma tela duplicada foi criada.
- [x] O payload único de submissão preserva `workId` conhecido e mantém as mesmas seções de identidade, capa, organização e inventário.
- [ ] Revisar e unificar as regras dos callbacks de persistência conectada/local, incluindo validações, quantidade, capas, estantes, conservação e erros.
- [ ] Adicionar testes de contrato do formulário executados com adaptadores local e remoto.

### Estado da rodada

**Rodada 1 avançou, mas ainda não está concluída.** Foram alinhados busca, filtro de estante, ordenação e projeção de metadados da série; foram adicionados testes de integração para a resposta da listagem e testes do controlador remoto. A identidade canônica ainda não pode ser atribuída a um novo cadastro visitante sem uma fonte interna confiável, pois os provedores ISBN retornam metadados editoriais externos, não o UUID de `catalog.works`. O comportamento seguro é preservar `workId` quando conhecido e manter a série manual separada quando não conhecido. Ainda faltam a matriz completa dos dois adaptadores, a validação de sincronização sem perda/duplicação e CI verde no HEAD atual. A Rodada 2 permanece bloqueada até essas validações.


## 9. Rodada sequencial — correções de preservação e contrato de incorporação

Na revisão dos caminhos de mutação local foram encontrados dois construtores de `GuestCopy` que não copiavam `workId`: atualização em lote de metadados de série e atualização de conservação. Ambos foram corrigidos para preservar a identidade da obra, além dos demais campos já preservados.

- [x] Testes de regressão confirmam que série e conservação não apagam `workId`.
- [x] Teste confirma que movimentação, lixeira e restauração mantêm a identidade do exemplar.
- [x] Teste do formulário compartilhado verifica o mesmo payload de edição nos modos visitante e conectado, inclusive `workId`.
- [x] Novo método local atribui `workId` somente a partir de uma edição escolhida no catálogo interno; valida todos os IDs antes de gravar e rejeita identidade conflitante sem alterar o snapshot.
- [x] Fluxo de incorporação valida conflito entre identidade já conhecida e edição selecionada; após incorporação confirmada, grava o `workId` retornado pela edição interna no snapshot visitante.
- [x] Teste de integração da API garante que a prévia não grava exemplares e que uma origem já incorporada não pode ser reassociada silenciosamente a outra edição.
- [x] Repetição da incorporação continua idempotente; a origem local não é apagada pelo fluxo.

### Limites que permanecem explícitos

Os provedores externos de ISBN continuam sem autoridade para emitir o UUID interno de `catalog.works`. Um cadastro visitante feito apenas com ISBN/metadados externos permanece sem `workId` até que o usuário associe uma edição do catálogo interno (por exemplo, na incorporação). Não há inferência por título/autor/ISBN e nenhuma identidade conflitante é sobrescrita.

A matriz de operações e a revisão de sincronização ainda precisam ser validadas em CI no HEAD atualizado. Os testes existentes cobrem operações locais e rotas autenticadas em suítes separadas; isso ainda não equivale a um contrato parametrizado único executado contra ambos os adaptadores. A paridade funcional, portanto, não está declarada como concluída.


## 10. Correções adicionais de identidade, inventário e incorporação

A revisão da matriz encontrou outros pontos em que duas representações podiam divergir ou perder metadados:

- [x] O agrupamento autenticado usa o ID real da edição do catálogo, não uma aproximação por ISBN/título/autor.
- [x] O agrupamento visitante usa ISBN normalizado; sem ISBN, usa uma identidade local compartilhada apenas pelas cópias criadas na mesma operação de quantidade. Exemplares legados sem essa identidade permanecem isolados. A chave antiga de capa continua separada e retrocompatível.

- [x] Novos exemplares visitantes recebem `localEditionId` estável por operação de cadastro em quantidade; snapshots antigos sem esse campo continuam legíveis e isolados, sem inferência por título/autor.
- [x] O formulário conectado recebe o `workId` da edição catalográfica ao carregar o exemplar.
- [x] O formulário de inventário conectado envia a versão esperada dos metadados de série; a API atualiza o registro canônico e o histórico auditável na mesma transação.
- [x] A edição offline aplica a mesma validação de versão e mantém a operação na fila para sincronização idempotente.
- [x] Testes cobrem conflito de versão offline, envio da versão pelo datasource e rejeição de atualização remota obsoleta.
- [x] A incorporação preserva título, autor, rótulo de edição e editora fornecidos no acervo local, sem alterar a edição compartilhada do catálogo; exportação round-trip coberta na integração.

### Pendências de aceite

- [ ] Confirmar CI integral no HEAD atual, incluindo gerador OpenAPI, banco Supabase e integração real da API.
- [ ] Rever a persistência de capas pessoais na incorporação: as capas locais permanecem no dispositivo e não são descartadas, mas ainda não há uma representação remota por exemplar que permita copiá-las sem sobrescrever uma capa compartilhada do catálogo.
- [ ] Completar a matriz parametrizada única dos adaptadores Hive e REST para todas as operações; hoje há cobertura complementar em suítes locais, offline, API e Supabase, mas não uma única suíte executada sobre ambos.
- [ ] Revisão final de RLS, grants, sincronização concorrente e conflito de propriedade única do exemplar.

**Estado:** as correções reduzem riscos concretos de perda de identidade, sobrescrita de metadados e importação incompleta. A paridade total ainda não está homologada. Não mesclar esta PR nem gerar APK antes da conclusão dos itens acima.
