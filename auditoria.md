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
- **Status:** Risco tecnicamente fundamentado; requer teste concorrente
- **Área:** Supabase / sincronização do paginômetro
- **Evidência:** a implementação nova de `sync_epub_meter` remove a serialização por advisory lock presente na versão anterior.
- **Cenário:** transação A obtém sequência menor e demora; transação B obtém sequência maior, confirma primeiro e é retornada ao cliente; cliente avança cursor; transação A confirma depois com sequência inferior ao cursor.
- **Impacto:** evento de leitura pode ficar permanentemente fora da sincronização incremental.
- **Correção proposta:** preservar serialização segura por chave usuário/livro ou adotar cursor baseado em mecanismo que não perca transações confirmadas fora de ordem. Definir formalmente semântica de cursor.
- **Teste exigido:** teste concorrente controlado com duas transações, commits em ordem inversa, dois clientes e reconciliação após retry.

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
| AUD-002 | P0 | Cursor de sincronização EPUB | Risco — teste concorrente necessário |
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
| AUD-002 | P0 | Cursor de sincronização EPUB | Risco — teste concorrente necessário |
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
