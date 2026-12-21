# Auditoria técnica — Meu Acervo 2.0

> Registro contínuo de achados, riscos, validações e correções. Atualizar este arquivo ao final de cada rodada de auditoria.
>
> **Última atualização:** 2026-12-19  
> **Branch de referência:** `V3.2`  
> **Commit-base auditado:** `7a07f24f66d171075e2e540c2628736642ecfd14`  
> **Status geral:** NÃO LIBERAR MERGE até resolver os bloqueios P0/P1 e concluir a validação.

## Como manter este registro

- Não marcar um achado como corrigido sem alteração implementada e teste de regressão aprovado.
- Distinguir defeito reproduzido, risco tecnicamente fundamentado e hipótese ainda não confirmada.
- Para cada achado registrar prioridade, área, evidência, cenário de falha, impacto, correção proposta e teste de aceitação.
- Não aplicar migrations, publicar, fazer merge ou alterar produção durante auditorias sem autorização explícita.
- Acrescentar novas rodadas com data, branch e SHA analisado. Preservar o histórico anterior.

## Legenda

- **P0 — Bloqueador:** risco de perda/corrupção de dados, falha de segurança ou impossibilidade de migrar/validar.
- **P1 — Alto:** falha funcional importante, risco de inconsistência ou ausência de validação essencial.
- **P2 — Médio:** degradação relevante, comportamento incorreto em cenários específicos ou dívida técnica com impacto.
- **P3 — Baixo:** melhoria ou risco limitado.
- **Confirmado:** há evidência direta no código, log ou teste.
- **Risco:** mecanismo plausível identificado, ainda requer reprodução ou teste direcionado.
- **Pendente:** investigação incompleta.

---

## Rodada 1 — Banco, sincronização EPUB, CI e segurança administrativa

**Data:** 2026-12-19  
**Branch:** `V3.2`  
**SHA:** `7a07f24f66d171075e2e540c2628736642ecfd14`

### AUD-001 — Migration EPUB tenta recriar tabela existente

- **Prioridade:** P0
- **Status:** Confirmado por log de CI
- **Área:** Supabase / migrations
- **Evidência:** `supabase/migrations/20261218201400_epub_meter_sync.sql` cria `public.epub_meter_events`, já criada por `supabase/migrations/20261218000000_epub_meter_events.sql`.
- **Falha observada:** `ERROR: relation "epub_meter_events" already exists` (`SQLSTATE 42P07`).
- **Impacto:** atualização do banco interrompida; a migration posterior e os testes dependentes não podem ser considerados aplicados.
- **Correção proposta:** converter a migration em alteração incremental da tabela e função existentes; revisar constraints antigas, índices, políticas RLS, grants e compatibilidade com dados existentes. Não apagar/recriar a tabela.
- **Teste exigido:** aplicar toda a cadeia de migrations em banco limpo e em cópia representativa do schema anterior; executar testes SQL e verificar idempotência/ordem.

### AUD-002 — Cursor de sincronização pode ultrapassar transação ainda não confirmada

- **Prioridade:** P0
- **Status:** Corrigido e validado por teste concorrente controlado em duas transações no Supabase hospedado; não equivale a um teste de estresse prolongado.
- **Área:** Supabase / sincronização do paginômetro
- **Evidência atual:** `app_private.sync_epub_meter` mantém `pg_advisory_xact_lock(hashtextextended(owner || book_hash, 0))` até o fim da transação. O wrapper público é `SECURITY INVOKER` e delega à implementação privada.
- **Cenário validado:** a transação A adquiriu o lock e ficou aberta durante 2 segundos; a transação B iniciou depois e aguardou. A confirmou `seq=1`; B recebeu `seq=1` e `seq=2`, sem confirmação fora de ordem.
- **Retry validado:** com cursor `2`, uma repetição do intervalo de A usando outra `read_day` retornou o evento original (`seq=1`, data original), sem inserir duplicata. Os dois eventos temporários foram removidos após o teste.
- **Impacto:** o cenário de cursor ultrapassando uma transação anterior foi mitigado pela serialização por conta/livro; a fila cliente também reconhece retry pela identidade do intervalo, não pela data.
- **Teste exigido:** a suíte SQL verifica presença do lock e idempotência; o smoke concorrente foi executado manualmente com duas sessões reais. Stress test prolongado permanece recomendável.

### AUD-003 — Paginômetro pode subcontar intervalos parcialmente sobrepostos

- **Prioridade:** P1
- **Status:** Comportamento identificado no código/teste; regra de produto precisa confirmação
- **Área:** Flutter / EPUB meter
- **Evidência:** `apps/client/lib/features/reading/data/epub_meter.dart` usa limiar `fresh * 2 > span.end - span.start` para contabilização diária.
- **Cenário:** intervalo novo parcialmente sobreposto tem menos de 50% de conteúdo inédito; evento é armazenado, mas não incrementa a contagem diária.
- **Impacto:** páginas/conteúdo efetivamente lidos podem ser subcontados, especialmente em revisitas e alterações de layout.
- **Correção proposta:** definir unidade de contagem e regra de agregação com precisão; não usar limiar percentual sem requisito explícito. Separar posição EPUB de páginas únicas efetivamente lidas.
- **Teste exigido:** intervalos adjacentes, sobrepostos, aninhados, revisitados, recebidos fora de ordem e mudança de fonte/margem/layout.

### AUD-004 — CI não valida Flutter após falha de formatação

- **Prioridade:** P1
- **Status:** Confirmado por execução de workflow
- **Área:** CI / Flutter
- **Evidência:** workflow 1208, run `50409316109`; formatação falhou em `apps/client/test/features/reading/epub_meter_test.dart`; análise estática, testes Flutter e build não foram executados nessa etapa.
- **Impacto:** erros adicionais podem estar ocultos; não há evidência de build Android/Web válido para o SHA auditado.
- **Correção proposta:** formatar o arquivo, executar pipeline completo e garantir que falhas de uma etapa não sejam interpretadas como validação das etapas seguintes.
- **Teste exigido:** CI verde no SHA final, com analyze, testes, builds Android e Web.

### AUD-005 — Cobertura dos testes SQL de sincronização é insuficiente

- **Prioridade:** P1
- **Status:** Confirmado por inspeção da suíte
- **Área:** Supabase / testes
- **Evidência:** `supabase/tests/epub_meter_sync.test.sql` verifica principalmente estrutura, função, RLS e grants.
- **Impacto:** não detecta falhas de isolamento entre usuários, idempotência, cursor, concorrência, payload inválido ou reconciliação.
- **Correção proposta:** adicionar testes comportamentais e de concorrência, inclusive chamadas como usuário autenticado e tentativa de acesso cruzado.
- **Teste exigido:** matriz de casos de autorização, idempotência, cursor, limites, payload inválido e transações simultâneas.

### AUD-006 — Bootstrap de proprietário ainda não foi validado em banco executável

- **Prioridade:** P1
- **Status:** Pendente
- **Área:** Supabase Auth / administração
- **Evidência:** migration `20261218201401_verified_owner_bootstrap.sql` não chegou a ser validada na execução completa do Supabase por causa da falha anterior.
- **Impacto:** não há comprovação de que criação, confirmação posterior de e-mail, promoção do proprietário e provisionamento de usuários comuns funcionem em todos os cenários.
- **Correção proposta:** validar triggers, privilégios, SECURITY DEFINER, search_path, metadata e estado da tabela de papéis em banco limpo e banco com usuários existentes.
- **Teste exigido:** usuário comum recém-criado; proprietário já confirmado; proprietário inicialmente não confirmado e confirmado depois; repetição/backfill; não promoção de e-mail não confirmado; nenhum usuário comum recebe privilégios.

### AUD-007 — Proteção administrativa na API possui separação positiva, mas falta homologação integrada

- **Prioridade:** P1
- **Status:** Parcialmente verificado
- **Área:** API / administração
- **Evidência:** `AdminGuard` consulta `system.is_admin()`; `AdminService.setAccountRole` exige `system.is_admin_owner()`; a função SQL também verifica proprietário.
- **Impacto:** o desenho reduz dependência da UI, mas não comprova sozinho a segurança efetiva de grants, contexto da sessão, funções SECURITY DEFINER e atualização de claims.
- **Correção proposta:** revisar todas as funções SQL administrativas e testar chamadas diretas sem privilégios, com token obsoleto e com usuários distintos.
- **Teste exigido:** usuário comum recebe 403; admin comum não promove/rebaixa admin; somente owner promove/rebaixa; owner não pode se rebaixar; sessão renovada reflete mudanças.

## Situação da validação na Rodada 1

| Verificação | Resultado |
|---|---|
| API lint/typecheck/testes/OpenAPI/npm audit | Passaram na execução observada |
| Verificação de arquitetura | Passou na execução observada |
| Fluxo catálogo/acervo | Passou na execução observada |
| Formatação Flutter | Falhou |
| Flutter analyze/testes | Não executados |
| Build Android | Não executado |
| Build Web | Não executado |
| Supabase migrations/testes | Falhou na inicialização/aplicação |
| Homologação em dois dispositivos | Não realizada |
| Produção | Sem alterações nesta auditoria |
| Merge | Não realizado |

