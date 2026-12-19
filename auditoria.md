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