**CI observada:** [workflow run 50409316109](https://github.com/PatryckDiasDelfes/meu_acervo-2.0/actions/runs/50409316109)

---

## Rodadas seguintes

Adicionar abaixo novos achados, sem apagar ou reescrever o histórico anterior.

### Modelo de novo achado

```text
### AUD-XXX — Título objetivo
- Prioridade: P0/P1/P2/P3
- Status: Confirmado / Risco / Pendente / Corrigido e testado
- Área:
- Evidência:
- Cenário de falha:
- Impacto:
- Correção proposta:
- Teste exigido:
- Referências:
```

### Registro de correções

| ID | Correção | Commit | Teste de regressão | Estado |
|---|---|---|---|---|
| — | Nenhuma correção aplicada nesta rodada | — | — | Aberto |



## Rodada 2 — Persistência local, recuperação, fila offline e sincronização do acervo

**Data:** 2026-12-19  
**Branch:** `V3.2`  
**SHA de entrada da rodada:** `3f486037aea05f4ae254365d04703d6b8ec68ddf` (inclui o registro da Rodada 1)

### AUD-008 — Falha ao abrir o cofre impede tentativa de recuperação pela cópia Hive ainda preservada

- **Prioridade:** P1
- **Status:** Confirmado no fluxo de controle; cenário de falha ainda precisa de teste de integração
- **Área:** Persistência local / migração Hive → SQLite criptografado
- **Evidência:** `apps/client/lib/features/collection/data/local/library_storage.dart`, método `load`: `await vault?.read()` é executado antes de abrir/ler a caixa Hive. Se a leitura do cofre lançar erro (por exemplo, payload corrompido ou falha de autenticação AES-GCM), o método não tenta ler a cópia Hive. O comentário de migração informa que a cópia Hive só é excluída após a gravação e verificação do cofre.
- **Cenário de falha:** migração não concluída ou cópia Hive ainda existente; o cofre falha ao descriptografar/ler; a abertura aborta antes de tentar a fonte legada que poderia permitir recuperação.
- **Impacto:** dados legados preservados podem ficar inacessíveis pelo fluxo normal, embora ainda existam no dispositivo. O usuário recebe mensagem genérica de falha e não tem recuperação automática.
- **Correção proposta:** desenhar recuperação explícita e segura: detectar erro do cofre, verificar se a cópia Hive existe, validar o documento legado integralmente, oferecer/restaurar por caminho transacional sem sobrescrever silenciosamente dados mais recentes. Registrar telemetria local sem expor títulos/conteúdo.
- **Teste exigido:** Hive válido + cofre corrompido; Hive válido + chave ausente; migração interrompida antes de apagar Hive; cofre válido + Hive antigo; comprovar que nenhuma fonte válida é descartada.

### AUD-009 — Snapshot remoto vazio não é aplicado ao estado local

- **Prioridade:** P1
- **Status:** Risco confirmado no código; depende de o servidor permitir manifesto vazio
- **Área:** Sincronização / remoção de acervos
- **Evidência:** `apps/client/lib/features/collection/data/offline_sync.dart` retorna sem persistir quando `list.isEmpty`. `LibraryPull.fetch` pode produzir um snapshot vazio quando o manifesto remoto está vazio e o estado local ainda contém acervos.
- **Cenário de falha:** todos os acervos remotos são removidos ou uma conta passa a retornar manifesto vazio; o cliente recebe a lista vazia, mas mantém as coleções, exemplares e estantes antigas localmente.
- **Impacto:** dados excluídos remotamente continuam aparecendo no dispositivo e podem parecer sincronizados; estado entre dispositivos diverge.
- **Correção proposta:** definir a regra de negócio para conta sem acervos. Se permitido, aplicar snapshot vazio atomicamente e preservar previamente backup/recovery. Se proibido, API deve rejeitar explicitamente o estado e o cliente deve apresentar erro de integridade, nunca tratar como sucesso.
- **Teste exigido:** manifesto vazio com estado local não vazio; manifesto vazio em conta nova; remoção do último acervo em um dispositivo e propagação aos demais.

### AUD-010 — Gravação local invalida páginas temporárias de download do pull

- **Prioridade:** P2
- **Status:** Confirmado no código; impacto principal é perda de progresso temporário e re-download
- **Área:** Persistência SQLite / sincronização paginada
- **Evidência:** `apps/client/lib/features/collection/data/local/vault.dart`, método `_commit`, executa `DROP TABLE IF EXISTS download_pages` em toda gravação do cofre. O método `stagePage` usa essa tabela para permitir retomar downloads paginados após reinício.
- **Cenário de falha:** durante um pull paginado, uma ação local grava uma alteração no cofre; as páginas temporárias já baixadas são descartadas. Se o processo for encerrado antes de concluir o pull, o próximo início precisa baixar novamente o prefixo perdido.
- **Impacto:** consumo desnecessário de rede, maior tempo de sincronização e risco de nunca concluir em conexão instável. Não foi identificada perda de alterações já confirmadas no acervo por esse comportamento.
- **Correção proposta:** não apagar `download_pages` em toda gravação de registros. Invalidar somente quando escopo/revisão do download mudar, quando o snapshot for confirmado ou quando a sessão for explicitamente descartada.
- **Teste exigido:** gravar uma operação local entre páginas; encerrar/reabrir; comprovar retomada do primeiro bloco ainda válido sem novo download e sem aplicar páginas de revisão antiga.

### AUD-011 — Falha de leitura do cofre é apresentada como falha genérica sem caminho de diagnóstico/recuperação

- **Prioridade:** P2
- **Status:** Confirmado no código
- **Área:** Experiência de recuperação / observabilidade local
- **Evidência:** `apps/client/lib/features/collection/data/offline_library.dart`, `_load` captura qualquer erro, fecha o cofre, limpa o estado em memória e lança somente `Não foi possível abrir o acervo salvo. Os dados foram preservados.`. A causa original não é classificada nem encaminhada para um fluxo de recuperação.
- **Cenário de falha:** chave ausente, falha de descriptografia, schema incompatível, JSON inválido, banco bloqueado ou armazenamento cheio.
- **Impacto:** suporte e usuário não conseguem distinguir falha temporária de corrupção/chave perdida; tentativas repetidas podem não resolver o problema.
- **Correção proposta:** classificar falhas por categoria sem expor dados sensíveis, manter fonte original intacta e disponibilizar fluxo de exportação/recuperação quando tecnicamente possível.
- **Teste exigido:** simular chave ausente, erro de autenticação, banco ocupado, schema inesperado e falta de espaço; verificar mensagens específicas e preservação de dados.

## Observações técnicas da Rodada 2

- O cofre Android usa arquivo SQLite por identificador de conta derivado por SHA-256 e chave AES-GCM armazenada em armazenamento seguro. A separação por conta está presente no caminho do arquivo e no nome da chave; ainda falta homologação real de troca de conta e concorrência entre processo principal e worker.
- A migração Hive → cofre valida o documento lido antes de excluir a chave `state` da caixa Hive. Esse mecanismo é positivo, mas não cobre a falha de leitura do cofre antes da consulta Hive descrita em AUD-008.
- O registro de recuperação é atualizado por `checkpoint()`; o código mantém deliberadamente uma cópia anterior até novo checkpoint. A política de frequência e a experiência de restauração precisam ser homologadas, mas os testes atuais verificam a semântica de snapshot anterior.
- A fila offline tem testes para retomada, resposta perdida, conflitos de revisão, cadastro com estante, troca de conta e persistência. Ainda faltam testes integrados com SQLite real para corrida entre edição local durante pull, encerramento abrupto e retomada do download.
- A rotina Android de background lê a sessão persistida e cria uma instância `OfflineLibrary` em modo background. A contenção com o processo principal depende do arquivo `.guard`; falta teste em dispositivo com worker e app simultaneamente ativos.
- Nenhuma correção foi aplicada nesta rodada; os achados foram apenas registrados.

## Situação acumulada após a Rodada 2

| ID | Prioridade | Área | Status |
|---|---|---|---|
| AUD-001 | P0 | Migration Supabase | Confirmado — bloqueador |
| AUD-002 | P0 | Cursor de sincronização EPUB | Corrigido; smoke concorrente real e retry após cursor passaram |
| AUD-003 | P1 | Contagem do paginômetro | Comportamento identificado |
| AUD-004 | P1 | CI Flutter | Confirmado — validação incompleta |
| AUD-005 | P1 | Testes SQL | Confirmado — cobertura insuficiente |
| AUD-006 | P1 | Bootstrap proprietário | Pendente de execução integrada |
| AUD-007 | P1 | Segurança administrativa | Parcialmente verificado |
| AUD-008 | P1 | Recuperação Hive/cofre | Fluxo incompleto identificado |
| AUD-009 | P1 | Snapshot remoto vazio | Risco condicionado à regra da API |
| AUD-010 | P2 | Download paginado temporário | Re-download possível |
| AUD-011 | P2 | Diagnóstico de falha local | Falha de observabilidade |

### Registro de correções

| ID | Correção | Commit | Teste de regressão | Estado |
|---|---|---|---|---|
| — | Nenhuma correção aplicada nas Rodadas 1 e 2 | — | — | Aberto |


## Rodada 3 — API, autenticação, catálogo, capas e exportação de dados

**Data:** 2026-12-19  
**Branch:** `V3.2`  
**SHA de entrada da rodada:** `e6a60a5233949ff19aa0c8b210715279f54009b7`

### AUD-012 — Indisponibilidade temporária do JWKS pode ser interpretada como sessão inválida

- **Prioridade:** P1
- **Status:** Risco tecnicamente fundamentado
- **Área:** API / autenticação Supabase
- **Evidência:** `apps/api/src/auth/auth.module.ts`, `SupabaseAuthGuard.canActivate`, envolve a chamada `jwtVerify` com JWKS remoto em um `catch` genérico que sempre lança `UnauthorizedException`.
- **Cenário de falha:** token válido chega enquanto o endpoint JWKS do Supabase está indisponível, lento ou sofre timeout; a resolução da chave falha antes da validação criptográfica.
- **Impacto:** usuário válido recebe HTTP 401 em vez de erro temporário de infraestrutura (503); clientes podem tratar o problema como sessão expirada e iniciar logout/renovação desnecessária.
- **Correção proposta:** distinguir token inválido/expirado de falha de rede, timeout ou indisponibilidade do provedor JWKS. Manter 401 para falha de autenticação comprovada e retornar 503 para indisponibilidade de chave.
- **Teste exigido:** token válido + JWKS indisponível; token inválido + JWKS disponível; assinatura inválida; token expirado; timeout e recuperação após retorno do JWKS.

### AUD-013 — Exportação ZIP mantém transação e conexão PostgreSQL abertas durante leitura de capas externas

- **Prioridade:** P2
- **Status:** Confirmado no fluxo; impacto depende do volume de capas e concorrência
- **Área:** API / privacidade / desempenho
- **Evidência:** `apps/api/src/account/account.service.ts`, `exportArchive` executa `exportData` e percorre `this.covers.accountImages()` dentro do callback de `database.asUser`. O callback só termina depois de listar e baixar as capas do Storage.
- **Cenário de falha:** conta com muitas capas ou Storage lento; a exportação mantém uma transação PostgreSQL e o lock compartilhado da conta enquanto aguarda múltiplas requisições externas, cada uma com timeout.
- **Impacto:** conexões do pool ficam ocupadas por tempo elevado; em pico de exportações, pode reduzir capacidade da API. A exclusão da mesma conta também aguarda a conclusão do lock compartilhado.
- **Correção proposta:** capturar os dados e autorizações necessárias em uma transação curta; encerrar a transação antes da coleta de arquivos externos, com estratégia explícita para consistência temporal e exclusão concorrente. Considerar limite de tamanho/quantidade, timeout global, cancelamento e limpeza de temporários.
- **Teste exigido:** exportação com muitas capas; Storage lento/interrompido; cliente desconecta; exclusão concorrente; pool com concorrência limitada; garantir arquivo temporário removido em todos os caminhos.

### AUD-014 — Limite e comportamento de exportação de capas ainda precisam de proteção operacional global

- **Prioridade:** P2
- **Status:** Risco; não foi identificado limite global no fluxo examinado
- **Área:** API / exportação de dados
- **Evidência:** `Covers.accountImages` pagina arquivos em lotes de 100 e `AccountService.exportArchive` adiciona cada capa ao ZIP sem limite explícito de quantidade total, tamanho agregado ou duração total da operação.
- **Cenário de falha:** conta com grande quantidade de capas ou objetos inesperadamente grandes no Storage; exportação cresce em duração e tamanho até consumir espaço temporário, conexões e banda.
- **Impacto:** degradação do serviço, falha de exportação por falta de espaço ou saturação por múltiplas exportações simultâneas.
- **Correção proposta:** definir cotas de exportação e limites operacionais explícitos (bytes agregados, número de capas, tempo total, concorrência e espaço temporário); retornar erro recuperável e auditável quando excedidos.
- **Teste exigido:** limite exato, limite excedido, Storage com resposta lenta, diretório temporário sem espaço e várias exportações simultâneas.

## Observações técnicas da Rodada 3

- A API valida JWT com issuer, audience, claims obrigatórias e lista explícita de algoritmos. Quando usa segredo legado, restringe a HS256; quando usa JWKS, aceita ES256, RS256 e EdDSA.
- A API obtém o identificador de conta do claim `sub` validado e usa contexto transacional por requisição. A autorização administrativa efetiva consulta o banco, não depende apenas do estado visual do cliente.
- Os DTOs de sincronização limitam `known` a 500 hashes de 32 caracteres; o cadastro de exemplares limita quantidade a 1000. O parser JSON da API está configurado para 8 MB, e o limite padrão de capa fica abaixo desse teto.
- A resolução de ISBN consulta três provedores em paralelo, valida o ISBN retornado pelo BrasilAPI e confirma identificadores no Google Books. A telemetria é tratada como não crítica e não deve interromper a busca.
- As capas privadas são armazenadas sob prefixo por usuário e edição, com transformação para WebP, limite de pixels e acesso autenticado na API. Ainda é necessária homologação de isolamento real no Storage e falhas parciais de exclusão.
- A análise de RLS completa de todas as tabelas e funções administrativas permanece pendente; esta rodada não substitui auditoria SQL de privilégios.
- Nenhuma correção foi aplicada nesta rodada.

## Situação acumulada após a Rodada 3

| ID | Prioridade | Área | Status |
|---|---|---|---|
| AUD-001 | P0 | Migration Supabase | Confirmado — bloqueador |
| AUD-002 | P0 | Cursor de sincronização EPUB | Corrigido; smoke concorrente real e retry após cursor passaram |
| AUD-003 | P1 | Contagem do paginômetro | Comportamento identificado |
| AUD-004 | P1 | CI Flutter | Confirmado — validação incompleta |
| AUD-005 | P1 | Testes SQL | Confirmado — cobertura insuficiente |
| AUD-006 | P1 | Bootstrap proprietário | Pendente de execução integrada |
| AUD-007 | P1 | Segurança administrativa | Parcialmente verificado |
| AUD-008 | P1 | Recuperação Hive/cofre | Fluxo incompleto identificado |
| AUD-009 | P1 | Snapshot remoto vazio | Risco condicionado à regra da API |
| AUD-010 | P2 | Download paginado temporário | Re-download possível |
| AUD-011 | P2 | Diagnóstico de falha local | Falha de observabilidade |
| AUD-012 | P1 | JWKS / autenticação | Risco de falso 401 em indisponibilidade |
| AUD-013 | P2 | Exportação ZIP | Transação longa confirmada |
| AUD-014 | P2 | Exportação de capas | Limites globais não identificados |

### Registro de correções

| ID | Correção | Commit | Teste de regressão | Estado |
|---|---|---|---|---|
| — | Nenhuma correção aplicada nas Rodadas 1, 2 e 3 | — | — | Aberto |


## Rodada 4 — Leitor EPUB, importação, capas, desempenho e arquitetura Flutter

**Data:** 2026-12-19  
**Branch:** `V3.2`  
**SHA de entrada da rodada:** `99f1ccf097930c4f11147fd19004337fb21db09c`  
**Tipo de auditoria:** inspeção estática do código, testes versionados, documentação técnica e estado da CI. Não foram executados testes Flutter localmente, builds locais, profiling em aparelho físico ou homologação manual Android/Web. Nenhum código funcional foi alterado.

### AUD-015 — Limite de 10 EPUBs aplicado à biblioteca inteira, não ao lote de importação

- **Prioridade:** P1
- **Status:** Confirmado no código
- **Área:** EPUB / importação e regra de produto
- **Evidência:**
  - `apps/client/lib/features/epub/data/epub_import_queue.dart` declara `maxBooks = 10`.
  - `apps/client/lib/features/epub/controllers/epub_library_operations_controller.dart`, em `importBatch`, compara a quantidade total de EPUBs já existentes na biblioteca com `maxBooks` antes de cada arquivo.
  - `apps/client/lib/features/epub/data/epub_import_queue.dart`, em `importQueuedFile`, repete a mesma verificação contra a quantidade total de registros.
  - `stageFile` valida tamanho e bytes pendentes, mas não valida o número de arquivos do lote.
- **Cenário de falha:** uma biblioteca que já contém 8 EPUBs só aceita mais 2, mesmo que o usuário selecione um lote de 10 ou queira importar os restantes em operações posteriores. Ao chegar a 10 livros, novas importações ficam permanentemente bloqueadas até remover um livro.
- **Impacto:** a implementação transforma um limite de lote/importação em limite permanente de capacidade da biblioteca. O comportamento contraria o requisito registrado de limitar cada importação a 10 EPUBs, sem impor teto de 10 livros armazenados.
- **Correção proposta:** separar explicitamente `maxBatchSize = 10` de qualquer eventual quota de armazenamento. Validar a quantidade selecionada antes de preparar os arquivos; permitir biblioteca com mais de 10 livros ao longo de múltiplos lotes. Se houver uma quota total por produto/plano, defini-la separadamente e documentá-la.
- **Teste exigido:** biblioteca com 0, 8, 10 e mais de 10 EPUBs; lotes de 1, 10 e 11 arquivos; múltiplos lotes sequenciais; duplicatas; retomada de fila; garantir que 11º arquivo do mesmo lote seja recusado claramente, mas um novo lote posterior possa aumentar a biblioteca acima de 10.

### AUD-016 — Leitor clássico não alimenta o paginômetro

- **Prioridade:** P2
- **Status:** Confirmado no código e na documentação técnica
- **Área:** EPUB / consistência entre engines e métricas de leitura
- **Evidência:**
  - `apps/client/lib/features/epub/pages/epub_reader_page.dart` cria `EpubReaderReadingActivityCoordinator` com progresso da engine, atualização da sessão e `savePosition`; não conecta `EpubMeter` nem registra intervalos lidos.
  - O registro de intervalos está no caminho Foliate: `apps/client/lib/features/epub/engine/foliate_page.dart` recebe eventos de visibilidade e encaminha para `FoliateMeterSession`.
  - `docs/performance/CLIENT_PERFORMANCE_AUDIT.md` declara que a contagem não é realizada no leitor clássico.
- **Cenário de falha:** o usuário abre um livro no leitor clássico — por escolha, fallback ou indisponibilidade do Foliate — e continua lendo normalmente. A posição pode ser salva, mas as páginas/intervalos efetivamente lidos não entram no paginômetro.
- **Impacto:** o histórico de leitura depende da engine utilizada. Uma mesma pessoa pode avançar no livro sem que o paginômetro contabilize a leitura, produzindo totais incompletos e experiência inconsistente.
- **Correção proposta:** decidir se o paginômetro é requisito de domínio para qualquer engine. Se sim, extrair um contrato de registro de leitura independente da engine e adaptar os eventos disponíveis no leitor clássico, preservando a distinção entre posição/página EPUB e conteúdo efetivamente lido. Se a limitação for intencional, apresentar aviso explícito ao entrar no modo clássico.
- **Teste exigido:** ler no Foliate, alternar para o clássico/fallback, avançar, revisitar e sincronizar; confirmar contagem coerente, sem duplicações, por hash e seção. Não converter páginas de capítulo em páginas físicas sem regra validada.

### AUD-017 — Falha ao aplicar preferências visuais é engolida e pode deixar estado persistido diferente da renderização

- **Prioridade:** P2
- **Status:** Confirmado no fluxo; impacto visual requer teste de integração
- **Área:** EPUB / preferências e engine
- **Evidência:** `apps/client/lib/features/epub/controllers/reader/epub_reader_display_controller.dart` chama `applyDisplaySettings` sem aguardar em `previewPreferences`; `updatePreferences` persiste o valor depois da prévia. A aplicação à engine captura exceções e apenas executa `debugPrint`, sem propagar falha, retornar resultado ou sinalizar erro à interface.
- **Cenário de falha:** o usuário altera fonte, tamanho ou tema; a engine falha ao aplicar a mudança. A preferência é persistida e a interface pode indicar o novo valor, embora o documento continue com a aparência anterior.
- **Impacto:** divergência entre configuração salva e renderização efetiva, sem indicação recuperável para o usuário. Uma reabertura pode repetir a falha silenciosamente.
- **Correção proposta:** expor resultado da aplicação, distinguir falha de persistência de falha de renderização e manter estado pendente/retry quando apropriado. Não bloquear o gesto do slider; preservar a coalescência atual de atualizações e persistir somente o valor final confirmado.
- **Teste exigido:** engine fake que falha em `setFontSize` e `updateTheme`; verificar feedback, valor salvo, retry, fechamento do painel durante atualização e sequência rápida de previews sem aplicação fora de ordem.

### AUD-018 — Documento de auditoria EPUB está desatualizado em relação à V3.2

- **Prioridade:** P2
- **Status:** Confirmado por comparação documental
- **Área:** Documentação / governança arquitetural
- **Evidência:** `docs/architecture/EPUB_READER_DEEP_AUDIT.md` identifica a branch auditada como `v3` e descreve `EpubReaderPage` com 1.004 linhas. Na V3.2, `apps/client/lib/features/epub/pages/epub_reader_page.dart` possui 489 linhas e delega composição de sessão a `EpubClassicReaderSession`; o controller visual atual também já contém `previewPreferences` e coalescência de chamadas em `applyDisplaySettings`.
- **Cenário de falha:** uma pessoa usa o documento antigo como retrato da arquitetura atual e prioriza refatorações já realizadas ou considera pendentes comportamentos que mudaram.
- **Impacto:** decisões de engenharia e critérios de aceite baseados em evidência obsoleta; risco de retrabalho e de auditoria inconsistente.
- **Correção proposta:** atualizar o documento com branch/SHA, data, caminhos atuais e estado de cada achado; marcar explicitamente itens resolvidos, ainda válidos ou não revalidados. Não apagar o histórico da auditoria antiga.
- **Teste exigido:** revisar cada achado do documento contra o código da V3.2; anexar evidência atual e executar os testes relevantes antes de marcar qualquer item como corrigido.

## Observações técnicas da Rodada 4

- **Arquitetura positiva:** a Page clássica atual está abaixo do teto de 500 linhas (489), e a composição de controllers foi movida para `EpubClassicReaderSession`. A estrutura de compatibilidade `presentation/pages` e `presentation/controller` contém arquivos exportadores, não cópias integrais das implementações; não deve ser tratada automaticamente como duplicação funcional.
- **Importação:** a fila processa os arquivos sequencialmente, limita cada EPUB a 25 MiB e a fila temporária a 100 MiB, valida o pacote ZIP/OPF, limita entradas e tamanho descompactado, calcula SHA-256 e evita duplicatas. O defeito registrado em AUD-015 é a semântica da quota de 10 livros, não a ausência de validação do arquivo.
- **Capas:** as fontes externas verificam ISBN retornado, restringem hosts/redirects, limitam resposta a 2 MiB, validam dimensões/formato e usam cache persistente. A resolução por metadados confere título e, quando fornecido, autor. Ainda não foi possível homologar a taxa real de sucesso das capas em corpus de edições brasileiras nem medir latência por provedor; não afirmar que o problema de capas está definitivamente resolvido.
- **Engine e memória:** o caminho Foliate Android pode ler o EPUB por intervalos de até 128 KiB após verificar o SHA-256 do arquivo; Web e leitor clássico mantêm o documento em bytes na memória. A inspeção estática não mede pico de RSS, tempo de verificação ou tempo até primeira página.
- **Segurança do host Foliate:** no Android, o WebView desabilita acesso a arquivos/conteúdo e bloqueia cargas de rede; a ponte aceita apenas operações de leitura por intervalo limitado e eventos tipados. Na Web, o iframe usa sandbox e valida origem/janela das mensagens. Isso é um controle positivo, mas não substitui testes com EPUBs hostis e corpus real.
- **Cobertura:** existem testes específicos de startup clássico, fila persistente, engine, meter, navegação, controles, lifecycle, temas, importação e cache de capas. O teste de fila que prepara 40 registros é um teste de persistência/deduplicação construído diretamente no Hive; não prova que a interface permita importar 40 em um lote nem valida a quota de produto de 10.
- **Desempenho:** há instrumentação opcional de frames/RSS e benchmarks locais de lógica, mas não foi apresentada nesta rodada evidência de profiling em aparelho Android físico ou navegador de produção. Os alvos de p50/p95 e tempo de quadro continuam pendentes de homologação real.

## Situação de CI observada na entrada da Rodada 4

**Run:** [CI 50466742761](https://github.com/PatryckDiasDelfes/meu_acervo-2.0/actions/runs/50466742761) — commit `99f1ccf097930c4f11147fd19004337fb21db09c`.

| Job/etapa | Resultado |
|---|---|
| API lint, typecheck, testes, OpenAPI e npm audit | Passou |
| Fluxo catálogo/acervo | Passou |
| Verificação arquitetural | Passou |
| Verificação de segredos | Passou |
| Flutter format | Falhou |
| Flutter analyze, testes e builds Android/Web | Não executados (etapas posteriores ignoradas) |
| Supabase start | Falhou |
| Supabase db lint e testes SQL | Não executados |

A falha de formatação e a inicialização do Supabase mantêm os bloqueios já registrados em AUD-004/AUD-001. O sucesso do deploy/status Vercel não comprova os builds Flutter nem a validação do banco.

## Situação acumulada após a Rodada 4

| ID | Prioridade | Área | Status |
|---|---|---|---|
| AUD-001 | P0 | Migration Supabase | Confirmado — bloqueador |
| AUD-002 | P0 | Cursor de sincronização EPUB | Corrigido; smoke concorrente real e retry após cursor passaram |
| AUD-003 | P1 | Contagem do paginômetro | Comportamento identificado |
| AUD-004 | P1 | CI Flutter | Confirmado — validação incompleta |
| AUD-005 | P1 | Testes SQL | Confirmado — cobertura insuficiente |
| AUD-006 | P1 | Bootstrap proprietário | Pendente de execução integrada |
| AUD-007 | P1 | Segurança administrativa | Parcialmente verificado |
| AUD-008 | P1 | Recuperação Hive/cofre | Fluxo incompleto identificado |
| AUD-009 | P1 | Snapshot remoto vazio | Risco condicionado à regra da API |
| AUD-010 | P2 | Download paginado temporário | Re-download possível |
| AUD-011 | P2 | Diagnóstico de falha local | Falha de observabilidade |
| AUD-012 | P1 | JWKS / autenticação | Risco de falso 401 em indisponibilidade |
| AUD-013 | P2 | Exportação ZIP | Transação longa confirmada |
| AUD-014 | P2 | Exportação de capas | Limites globais não identificados |
| AUD-015 | P1 | Quota de importação EPUB | Limite de lote aplicado como teto da biblioteca |
| AUD-016 | P2 | Paginômetro no leitor clássico | Não contabiliza leitura nesse motor |
| AUD-017 | P2 | Aplicação de preferências EPUB | Falha da engine não chega à interface |
| AUD-018 | P2 | Documentação da auditoria EPUB | Retrato arquitetural desatualizado |

### Registro de correções

| ID | Correção | Commit | Teste de regressão | Estado |
|---|---|---|---|---|
| — | Nenhuma correção funcional aplicada nas Rodadas 1, 2, 3 e 4 | — | — | Aberto |


## Rodada 5 — Arquitetura Flutter, fronteiras de camadas e guardrails

**Data:** 2026-12-19  
**Branch:** `V3.2`  
**SHA de entrada da rodada:** `1b38a386cbb34f3b1f27eb17e8f7d95538be1e5c`  
**Tipo de auditoria:** inspeção estática de imports, responsabilidades, interfaces, testes do verificador arquitetural e CI. Não foram executados testes Flutter locais nem builds nesta rodada. Nenhum código funcional foi alterado.

### AUD-019 — WorkspacePage depende diretamente de Data Sources, armazenamento offline e API

- **Prioridade:** P1
- **Status:** Confirmado no código
- **Área:** Flutter / Presentation → Data e infraestrutura
- **Evidência:**
  - `apps/client/lib/features/collection/presentation/pages/workspace_page.dart` (484 linhas) importa diretamente `../../data/offline_library.dart`, `../../data/datasources/workspace_catalog_data_source.dart`, `core/network/acervo_api.dart` e `features/catalog/data/external_edition.dart`.
  - A Page obtém `OfflineLibrary` do Provider, instancia `WorkspaceCatalogDataSource(api)` em `_lookupExternal` e coordena chamadas externas e fluxo de cadastro.
  - O arquivo também importa diretamente outra Page (`contributions/presentation/pages/contribution_page.dart`), criando acoplamento entre telas.
- **Cenário de manutenção:** alteração do mecanismo de armazenamento offline, do transporte HTTP ou da origem de catálogo exige modificar ou compreender a Page. Testes da tela precisam conhecer implementações concretas e detalhes de infraestrutura.
- **Impacto:** a camada Presentation não está isolada. A Page atua parcialmente como composition root/orquestrador de infraestrutura, elevando custo de manutenção e risco de regressões durante refactors de Data.
- **Correção proposta:** mover a coordenação de casos de uso para controller/application service; injetar interfaces de catálogo e armazenamento; manter a Page limitada a ciclo de vida, estado de apresentação e encaminhamento de ações. Substituir navegação por importação direta de outra Page por rota nomeada ou abstração de navegação.
- **Teste exigido:** testes de widget com fakes das interfaces, sem instanciar `AcervoApi`, `OfflineLibrary` ou Data Sources concretos; teste de navegação entre Workspace e Contribuições; preservar cenários offline, login/logout e sincronização.

### AUD-020 — RegistrationController mistura Presentation, Data e transporte HTTP

- **Prioridade:** P1
- **Status:** Confirmado no código
- **Área:** Flutter / Controllers e aplicação
- **Evidência:** `apps/client/lib/features/collection/presentation/controllers/registration_controller.dart` importa diretamente `catalog/data/book_lookup.dart`, `catalog/data/external_edition.dart` e `core/network/acervo_api.dart`. O controller chama `ExternalEdition.lookup(api, isbn)` e executa `store.request(.../shelves)` para obter estantes.
- **Cenário de manutenção:** a troca de provedor ISBN, protocolo da API ou implementação de armazenamento exige alteração no controller de apresentação; testes unitários precisam lidar com classes concretas em vez de contratos.
- **Impacto:** regras de coordenação e acesso a dados estão acopladas à infraestrutura. A classe não é um controller de apresentação puro nem um caso de uso independente.
- **Correção proposta:** definir contratos de consulta ISBN e consulta de estantes em Domain/Application; implementar adaptadores em Data; injetar esses contratos no controller. Avaliar mover o fluxo de registro em lote para um caso de uso que emita resultados tipados e trate cancelamento.
- **Teste exigido:** unit tests com fakes para consulta ISBN, estantes e repositório; testar API indisponível, ISBN duplicado, troca de acervo durante o lote, cancelamento e falha parcial sem depender de HTTP real.

### AUD-021 — Guardrail arquitetural não bloqueia violações de camadas e não verifica imports Data em Pages

- **Prioridade:** P1
- **Status:** Confirmado no verificador e em seus testes
- **Área:** CI / governança arquitetural
- **Evidência:**
  - `tooling/dev/check_architecture.py` verifica imports de infraestrutura em Pages e dependências indevidas originadas em Domain, mas não verifica a regra geral de que Pages/Presentation não devem importar `features/*/data`.
  - Os achados de dependência são adicionados a `warnings`; `inspect` retorna erros somente para tamanho de Page acima do baseline e exceções obsoletas; `main` termina com `return bool(errors)`.
  - `tooling/dev/test_check_architecture.py::test_reports_dependencies_for_review` espera explicitamente que um import Domain → Data produza warning, não erro.
  - Consequentemente, imports diretos de Data em `WorkspacePage` não são reportados pela regra de Page e, mesmo as violações que geram warning, não fazem o job falhar.
- **Cenário de falha:** um PR introduz novas dependências Presentation → Data ou Domain → Data; o job de arquitetura permanece verde desde que não ultrapasse o limite de linhas.
- **Impacto:** a CI oferece visibilidade parcial, mas não protege efetivamente as fronteiras arquiteturais. A organização de pastas pode aparentar conformidade enquanto o grafo de dependências degrada.
- **Correção proposta:** definir matriz explícita de dependências permitidas entre camadas; validar imports relativos e package imports após normalização de caminhos; transformar violações proibidas em erros; manter exceções temporárias com justificativa, responsável e prazo; adicionar teste de regressão que falhe para Page → Data, Controller → Data não autorizado e Domain → Presentation/Data.
- **Teste exigido:** fixtures positivas e negativas para imports relativos, absolutos e exports; executar o checker em modo normal e strict; comprovar que o job CI falha diante de cada violação proibida e continua aceitando adaptadores Data → Domain.

## Observações técnicas da Rodada 5

- **Separação Domain/Data positiva:** as interfaces `LibraryRepository`, `CoverRepository`, `CatalogCoverRepository`, `AdminRepository`, `WorkspaceSyncStore` e `WorkspaceLifecycleStore` não importam Flutter, HTTP, Supabase ou implementações de Data nos arquivos inspecionados. São bons contratos para ampliar a inversão de dependência.
- **Controllers parcialmente bem isolados:** `LibraryController` depende de `LibraryRepository` e entidades Domain, sem importar Data ou rede diretamente. Esse padrão deve ser adotado nos fluxos de registro e Workspace.
- **Tamanho de Page:** `WorkspacePage` tem 484 linhas e `EpubReaderPage` 489 linhas; ambas estão abaixo do limite rígido de 500, mas próximas o suficiente para exigir cautela. O limite de linhas não mede complexidade, dependências nem quantidade de responsabilidades.
- **Verificador atual:** a regra de camadas ausentes e o teto de linhas ajudam a detectar sinais estruturais, mas não substituem análise de dependências por camada, composição de dependências, ciclos entre features e testes de arquitetura.
- **Cobertura de testes:** os testes unitários do checker validam tamanho e geração de avisos, mas não validam enforcement de fronteiras. A CI mais recente não executou a bateria Flutter devido à falha anterior de formatação.
- **Escopo não validado:** não foi feita análise completa de ciclos de import em todos os 420 arquivos Dart, nem análise dinâmica de DI em runtime. As conclusões acima se limitam às dependências comprovadas nos arquivos citados e ao comportamento do verificador.

## Situação da CI observada na entrada da Rodada 5

**Run:** [CI 50467490570](https://github.com/PatryckDiasDelfes/meu_acervo-2.0/actions/runs/50467490570) — commit `1b38a386cbb34f3b1f27eb17e8f7d95538be1e5c`.

| Job/etapa | Resultado |
|---|---|
| API | Passou |
| Fluxo catálogo/acervo | Passou |
| Verificação arquitetural atual | Passou, mas não detecta/enforce as violações AUD-019 a AUD-021 |
| Verificação de segredos | Passou |
| Flutter format | Falhou |
| Flutter analyze, testes e builds Android/Web | Não executados (etapas posteriores ignoradas) |
| Supabase start | Falhou |
| Supabase db lint e testes SQL | Não executados |

O job de arquitetura verde não invalida os achados desta rodada: a implementação atual do checker não trata os imports Presentation → Data identificados como erro. A CI não fornece aprovação Flutter ou Supabase.

## Situação acumulada após a Rodada 5

| ID | Prioridade | Área | Status |
|---|---|---|---|
| AUD-001 | P0 | Migration Supabase | Confirmado — bloqueador |
| AUD-002 | P0 | Cursor de sincronização EPUB | Corrigido; smoke concorrente real e retry após cursor passaram |
| AUD-003 | P1 | Contagem do paginômetro | Comportamento identificado |
| AUD-004 | P1 | CI Flutter | Confirmado — validação incompleta |
| AUD-005 | P1 | Testes SQL | Confirmado — cobertura insuficiente |
| AUD-006 | P1 | Bootstrap proprietário | Pendente de execução integrada |
| AUD-007 | P1 | Segurança administrativa | Parcialmente verificado |
| AUD-008 | P1 | Recuperação Hive/cofre | Fluxo incompleto identificado |
| AUD-009 | P1 | Snapshot remoto vazio | Risco condicionado à regra da API |
| AUD-010 | P2 | Download paginado temporário | Re-download possível |
| AUD-011 | P2 | Diagnóstico de falha local | Falha de observabilidade |
| AUD-012 | P1 | JWKS / autenticação | Risco de falso 401 em indisponibilidade |
| AUD-013 | P2 | Exportação ZIP | Transação longa confirmada |
| AUD-014 | P2 | Exportação de capas | Limites globais não identificados |
| AUD-015 | P1 | Quota de importação EPUB | Limite de lote aplicado como teto da biblioteca |
| AUD-016 | P2 | Paginômetro no leitor clássico | Não contabiliza leitura nesse motor |
| AUD-017 | P2 | Aplicação de preferências EPUB | Falha da engine não chega à interface |
| AUD-018 | P2 | Documentação da auditoria EPUB | Retrato arquitetural desatualizado |
| AUD-019 | P1 | WorkspacePage / Data | Acoplamento direto Presentation → Data e API |
| AUD-020 | P1 | RegistrationController | Controller acoplado a Data e transporte |
| AUD-021 | P1 | Guardrail arquitetural | Violações não bloqueiam a CI |

### Registro de correções

| ID | Correção | Commit | Teste de regressão | Estado |
|---|---|---|---|---|
| — | Nenhuma correção funcional aplicada nas Rodadas 1, 2, 3, 4 e 5 | — | — | Aberto |


## Rodada 6 — Segurança e integridade do banco Supabase

**Data:** 2026-12-19  
**Branch:** `V3.2`  
**SHA de entrada da rodada:** `368dc34ed878ecc04a15258bc4185a5fbd4a6cae`  
**Escopo:** inspeção estática das 36 migrations SQL, configuração Supabase, políticas RLS, grants/revokes, funções e triggers `SECURITY DEFINER`, bootstrap e funções administrativas, isolamento entre contas, testes SQL e execução CI. Nenhuma migration foi aplicada; nenhum dado ou privilégio de produção foi consultado ou alterado.

### AUD-022 — Bootstrap inicial pode promover proprietário sem confirmação de e-mail

- **Prioridade:** P0
- **Status:** Risco crítico confirmado no SQL; impacto condicionado ao estado da conta na aplicação da migration.
- **Área:** Supabase Auth / RBAC / bootstrap do proprietário
- **Evidência:**
  - Em `supabase/migrations/20261218172908_admin_roles_and_catalog_health.sql`, a promoção inicial faz `UPDATE system.account_roles ... is_owner = true` para qualquer linha de `auth.users` cujo e-mail corresponda a `delfesne@gmail.com`. A condição não verifica `email_confirmed_at IS NOT NULL`.
  - A mesma migration grava `meu_acervo_admin = true` no `raw_app_meta_data` para o mesmo e-mail, também sem condicionar à confirmação.
  - A migration posterior `20261218201401_verified_owner_bootstrap.sql` altera o gatilho e o backfill para exigir `email_confirmed_at IS NOT NULL`, mas não contém uma reversão explícita de `is_owner=true`/papel admin previamente concedido a uma conta não confirmada.
  - `supabase/tests/admin_roles.test.sql` cria uma conta de teste e promove-a diretamente por SQL (`UPDATE system.account_roles`); não testa o fluxo real de bootstrap com e-mail não confirmado, confirmação posterior ou tentativa de registrar o e-mail proprietário.
- **Cenário de risco:** se a conta com esse endereço estiver não confirmada quando a migration inicial for aplicada, ela pode receber o papel de proprietário antes da verificação. A migration corretiva posterior não remove automaticamente essa promoção.
- **Impacto:** possível concessão indevida do privilégio máximo, inclusive capacidade de conceder e revogar outros administradores. A inspeção do repositório não revela o valor real de `email_confirmed_at` da conta hospedada; portanto, não é possível afirmar que a condição ocorreu.
- **Correção proposta:** condicionar toda promoção inicial à confirmação do e-mail; adicionar uma reconciliação explícita e segura para estado não confirmado; impedir que metadata isolada seja fonte de autorização; preservar o proprietário somente após confirmação comprovada. Verificar o estado atual da conta com consulta somente leitura e revisar o histórico de aplicação das migrations antes de qualquer alteração.
- **Testes exigidos:** usuário proprietário não confirmado não recebe admin/owner; após confirmação recebe exatamente uma promoção; e-mail não correspondente nunca recebe owner; execução repetida é idempotente; owner confirmado não pode ser rebaixado; conta anteriormente promovida sem confirmação é detectada e reconciliada sem remover um owner legítimo.
- **Ação imediata recomendada:** não considerar o RBAC aprovado até confirmar, no banco hospedado, que a conta proprietária está confirmada e que o papel/metadata correspondem ao estado esperado. Nenhuma consulta ao banco hospedado foi feita nesta auditoria.

### AUD-023 — Função de geração de notificações de atraso está liberada ao papel compartilhado da API

- **Prioridade:** P2
- **Status:** Confirmado no SQL; não foi identificado endpoint HTTP público que invoque diretamente a função.
- **Área:** Least privilege / funções `SECURITY DEFINER` / notificações
- **Evidência:**
  - `supabase/migrations/20261127001200_loan_deadlines_and_mascot_rewards.sql` define `notifications.enqueue_overdue_loan_events(integer)` como `SECURITY DEFINER`, com `search_path = ''`.
  - A função percorre empréstimos vencidos de todas as contas, bloqueia linhas e cria eventos de notificação para os mutuários. O parâmetro `delay_hours` aceita valores de 1 a 8760.
  - A migration revoga execução de `PUBLIC`, mas concede `EXECUTE` a `meu_acervo_api`, papel compartilhado por operações comuns da API.
  - O agendamento em `20261213003200_loan_reminders_cron.sql` chama a função pelo job do pg_cron com 24 horas.
  - O teste `supabase/tests/loan_reminders_cron.test.sql` verifica o job e executa a função no contexto de migração, mas não verifica que o papel da API não pode executá-la.
- **Impacto:** o privilégio concedido é mais amplo que a necessidade aparente do worker. Uma chamada executada sob o papel compartilhado pode disparar o processamento global com um intervalo diferente do padrão. Não foi encontrada rota HTTP genérica de SQL nem evidência de exploração direta por usuário comum.
- **Correção proposta:** remover `EXECUTE` do papel geral da API e conceder somente ao papel/identidade de execução do cron ou a um worker dedicado. Se a arquitetura do Supabase exigir outro executor, documentar e restringir essa identidade.
- **Teste exigido:** `meu_acervo_api` não executa a função; o executor do cron executa; a execução continua idempotente e mantém o intervalo de 24 horas previsto.

### AUD-024 — Testes SQL não verificam sistematicamente RLS e privilégios de todas as tabelas

- **Prioridade:** P1
- **Status:** Lacuna de cobertura confirmada
- **Área:** CI / RLS / isolamento entre contas
- **Evidência:**
  - A suíte contém testes para RBAC, schemas, EPUB meter, lembretes, destaques/importação e funções transacionais.
  - Há verificações de RLS e isolamento de duas contas em tabelas específicas, como `social.featured_works`, `collection.imported_copy_payloads` e alguns dados privados usados no teste transacional.
  - Não há teste de inventário que percorra todas as tabelas de aplicação e valide sistematicamente `relrowsecurity`, políticas aplicáveis, grants/revokes e permissões efetivas para `anon`, `authenticated`, `meu_acervo_api` e `service_role`.
  - Também não há matriz completa de privilégios de execução para todas as funções `SECURITY DEFINER`, nem testes negativos de leitura/escrita cruzada para cada domínio.
- **Impacto:** uma tabela ou função nova pode ser introduzida sem política ou privilégio correto e a CI continuar sem detectar a regressão, desde que os poucos testes específicos permaneçam verdes.
- **Correção proposta:** adicionar testes de inventário baseados em catálogos PostgreSQL (`pg_class`, `pg_policies`, `information_schema.role_table_grants`, `information_schema.routine_privileges` e `pg_proc.prosecdef`). Manter allowlist explícita para tabelas internas sem política de usuário, sempre acompanhada de ausência de grants diretos.
- **Testes exigidos:** falhar quando tabela de aplicação exposta não tiver RLS; falhar quando papel não autorizado tiver grant; verificar políticas e operações CRUD por duas contas; verificar que funções privilegiadas só podem ser executadas pelos papéis previstos; executar tudo em banco descartável após migrations completas.

### AUD-025 — Tabela de marcadores de revogação não possui RLS

- **Prioridade:** P2
- **Status:** Confirmado no SQL; sem evidência de acesso direto por papéis da aplicação.
- **Área:** RLS / dados internos de segurança
- **Evidência:**
  - `supabase/migrations/20261127001400_privacy_reading_premium.sql` cria `system.revoked_accounts`.
  - Não há `ALTER TABLE system.revoked_accounts ENABLE ROW LEVEL SECURITY` nem política RLS para essa tabela nas migrations inspecionadas.
  - A tabela não recebe grants diretos para `meu_acervo_api`, `anon` ou `authenticated`; o acesso esperado ocorre pelas funções `SECURITY DEFINER` `system.current_account_revoked()` e `system.erase_current_account()`.
- **Impacto:** atualmente a ausência de RLS é mitigada pela ausência de grants diretos e pelo schema interno não exposto no `supabase/config.toml`. Ainda assim, falta uma camada de defesa em profundidade para um registro que participa da revogação de sessões após exclusão de conta.
- **Correção proposta:** habilitar RLS sem criar políticas para usuários comuns, mantendo o acesso somente pelas funções privilegiadas necessárias. Confirmar o owner das funções e testar a execução após a alteração.
- **Teste exigido:** nenhum papel de cliente/API lê ou altera a tabela diretamente; a função de verificação continua consultando o marcador; a exclusão continua registrando o marcador na mesma transação.

## Observações técnicas da Rodada 6

- **Padrão positivo de isolamento:** o papel `meu_acervo_api` é criado como `NOLOGIN NOBYPASSRLS`. A API executa `SET LOCAL ROLE meu_acervo_api`, define `meu_acervo.account_id` com `set_config(..., true)` dentro da transação e obtém o identificador da conta do `sub` do JWT validado. O contexto é transacional, reduzindo risco de vazamento entre conexões reutilizadas.
- **RLS por conta:** as migrations inspecionadas habilitam RLS nas tabelas de acervo, leitura, empréstimos, social, notificações, dados pessoais e premium. A maioria das políticas compara `owner_id` com o contexto da transação; relações compostas também protegem a associação entre acervo, registro e exemplar.
- **Schemas expostos:** `supabase/config.toml` expõe `public` e `graphql_public`; os schemas `catalog`, `collection`, `reading`, `social`, `loans`, `gamification`, `notifications` e `system` não estão listados como schemas da API Supabase. Isso reduz a superfície PostgREST direta, mas não substitui grants/RLS no banco.
- **RBAC:** `system.account_roles` tem RLS habilitado e não concede acesso direto ao papel de API. As funções administrativas consultam o papel no banco; `admin_set_account_role` exige `system.is_admin_owner()`, protege o owner contra rebaixamento e registra a operação. O backend também verifica a condição de owner antes de conceder/revogar. O risco AUD-022, entretanto, afeta a segurança do bootstrap inicial.
- **Funções privilegiadas:** as funções `SECURITY DEFINER` inspecionadas usam `SET search_path = ''` e, em geral, revogam execução de `PUBLIC`. Foram encontrados grants explícitos para o papel de API em funções de uso da aplicação; AUD-023 destaca uma função de worker cujo grant aparenta ser excessivo.
- **RLS não é FORCE RLS:** as migrations inspecionadas habilitam RLS, mas não estabelecem `FORCE ROW LEVEL SECURITY` nas tabelas. O papel da aplicação tem `NOBYPASSRLS` e não deve ser owner das tabelas; ainda assim, owners de tabela e papéis com bypass mantêm comportamento privilegiado. A configuração real de owners e memberships do banco hospedado não foi consultada.
- **Tabelas internas sem política:** `system.account_roles`, `system.audit_logs` e `system.catalog_source_metrics` têm RLS habilitado sem política geral de usuário, com acesso pretendido por funções privilegiadas ou papéis internos. `system.revoked_accounts` é a exceção sem RLS registrada em AUD-025; não foram identificados grants diretos para os papéis da aplicação.
- **EPUB:** `public.epub_reading_positions` e `public.epub_meter_events` usam políticas vinculadas a `auth.uid()` para o papel `authenticated`. A primeira migration do meter define RPC `SECURITY DEFINER` com validação de proprietário; a migration seguinte tenta recriar a tabela já existente, bloqueando a cadeia antes da substituição da função. Não se deve considerar a versão final da RPC implantada sem execução completa e verificação do banco.
- **Configuração local:** `supabase/config.toml` declara signup habilitado e confirmação de e-mail desabilitada no ambiente configurado. Isso é configuração versionada do ambiente local; não prova as configurações do projeto hospedado. Reforça a necessidade de não depender de confirmação implícita no bootstrap de privilégios.
- **Limite desta auditoria:** não houve conexão ao banco hospedado, leitura de dados de usuários, inspeção de grants efetivos em runtime, verificação de owner real das tabelas/funções, execução de SQL tests, db lint ou aplicação de migrations. As conclusões são de inspeção estática e CI.

## CI observada na entrada da Rodada 6

**Run:** [CI 50468628062](https://github.com/PatryckDiasDelfes/meu_acervo-2.0/actions/runs/50468628062) — commit `368dc34ed878ecc04a15258bc4185a5fbd4a6cae`.

| Job/etapa | Resultado |
|---|---|
| API lint, typecheck, testes, OpenAPI e npm audit | Passou |
| Fluxo catálogo/acervo | Passou |
| Verificação arquitetural | Passou |
| Verificação de segredos | Passou |
| Supabase start | Falhou |
| Supabase db lint | Não executado |
| Preparação de troca de papel e testes SQL | Não executados |
| Flutter format | Falhou |
| Flutter analyze, testes e builds Android/Web | Não executados |

A falha de inicialização do Supabase impediu validar a cadeia completa de migrations e executar os testes SQL. A confirmação estática do conflito AUD-001 permanece válida; a CI desta rodada não produziu uma nova execução SQL que permita medir outros erros de runtime.

## Situação acumulada após a Rodada 6

**Correção da contagem anterior:** a tabela da Rodada 5 continha 21 achados, mas a contagem textual estava incorreta. A contagem correta antes desta rodada era 2 P0, 12 P1 e 7 P2.

| ID | Prioridade | Área | Status |
|---|---|---|---|
| AUD-001 | P0 | Migration Supabase | Confirmado — bloqueador |
| AUD-002 | P0 | Cursor de sincronização EPUB | Corrigido; smoke concorrente real e retry após cursor passaram |
| AUD-003 | P1 | Contagem do paginômetro | Comportamento identificado |
| AUD-004 | P1 | CI Flutter | Confirmado — validação incompleta |
| AUD-005 | P1 | Testes SQL | Confirmado — cobertura insuficiente |
| AUD-006 | P1 | Bootstrap proprietário | Pendente de execução integrada |
| AUD-007 | P1 | Segurança administrativa | Parcialmente verificado |
| AUD-008 | P1 | Recuperação Hive/cofre | Fluxo incompleto identificado |
| AUD-009 | P1 | Snapshot remoto vazio | Risco condicionado à regra da API |
| AUD-010 | P2 | Download paginado temporário | Re-download possível |
| AUD-011 | P2 | Diagnóstico de falha local | Falha de observabilidade |
| AUD-012 | P1 | JWKS / autenticação | Risco de falso 401 em indisponibilidade |
| AUD-013 | P2 | Exportação ZIP | Transação longa confirmada |
| AUD-014 | P2 | Exportação de capas | Limites globais não identificados |
| AUD-015 | P1 | Quota de importação EPUB | Limite de lote aplicado como teto da biblioteca |
| AUD-016 | P2 | Paginômetro no leitor clássico | Não contabiliza leitura nesse motor |
| AUD-017 | P2 | Aplicação de preferências EPUB | Falha da engine não chega à interface |
| AUD-018 | P2 | Documentação da auditoria EPUB | Retrato arquitetural desatualizado |
| AUD-019 | P1 | WorkspacePage / Data | Acoplamento direto Presentation → Data e API |
| AUD-020 | P1 | RegistrationController | Controller acoplado a Data e transporte |
| AUD-021 | P1 | Guardrail arquitetural | Violações não bloqueiam a CI |
| AUD-022 | P0 | Bootstrap do proprietário | Promoção inicial não exige e-mail confirmado |
| AUD-023 | P2 | Função de notificações de atraso | EXECUTE excessivo para papel compartilhado da API |
| AUD-024 | P1 | Testes de segurança SQL | Ausência de matriz sistemática RLS/grants/funções |
| AUD-025 | P2 | Marcadores de revogação | Tabela interna sem RLS, embora sem grants diretos |

**Total após a Rodada 6: 25 achados — 3 P0, 13 P1 e 9 P2.**

### Registro de correções

| ID | Correção | Commit | Teste de regressão | Estado |
|---|---|---|---|---|
| — | Nenhuma correção funcional aplicada nas Rodadas 1 a 6 | — | — | Aberto |


## Execução de correções e verificação no Supabase — 2026-12-19

**Branch de trabalho:** `fix/security-integrity-v3.2`  
**Base:** `V3.2` no commit `10fa920ede99978c786fe287c9d3547085c3ed19`  
**Projeto Supabase conectado:** `meu_acervo` — projeto ativo e saudável, PostgreSQL 17.12.  
**Modo de execução:** consultas somente leitura no banco hospedado; alterações preparadas exclusivamente na branch GitHub. Nenhuma migration foi aplicada ao projeto hospedado.

### Verificações reais no banco hospedado

1. **Conta proprietária:** consulta somente leitura confirmou que `delfesne@gmail.com` possui e-mail confirmado, `system.account_roles.role = 'admin'`, `is_owner = true` e `raw_app_meta_data.meu_acervo_admin = true`. O privilégio atual está coerente. Nenhuma alteração de usuário ou privilégio foi executada.
2. **Histórico de migrations:** o banco hospedado registra 37 migrations e termina em `20261218172908`. A branch contém 40 migrations. Não constam no histórico hospedado:
   - `20261218000000_epub_meter_events`
   - `20261218201400_epub_meter_sync`
   - `20261218201401_verified_owner_bootstrap`
   A tabela `public.epub_meter_events` não aparece no inventário real do banco. Isso confirma que o schema de sincronização do paginômetro ainda não foi aplicado no projeto conectado.
3. **RLS:** as tabelas dos schemas de aplicação `catalog`, `collection`, `reading`, `social`, `loans`, `gamification`, `notifications` e `system` estão com RLS habilitado, exceto `system.revoked_accounts`. `system.account_roles`, `system.audit_logs` e `system.catalog_source_metrics` estão com RLS habilitado e sem policies; o acesso é pretendido via funções internas. Nenhum grant direto para cliente foi encontrado nessas tabelas.
4. **Grants de tabelas:** não foram encontrados grants diretos para `anon` ou `authenticated` nos schemas privados da aplicação. A exceção esperada de cliente está em `public.epub_reading_positions`, concedida a `authenticated` com RLS e policy.
5. **Papel de API:** `meu_acervo_api` é `NOLOGIN`, `NOSUPERUSER`, `NOCREATEROLE`, `NOCREATEDB` e `NOBYPASSRLS`. A associação com `meu_acervo_backend` permite `SET ROLE`, sem herança de privilégios.
6. **Funções `SECURITY DEFINER`:** as funções de aplicação inventariadas têm `search_path` fixado; as funções administrativas relevantes não são executáveis por `anon` ou `authenticated`, mas são executáveis por `meu_acervo_api` conforme o desenho da API.
7. **Worker de notificações:** o job `meu-acervo-loans-overdue` está ativo, executa a cada 15 minutos e pertence ao papel `postgres`. A função global `notifications.enqueue_overdue_loan_events(integer)` ainda concede `EXECUTE` ao papel compartilhado `meu_acervo_api`; o grant não é necessário para o job e será revogado na migration pendente.
8. **Advisors de segurança:** o Supabase reporta `system.revoked_accounts` com RLS desabilitado (crítico) e proteção contra senhas vazadas desabilitada (warning). O verificador também reporta ausência de policies nas três tabelas internas citadas acima; isso é intencionalmente restritivo, não uma autorização para criar policies permissivas.

### AUD-026 — Banco hospedado está atrás da cadeia de migrations do repositório

- **Prioridade:** P1
- **Status:** Confirmado por inventário real do banco e histórico de migrations.
- **Evidência:** repositório contém 40 migrations; banco hospedado registra 37, com última versão `20261218172908`. As três migrations do EPUB meter e bootstrap verificado não foram aplicadas; `public.epub_meter_events` não existe no banco conectado.
- **Impacto:** o código e o schema hospedado não estão sincronizados. Funcionalidades dependentes da sincronização do paginômetro não podem ser consideradas disponíveis no banco atual; além disso, o próximo push da cadeia contém o conflito de tabela duplicada AUD-001.
- **Correção preparada:** ajustar `20261218201400_epub_meter_sync.sql` para reutilizar a tabela criada em `20261218000000`, em vez de recriá-la. A migration mantém RLS e políticas de proprietário, troca a RPC para `SECURITY INVOKER`, valida payload e restaura lock transacional por conta/livro para impedir cursor fora de ordem.
- **Validação pendente:** executar a cadeia completa em banco descartável e depois planejar aplicação controlada ao projeto hospedado. Nenhuma migration foi aplicada no projeto conectado.

### AUD-027 — Proteção contra senhas vazadas está desabilitada no Auth hospedado

- **Prioridade:** P2
- **Status:** Confirmado pelo Supabase Security Advisor.
- **Evidência:** issue `auth_leaked_password_protection` informa que a verificação contra senhas comprometidas via HaveIBeenPwned está desabilitada.
- **Impacto:** usuários podem escolher senhas conhecidamente comprometidas, aumentando o risco de credential stuffing e tomada de conta.
- **Correção proposta:** habilitar Leaked Password Protection nas configurações de Auth do projeto hospedado e validar o comportamento no fluxo de cadastro/troca de senha. Não há ação de configuração de Auth disponível nesta conexão; nenhuma alteração foi feita.

### Correções preparadas na branch `fix/security-integrity-v3.2`

| Achado | Alteração preparada | Validação adicionada | Estado |
|---|---|---|---|
| AUD-001 | Migration de sync não recria tabela existente; usa índice/policies e RPC `CREATE OR REPLACE` | Teste de schema/RPC existente | Preparado, CI pendente |
| AUD-002 | RPC recupera `pg_advisory_xact_lock` por conta/livro | SQL e smoke concorrente de duas transações | Aplicado e validado; stress test prolongado recomendável |
| AUD-022 | Bootstrap inicial exige e-mail confirmado; migration posterior reconcilia/demove grant antigo não confirmado e promove após confirmação | Teste verifica guarda de confirmação | Preparado, CI pendente |
| AUD-023 | Revoga `EXECUTE` da função global de worker do papel compartilhado `meu_acervo_api`; mantém executor `postgres` do cron | Teste confirma API sem EXECUTE e owner do cron com EXECUTE | Preparado, CI pendente |
| AUD-024 | Novo inventário automatizado para RLS, grants, search_path, funções privilegiadas e registros internos | `supabase/tests/security_inventory.test.sql` | Aplicado; `db lint` e pgTAP passaram no run 1261 |
| AUD-025 | Sem alteração automática: Supabase alerta explicitamente para não habilitar RLS sem decidir políticas | Teste garante ausência de grants diretos no marcador | Pendente de decisão de política |

**Limite importante sobre AUD-025:** o advisor recomenda explicitamente não executar automaticamente `ALTER TABLE system.revoked_accounts ENABLE ROW LEVEL SECURITY` sem decidir se funções internas devem ser o único caminho de acesso. O inventário real não encontrou grants diretos para `anon`, `authenticated` ou `meu_acervo_api`, e o schema `system` não é exposto pela Data API configurada. Ainda assim, RLS desabilitado permanece alerta crítico e precisa de uma decisão de política antes da correção.

**Correção de segurança de conta:** a conta proprietária real já estava confirmada e corretamente marcada. Não foi feita promoção, rebaixamento, troca de metadata, exclusão de usuário ou alteração de sessão.

**Validação de CI disponível antes desta branch:** run `50470167685` falhou em Supabase `start` e Flutter `dart format`; os testes SQL, db lint, Flutter analyze/testes e builds foram ignorados. API, arquitetura, fluxo catálogo/acervo e verificação de segredos passaram. A CI não validou as novas alterações desta branch.

### Situação de entrega

- Nenhuma alteração foi aplicada ao banco hospedado.
- Nenhum merge ou deploy foi realizado.
- As correções estão em branch isolada e devem passar pela CI antes de qualquer aplicação.
- AUD-025 (RLS em `system.revoked_accounts`) e AUD-027 (proteção de senha vazada) continuam pendentes de decisão/configuração.


**Contagem acumulada após as verificações em produção:** 29 achados — 3 P0, 16 P1 e 10 P2. AUD-026 a AUD-029 registram o estado de produção e as novas correções de banco. As seis migrations autorizadas foram aplicadas e verificadas; a auditoria global permanece aberta até a CI final dos builds, revisão do PR #43, merge autorizado e validação integrada do aplicativo.


## Decisão registrada — AUD-025: RLS em `system.revoked_accounts`

**Data:** 2026-12-19  
**Branch:** `fix/security-integrity-v3.2`  
**Decisão recomendada:** habilitar RLS na tabela sem criar policies para `anon`, `authenticated` ou para o papel compartilhado da API. A tabela contém marcadores internos de revogação de contas e não deve ser consultável diretamente por clientes.

### Fundamentação

- O inventário do banco hospedado confirmou RLS desabilitado em `system.revoked_accounts`; o Supabase Security Advisor classificou isso como alerta crítico.
- A tabela está em schema privado (`system`), não exposto pela Data API configurada.
- Não foram encontrados grants diretos para `anon`, `authenticated` ou `meu_acervo_api`. O acesso funcional esperado ocorre por funções internas privilegiadas, especialmente `system.current_account_revoked()` e `system.erase_current_account()`.
- As tabelas internas `system.account_roles`, `system.audit_logs` e `system.catalog_source_metrics` já seguem o padrão de RLS habilitado sem policies gerais de usuário.
- Habilitar RLS sem policies mantém o bloqueio por padrão para papéis sujeitos a RLS. Funções `SECURITY DEFINER` podem continuar operando conforme os privilégios do owner da função; isso não deve ser presumido sem verificar owner, atributos do papel e execução real.

### Condições obrigatórias antes de considerar a correção concluída

1. Adicionar migration versionada com `ALTER TABLE system.revoked_accounts ENABLE ROW LEVEL SECURITY;`.
2. Não criar policy permissiva para cliente e não conceder grants diretos à tabela.
3. Inventariar todas as funções, triggers e rotinas que leem ou escrevem `system.revoked_accounts`.
4. Verificar owner e atributos dos papéis executores das funções; confirmar que nenhuma função depende de acesso direto pelo papel `meu_acervo_api`.
5. Executar testes SQL em banco descartável após aplicar a cadeia completa de migrations:
   - RLS habilitado e nenhuma policy de cliente na tabela;
   - `anon` e `authenticated` não conseguem ler nem alterar a tabela;
   - `meu_acervo_api` não acessa a tabela diretamente;
   - `system.current_account_revoked()` continua detectando o marcador correto;
   - `system.erase_current_account()` continua registrando o marcador atomicamente;
   - isolamento entre duas contas permanece íntegro.
6. Executar Security Advisor e confirmar que o alerta de RLS desapareceu, sem introduzir grants ou policies excessivos.

### Estado e limites da decisão

- **Decisão de política documentada:** sim — RLS deve ser habilitado sem policies para clientes.
- **Implementação nesta atualização documental:** não.
- **Migration preparada/aplicada:** não. Nenhuma migration nova foi criada nesta atualização.
- **Banco hospedado:** sem alterações.
- **Produção/merge/deploy:** não autorizados por este registro.
- **Status de AUD-025:** aberto até migration, testes e verificação de runtime aprovados. A decisão elimina a dúvida de política, mas não equivale a correção aplicada.

### Pendência independente — AUD-027: proteção contra senhas vazadas

A proteção contra senhas comprometidas via HaveIBeenPwned permanece desabilitada no Auth hospedado, conforme Security Advisor. A recomendação é habilitá-la no Dashboard do Supabase em **Authentication → Security and Protection** e validar cadastro e troca de senha. Esta configuração não foi alterada e não é resolvida pela migration de RLS.

### Outros bloqueios e problemas ainda registrados

A decisão sobre AUD-025 não encerra a Rodada 6 nem libera merge. Permanecem, entre outros:

- **AUD-026 (P1):** seis migrations de segurança/EPUB foram aplicadas ao banco hospedado e aparecem no histórico live; `public.epub_meter_events` existe com RLS ligado e a RPC privada está versionada.
- **AUD-001/AUD-002 (P0):** conflito de criação da tabela corrigido; RPC serializa a sequência e reconhece retries mesmo após o cursor. SQL/pgTAP e smoke concorrente de duas transações passaram; stress test prolongado continua recomendável.
- **AUD-004/AUD-005/AUD-024 (P1):** `db lint`, pgTAP, formatação, análise estática, testes Flutter e regressão de navegação passaram no run 1261; builds Android debug, App Bundle e Web ainda estão em execução.
- **AUD-006/AUD-007/AUD-022 (P1/P0):** bootstrap do proprietário foi aplicado e a conta confirmada como admin/owner no banco; a autorização integrada da API ainda precisa de homologação.
- **AUD-027 (P2):** leaked password protection precisa de configuração no Dashboard.
- Os demais achados AUD-003 e AUD-008 a AUD-021 permanecem sujeitos aos status e testes descritos nas respectivas entradas.

**Conclusão:** a política de AUD-025 foi implementada no banco: RLS ligado, sem policies de cliente, sem grants diretos na tabela/sequência e acesso funcional somente pela RPC autenticada. O smoke concorrente passou; a auditoria geral permanece aberta até os builds Flutter/Web e a validação integrada do aplicativo/API no SHA final.


## Execução autorizada — implementação restrita ao banco de dados

**Data:** 2026-12-19  
**Projeto:** Supabase `meu_acervo` (`yfvpcknmggpryiqryqlj`)  
**Branch de código:** `fix/security-integrity-v3.2`  
**Escopo:** migrations, funções, grants, RLS e testes SQL. Nenhuma alteração Flutter, API NestJS, interface, workflows ou configuração de produto fora do banco foi realizada.

### Migrations aplicadas ao banco hospedado

As seis migrations abaixo foram aplicadas com sucesso, em sequência: 

| Versão registrada no Supabase | Migration | Resultado |
|---|---|---|
| `20261219133428` | `epub_meter_events` | Aplicada |
| `20261219133430` | `epub_meter_sync` | Aplicada |
| `20261219133432` | `verified_owner_bootstrap` | Aplicada |
| `20261219133438` | `revoked_accounts_rls` | Aplicada |
| `20261219142210` | `epub_meter_rpc_privileges` | Aplicada |
| `20261219143625` | `epub_meter_private_rpc` | Aplicada |

Os arquivos da branch foram renomeados para usar exatamente as versões registradas no histórico hospedado, evitando que o próximo `db push` tente reaplicar os mesmos DDLs por divergência de timestamp:

- `supabase/migrations/20261219133428_epub_meter_events.sql`
- `supabase/migrations/20261219133430_epub_meter_sync.sql`
- `supabase/migrations/20261219133432_verified_owner_bootstrap.sql`
- `supabase/migrations/20261219133438_revoked_accounts_rls.sql`
- `supabase/migrations/20261219142210_epub_meter_rpc_privileges.sql`
- `supabase/migrations/20261219143625_epub_meter_private_rpc.sql`

### Alterações e verificações de banco

1. **EPUB meter:** criada `public.epub_meter_events`, com chave de sequência, validações de intervalo/hash, índice incremental e RLS.
2. **RPC de sincronização:** `public.sync_epub_meter` é um wrapper `SECURITY INVOKER`, com `search_path` vazio. Ele delega a `app_private.sync_epub_meter`, a implementação `SECURITY DEFINER` com owner `postgres`, `search_path` vazio, validação de `auth.uid()`/`p_owner`, hash, cursor e payload. O schema `app_private` não está exposto pelo PostgREST; somente `authenticated` recebe `USAGE`/`EXECUTE`, sem permissão de `CREATE`. O advisory transaction lock por conta/livro serializa a alocação de sequência.
3. **Bootstrap do proprietário:** trigger atualizado para promover `delfesne@gmail.com` somente com e-mail confirmado; a conta hospedada permaneceu confirmada como `admin`, `is_owner=true` e claim `meu_acervo_admin=true`.
4. **Worker de empréstimos:** removido `EXECUTE` de `notifications.enqueue_overdue_loan_events(integer)` do papel compartilhado `meu_acervo_api`; o papel `postgres`, dono do cron, manteve execução.
5. **Marcadores de revogação:** RLS habilitado em `system.revoked_accounts`, sem policies e sem grants diretos para `PUBLIC`, `anon`, `authenticated` ou `meu_acervo_api`.
6. **Funções de revogação:** `system.current_account_revoked()` e `system.erase_current_account()` continuam `SECURITY DEFINER`, com owner `postgres`, `search_path` vazio e execução concedida ao papel interno da API. O owner `postgres` tem `BYPASSRLS`, permitindo que essas funções internas mantenham o caminho de acesso sem policy de cliente.
7. **Privilégios do EPUB meter:** removidos grants diretos da tabela e da sequência de identidade para `PUBLIC`, `anon`, `authenticated`, `service_role` e `meu_acervo_api`; RLS permanece ligado e sem policies. A RPC validada é o único caminho de acesso para o cliente autenticado.
8. **Fronteira de função privilegiada:** implementação `SECURITY DEFINER` movida para `app_private`, schema não exposto; wrapper público permanece `SECURITY INVOKER` para manter o contrato RPC sem publicar uma função privilegiada.

### Validação executada no projeto hospedado

| Verificação | Resultado observado |
|---|---|
| Histórico de migrations | As seis novas entradas aparecem no histórico; a última é `20261219143625` |
| `system.revoked_accounts` | RLS ligado; zero policies |
| Grants diretos na tabela de revogação | Nenhum para cliente/API |
| Owner das funções de revogação | `postgres` |
| `SECURITY DEFINER` e `search_path` | Confirmados nas duas funções |
| Execução de `current_account_revoked()` após RLS | Executou e retornou `false` para a conta proprietária não revogada |
| `public.epub_meter_events` | Existe, RLS ligado e zero policies |
| Grants diretos na tabela EPUB meter | Nenhum para `anon`, `authenticated`, `service_role` ou `meu_acervo_api` |
| Grants diretos na sequência EPUB meter | Nenhum para `anon`, `authenticated`, `service_role` ou `meu_acervo_api` |
| RPC `sync_epub_meter` | Wrapper público `SECURITY INVOKER`; implementação privada `SECURITY DEFINER`, owner `postgres`, `search_path` vazio |
| Schema `app_private` | Não exposto no PostgREST; `USAGE` somente para `authenticated`, sem `CREATE` |
| Grants de execução | `authenticated` executa wrapper e função privada; `anon`, `service_role` e `meu_acervo_api` não executam |
| Teste funcional da RPC | Wrapper público executado como `authenticated`; retornou zero eventos e transação foi revertida |
| Worker global | `meu_acervo_api` sem EXECUTE; `postgres` com EXECUTE |
| Conta proprietária | Continua confirmada, admin e owner |
| Security Advisor | Alerta da função SECURITY DEFINER em schema exposto foi eliminado; permanece somente leaked password protection |

**Nota de validação:** `current_account_revoked()` foi executada em transação reversível no contexto SQL administrativo; a ferramenta não permitiu assumir `meu_acervo_api` diretamente, sem alterar grants/dados. O fluxo de EPUB, porém, foi conferido no código Flutter: `main.dart` inicializa `Supabase.instance.client` com `AppConfig.supabasePublishableKey`, e `FoliateMeterSession` só chama a RPC quando `client.auth.currentUser?.id == accountId`. Portanto, a chamada ocorre com o JWT do usuário autenticado, não com `service_role`/`meu_acervo_api`. O wrapper foi executado como `authenticated` no banco hospedado.

### Testes versionados no repositório

Os testes `supabase/tests/security_inventory.test.sql`, `epub_meter.test.sql` e `epub_meter_sync.test.sql` verificam RLS, ausência de grants diretos na tabela e sequência, grants da RPC pública/privada, `SECURITY DEFINER`/`search_path`, isolamento por `auth.uid()`, privilégio do schema privado e serialização/idempotência do cursor.

Na execução CI do run `1261`, `supabase db lint --local --level error` e `supabase test db` passaram com a cadeia completa de migrations, incluindo a implementação privada. No job Flutter, formatação, `flutter analyze`, suíte completa de testes e regressão de navegação/consultas passaram; builds Android debug, App Bundle e Web ainda estão em execução.

### Achados e estado atualizado

- **AUD-001:** conflito de tabela duplicada corrigido na migration versionada e a cadeia foi aplicada no banco hospedado.
- **AUD-002:** serialização por advisory lock, retry idempotente e reconhecimento da data original aplicados; smoke concorrente com duas transações reais passou. Stress test prolongado permanece recomendável.
- **AUD-022:** bootstrap condicionado a e-mail confirmado aplicado; conta proprietária real conferida.
- **AUD-023:** grant excessivo do worker removido do papel compartilhado da API e conferido no banco.
- **AUD-024:** inventário SQL ampliado; `supabase db lint` e `supabase test db` passaram no run CI 1261.
- **AUD-025:** RLS habilitado sem policies/grants de cliente e verificado no banco hospedado.
- **AUD-026:** seis migrations foram aplicadas e versionadas; tabela EPUB meter, bootstrap, grants e RPC privada estão presentes no histórico live.
- **AUD-027:** permanece pendente. Leaked Password Protection é uma configuração de Supabase Auth/Dashboard e não foi alterada por esta implementação SQL.
- **AUD-028 (P1):** grants padrão/directos de `service_role` na tabela EPUB meter e privilégios de sequência para `anon`, `authenticated` e `service_role` foram identificados no banco hospedado e revogados pela migration `20261219142210`; testes SQL passaram.
- **AUD-029 (P1):** a implementação `SECURITY DEFINER` da RPC estava no schema exposto `public`; movida para `app_private`, com wrapper público `SECURITY INVOKER`. O alerta correspondente do Security Advisor desapareceu.

### Limites respeitados

- Nenhuma tabela ou registro de usuário foi apagado ou reescrito como parte de teste.
- Nenhuma conta foi promovida/rebaixada manualmente; a conta proprietária já estava confirmada e manteve seus privilégios.
- Nenhuma função de exclusão de conta foi executada.
- Nenhuma alteração Flutter/API, merge, deploy de aplicação ou publicação foi realizada.
- O banco hospedado recebeu somente as seis migrations explicitadas acima.

**Conclusão desta etapa:** as seis migrations autorizadas foram aplicadas e verificadas no Supabase hospedado; `db lint`, pgTAP e smoke concorrente passaram. A auditoria geral continua aberta até os builds Android/Web, a integração do aplicativo e a revisão/merge autorizado do PR #43.
