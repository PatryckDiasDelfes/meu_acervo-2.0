# Auditoria inicial — V5 / Evolução do Meu Acervo 2.0

**Data da auditoria:** 24/12/2026  
**Branch de trabalho:** `V5`  
**Base:** `main`  
**Commit-base atualizado:** `0ce04e9061cbbe832ceb203b506ec57c992d6cb3`  
**Estado:** implementação iniciada na V5; nenhuma funcionalidade será considerada concluída sem validação.

## 1. Integridade das branches

- `V5` foi criada a partir de `main`.
- Comparação GitHub `main...V5`: `identical`, 0 commits à frente e 0 atrás.
- Comparação GitHub `main...V4`: `identical`, 0 commits à frente e 0 atrás.
- Nenhuma alteração foi feita em `main` ou `V4`.
- Não há PRs abertos no repositório no momento desta consulta.

## 2. Base funcional confirmada na main

Os PRs abaixo constam como integrados em `main`:

| PR | Entrega integrada | Relevância para V5 |
|---|---|---|
| #58 | Redução de consultas de leitura na lista do acervo | Desempenho e atualização de estado |
| #59 | Editor de livros reorganizado e compartilhado | Edição e consistência visitante/conta |
| #60 | Detalhes do livro e menu de exemplares unificados | Consistência visual e ações por exemplar |

Também foram localizados no código da base:
- Cliente Flutter em `apps/client`, com Android e Web.
- Rotas e módulos existentes para Home visitante, acervo local, empréstimos, EPUB, perfil e configurações.
- Tela de configurações já contém entrada para armazenamento.
- Leitor/biblioteca EPUB e operações de importação já possuem implementação própria.
- A lista do acervo usa controller e repository, e não deve receber regra de negócio diretamente na página.
- O `AGENTS.md` exige branches/PRs, preservação de migrações, dados fictícios fora de produção e aprovação do proprietário para publicações ou mudanças irreversíveis.

Esses pontos são evidência de fundações existentes, não prova de que algum dos 20 itens esteja integralmente atendido.

## 3. Inventário dos 20 itens

Legenda:
- **A inventariar:** ainda precisa de inspeção funcional e de código antes de definir reaproveitamento.
- **Não iniciado na V5:** nenhum commit de implementação foi feito nesta branch.

### Melhorias visuais

| ID | Escopo | Estado na V5 |
|---|---|---|
| V1 | Home editorial | Parcial: hero editorial responsivo na Home visitante; Home autenticada e restante da composição ainda pendentes |
| V2 | Cartões e capas | Parcial: acabamento de superfície e semântica acessível no componente compartilhado; revisar cache e demais variações |
| V3 | Toolbar do Acervo | Parcial: limpeza imediata da busca com cancelamento do debounce; demais controles ainda pendentes |
| V4 | Detalhes do livro | Não iniciado; considerar a unificação já integrada no PR #60 |
| V5 | Biblioteca EPUB | Não iniciado; biblioteca existente localizada |
| V6 | Acabamento do leitor EPUB | Não iniciado; mapear leitor, controles, temas e acessibilidade |
| V7 | Paginômetro visual | Parcial: histórico semanal ganhou destaque do dia selecionado e interação acessível |
| V8 | Perfil | Não iniciado; página e widgets de perfil existentes |
| V9 | Configurações | Não iniciado; página existente, incluindo armazenamento |
| V10 | Sistema de estados | Parcial: componente compartilhado diferencia visualmente estado vazio e erro; loading existente preservado |

### Melhorias funcionais

| ID | Escopo | Estado na V5 |
|---|---|---|
| F1 | Busca inteligente | Não iniciado; mapear busca atual e fontes de catálogo |
| F2 | Edição em massa | Parcial: seleção existente permite mover entre acervos/estantes; esta fatia adiciona edição coletiva de conservação, revisão, validação otimista, desfazer e fila offline; demais campos de inventário ainda pendentes |
| F3 | Séries e coleções | Não iniciado; validar modelo Obra/Edição/Exemplar e volumes |
| F4 | Calendário de leitura | Parcial: histórico semanal do Paginômetro selecionável; seleção recarrega o dia e mantém o date picker mensal existente |
| F5 | Empréstimos | Não iniciado; rota/módulo existente, regras e UX a auditar |
| F6 | Lista de desejos avançada | Não iniciado; verificar recursos atuais e persistência |
| F7 | Duplicatas | Não iniciado; definir identidade e estratégia sem mesclar exemplares indevidamente |
| F8 | Exportação e backup | Não iniciado; mapear formatos e fluxos de recuperação existentes |
| F9 | Histórico | Não iniciado; mapear histórico de exemplares, leitura e empréstimos |
| F10 | Cartões compartilháveis | Não iniciado; definir dados compartilhados e privacidade antes de implementar |

## 4. Restrições obrigatórias para implementação

1. Preservar o fluxo de cadastro do visitante como referência de experiência; o fluxo autenticado deve oferecer recursos, sequência, campos e validações equivalentes.
2. Manter persistências independentes para visitante e conta autenticada, com sincronização sem sobrescrita silenciosa.
3. Um exemplar físico pertence a exatamente um acervo por vez; transferência não pode criar presença simultânea em acervos distintos.
4. Preservar leitura offline, fila de sincronização, progresso, notas, destaques e dados existentes.
5. Seguir Feature-First e separar apresentação, controller/caso de uso e dados; páginas devem permanecer abaixo de 500 linhas.
6. Criar testes de caracterização antes de refatorar fluxos existentes.
7. Não introduzir migrações, dependências, serviços externos ou alterações de API sem necessidade comprovada e escopo explícito.
8. Não realizar merge, deploy ou alteração de produção durante esta execução.

## 5. Estado de CI da base

Execução de CI associada ao commit-base: [run 51677668064](https://github.com/PatryckDiasDelfes/meu_acervo-2.0/actions/runs/51677668064).

Na última consulta:
- API: sucesso.
- Supabase (lint de banco e testes pgTAP): sucesso.
- Verificação de segredos: sucesso.
- Verificação arquitetural: sucesso.
- Fluxo integrado catálogo/acervo: sucesso.
- Flutter: formatação, análise, suíte de testes, regressão de navegação/consultas, build Android Debug e AAB Release sem assinatura concluídos com sucesso.
- Build Web Release: ainda em execução.

Portanto, a CI da base ainda não deve ser registrada como totalmente concluída até o resultado final do job Flutter/Build Web.

## 6. Próxima sequência de trabalho

1. Usar a especificação de implementação v1.0 elaborada no chat como referência funcional; este inventário é apenas o mapa de rastreabilidade.
2. Mapear os arquivos, widgets, controllers, repositories, rotas e testes existentes para cada item.
3. Classificar cada item como: já atendido, parcialmente atendido, ausente, bloqueado por decisão de produto ou dependente de outro item.
4. Criar testes de caracterização para os fluxos afetados.
5. Implementar em fatias pequenas, com commits e PRs de revisão separados quando isso reduzir risco.
6. Executar CI em cada entrega. Builds e testes físicos que não puderem ser observados remotamente devem permanecer explicitamente pendentes.
7. Só propor integração à `main` depois de revisão do diff, CI verde e aceite das pendências de plataforma.

## 7.1 Progresso inicial da implementação

- V1: hero editorial da Home visitante com conteúdo mais claro, CTA e composição adaptada a telas estreitas. Testes de widget adicionados.
- V2: acabamento de superfície e descrição semântica das capas no componente compartilhado. Teste de acessibilidade adicionado.
- V3: ação para limpar a busca imediatamente, cancelando consulta pendente. Teste de regressão adicionado.
- F4: histórico semanal do Paginômetro agora permite selecionar um dia; o controller recarrega os dados desse dia. Teste de widget adicionado.
- V7: seleção do dia no gráfico semanal recebe destaque visual e pode ser acionada por toque.
- V10: aviso compartilhado do acervo agora diferencia visualmente estado vazio e erro, mantendo a ação de nova tentativa.
- Os três itens permanecem parciais; não foram marcados como concluídos.
- F1–F3 e F5–F10, além de V4–V6, V8–V9, ainda não foram declarados concluídos.

## 7.2 Sincronização após PR #61

- `main` recebeu a PR #61 no commit `0ce04e9061cbbe832ceb203b506ec57c992d6cb3`.
- A branch `V5` foi sincronizada por commit de merge `622c612095d72c7521ca2f75ff3d04adecc02995`, mantendo os históricos de `V5` e `main`.
- A árvore de arquivos de `V5` e `main` era idêntica antes da sincronização; nenhuma alteração de conteúdo foi descartada.
- A implementação das 20 melhorias ocorre exclusivamente na `V5`; `main` não será modificada.

## 7.3 Limitação desta auditoria

A auditoria foi feita pela API do GitHub e leitura de arquivos/PRs. Não houve clone nem execução de Flutter/Dart neste ambiente. A inspeção de estrutura ainda é parcial; caminhos e comportamentos não confirmados não foram presumidos.

## 7.4 F2 — primeira fatia de edição em massa

- A tela compartilhada de organização já oferece seleção múltipla, movimentação entre acervos/estantes e etiquetas; essa capacidade foi preservada.
- Foi adicionada a ação **Editar conservação**, com quantidade selecionada, campo limitado a 80 caracteres, confirmação e possibilidade de desfazer.
- Visitante: gravação serializada no armazenamento local, preservando IDs, dados de inventário e histórico.
- Conta: endpoint em lote valida a propriedade do acervo, a seleção completa, a conservação esperada e empréstimos ativos antes de inserir o histórico; a alteração ocorre em uma única transação.
- Idempotência por identificador de operação evita duplicação em retries. Conflitos não aplicam alterações parciais.
- Conta offline: a alteração é aplicada ao cofre local e enfileirada; IDs locais são resolvidos após a confirmação do cadastro antes do envio remoto. A operação rejeitada pode ser cancelada pela tela de sincronização.
- Testes adicionados para edição local, conflito, desfazer, fluxo visual e endpoint transacional/idempotente.
- **Estado: parcial.** Ainda faltam os demais campos compatíveis de inventário, além de testes de integração específicos do modo offline e validação em Android físico.
- Branch da fatia: `feature/edicao-massa-f2`; PR própria baseada na `V5`. Nenhuma alteração na `main`.


## 7.5 Revalidação CI — 25/12/2026

A revalidação das branches após a correção de acessibilidade e do diálogo de edição em massa foi concluída com sucesso:

- V5 / PR #62: [workflow run 51697667793](https://github.com/PatryckDiasDelfes/meu_acervo-2.0/actions/runs/51697667793) — todos os jobs concluídos com sucesso.
- F2 / PR #63: [workflow run 51697755987](https://github.com/PatryckDiasDelfes/meu_acervo-2.0/actions/runs/51697755987) — todos os jobs concluídos com sucesso.
- Flutter nas duas branches: dependências com lockfile, formatação, análise estática, suíte completa, regressão de navegação/consultas, build Android Debug, APK de homologação, AAB Release sem assinatura e build Web Release aprovados.
- API, fluxo integrado catálogo/acervo, arquitetura, secrets e Supabase (lint e testes de banco) aprovados nas duas execuções.
- Artefato APK de homologação da F2: [meu-acervo-1.0.2-debug-apk](https://github.com/PatryckDiasDelfes/meu_acervo-2.0/actions/runs/51697755987).
- O artefato é temporário e expira em 08/01/2027. A instalação e os testes em Android físico, sobretudo edição offline, fila, reconexão, desfazer e prevenção de duplicidade, continuam pendentes.
- A aprovação de CI não equivale a aprovação funcional em aparelho nem autoriza merge. PR #62 e PR #63 continuam abertas em draft; main permanece sem alterações.

Este registro substitui o estado provisório descrito na seção 5 para estas duas execuções de CI.


## 7.6 F2 — decisão técnica para edição em massa dos metadados de série

**Etapa concluída: auditoria do modelo e definição do contrato. Implementação ainda não iniciada.**

A inspeção confirmou que os campos series, volume e total são atualmente lidos da linha mais recente de collection.acquisition_history. Essa tabela representa eventos de aquisição e também participa do histórico de preço, origem e data. Portanto, gravar uma linha de aquisição artificial apenas para mudar série ou volume produziria eventos financeiros falsos e poderia alterar relatórios e a linha do tempo do exemplar.

### Decisão obrigatória

- Não reutilizar saveInventory em lote e não inserir registros artificiais em acquisition_history para atualizar metadados.
- Criar armazenamento próprio para o estado atual de série/volume/total por exemplar, com versão otimista.
- Preservar os valores legados: a leitura deverá usar o novo estado quando existir e, na ausência dele, fazer fallback para a última linha histórica já existente.
- Registrar alterações em histórico específico de metadados de série, separado do histórico de aquisição, conservação e avaliação.
- A operação de desfazer será uma nova alteração condicionada à versão/estado esperado, nunca exclusão de histórico.
- O endpoint autenticado deverá validar atomicamente proprietário, acervo atual, IDs únicos, limite de 100 exemplares e estado esperado; uma falha invalida o lote inteiro. A operação deve ser idempotente por identificador e registrar recibo.
- A persistência visitante deverá aplicar o mesmo contrato semântico localmente. Na conta autenticada offline, a mudança deverá ser otimista, enfileirada e reconciliável sem duplicar exemplares nem descartar alterações concorrentes.
- A tela compartilhada de organização continuará sendo a única experiência para visitante e conta.

### Escopo da próxima implementação

1. Migração aditiva e reversível para estado atual/versionamento e histórico específico de metadados de série.
2. Projeção de leitura no endpoint de inventário e sincronização, com fallback legado.
3. DTO, endpoint em lote e serviço transacional/idempotente.
4. Operação local serializada e operação autenticada offline, incluindo undo e conflitos.
5. Interface de edição coletiva de série, volume e total.
6. Testes de caracterização e regressão para relatório financeiro, histórico de aquisição, sincronização, idempotência, conflitos, ownership e seleção parcial.
7. Atualização do OpenAPI e auditoria de segurança/RLS.

### Critérios de aceite

- Alterar série/volume/total não cria nem modifica eventos de aquisição, valores pagos, origem, data, conservação ou avaliação.
- Exemplares antigos sem registro novo continuam aparecendo com os valores legados.
- Nenhum lote aplica apenas parte das alterações.
- Retry com o mesmo identificador não duplica histórico.
- Undo não apaga auditoria e falha com conflito se o estado já mudou em outro dispositivo.
- Visitante e autenticado usam os mesmos campos, validações, sequência e mensagens.
- Offline: alteração sobrevive ao reinício, sincroniza uma única vez e apresenta conflito recuperável quando o servidor mudou o exemplar.

**Bloqueio deliberado:** não iniciar a UI nem a alteração de schema antes de adicionar testes de caracterização das consultas de inventário e dos relatórios que consomem acquisition_history. Essa precaução evita corromper o significado dos dados históricos.


## 7.7 F2 — testes de caracterização do inventário e dos relatórios

**Etapa implementada; execução da CI pendente de confirmação.**

Foram adicionadas proteções automatizadas antes da mudança de persistência de série/volume/total:

- Relatório financeiro: alterar somente série, volume e total não pode alterar totais pagos, valores estimados ou quantidade de exemplares avaliados; a cobertura de lacunas da série deve refletir os novos metadados.
- Inventário local: registrar um evento de conferência deve preservar série, volume, total, preço pago, avaliação, origem, data e entradas históricas anteriores.
- API: a repetição de uma operação de aquisição com o mesmo identificador permanece idempotente; uma nova aquisição cria um segundo evento sem apagar o primeiro, inclusive preservando o valor anterior.

Arquivos cobertos:
- apps/client/test/features/guest_library/financial_report_test.dart
- apps/client/test/features/guest_library/inventory_test.dart
- apps/api/test/library.test.mjs

Esses testes são uma caracterização inicial do comportamento existente. Ainda não substituem os testes de integração da futura tabela de metadados nem a validação de sincronização offline em Android físico. Nenhuma migração ou endpoint de edição de série foi criado nesta etapa.


## 7.8 F2 — migração aditiva de metadados de série

**Estrutura criada; integração da leitura/escrita pela API ainda pendente.**

Migração `20261224160000_copy_series_metadata.sql` adiciona:

- `collection.copy_series_metadata`: estado atual de série, volume e total por exemplar, com versão otimista e `updated_at`.
- `collection.copy_series_metadata_history`: trilha de auditoria com operação, versão e estados anterior/seguinte.
- Chave estrangeira composta `(copy_id, owner_id)`, mantendo o vínculo com o proprietário do exemplar.
- RLS e políticas por `meu_acervo.account_id` nas duas tabelas.
- Grants mínimos: a API pode consultar/inserir/atualizar o estado atual, mas não apagá-lo; o histórico permite apenas consulta e inserção.

A migração não copia nem altera linhas de `acquisition_history`, não fabrica eventos de compra e não remove os campos legados. Até a próxima etapa, os leitores continuam usando a projeção antiga; a nova tabela ainda não é consumida pelo serviço.

O teste `supabase/tests/security_inventory.test.sql` ganhou quatro verificações para RLS, políticas de propriedade, grants mínimos e caráter append-only do histórico.

Próxima etapa: implementar leitura com fallback para `acquisition_history`, incluir a nova versão no fingerprint de sincronização, e criar operação transacional/idempotente de atualização em lote com controle de versão e undo por nova transição.


## 7.9 F2 — API de metadados de série integrada

**Implementação de servidor adicionada; CI e validação com banco ainda pendentes.**

- Novo contrato `BatchSeriesMetadataInput`, com até 100 exemplares, UUID de operação, série/volume/total e versão esperada por exemplar.
- Novo endpoint autenticado `PUT /collection/acervos/:acervoId/batch-series-metadata`.
- A operação valida os exemplares dentro do acervo e do proprietário, rejeita seleção duplicada, valida coerência de série/volume/total e verifica a versão esperada.
- A gravação é transacional, serializada por exemplar e idempotente por `operationId` + fingerprint.
- Cada alteração incrementa a versão do estado atual e acrescenta uma linha no histórico próprio. Nenhuma linha de aquisição, avaliação ou conservação é criada/alterada.
- As consultas de inventário e sincronização agora preferem `copy_series_metadata`; exemplares antigos continuam usando os campos da última aquisição como fallback.
- A revisão de sincronização inclui a versão dos metadados, para propagar alterações mesmo quando o restante do exemplar não muda.
- A prontidão da API verifica os grants das duas tabelas; o contrato OpenAPI foi atualizado.

**Cobertura adicionada:** teste de integração da API para isolamento entre contas, gravação em lote, repetição idempotente, conflito por versão obsoleta, leitura do inventário, sincronização e preservação de valores/eventos de aquisição.

**Ainda não entregue:** undo por nova transição, integração do cliente Flutter (visitante e autenticado), fila offline/reconciliação e teste real com migração aplicada. A CI deve validar build/typecheck e os testes; o teste com PostgreSQL/Supabase configurado é necessário para provar a execução transacional de ponta a ponta.


## 7.10 F2 — cliente visitante, conta e fila offline

**Fluxo compartilhado de edição em massa implementado; validação automatizada ainda pendente.**

- A tela Organizar ganhou a ação **Editar série e volumes**, com série, volume, total opcional, validação de faixa e confirmação.
- O contrato compartilhado `Organizer` permite a mesma ação no visitante e na conta autenticada.
- Visitante: a operação persiste localmente sem criar evento no histórico de aquisição; incrementa versão local e permite desfazer somente se a versão ainda for a esperada.
- Conta autenticada: usa o endpoint versionado. Quando o cliente está offline, a `OfflineLibrary` aplica a alteração otimista no cofre local, persiste a operação na fila e reconcilia os IDs locais após o cadastro remoto.
- A sincronização identifica a operação como **Editar séries e volumes**. Em conflito 409, a operação fica preservada na fila e pode ser descartada pela ação de recuperação existente, seguida de atualização do estado remoto.
- O limite visual de seleção do visitante foi alinhado ao máximo de 100 exemplares do endpoint.

**Testes adicionados:** persistência visitante, preservação de preço/origem/data/histórico, incremento de versão, desfazer e rejeição de versão obsoleta; teste de tela para o fluxo de edição/desfazer; teste offline para fila, atualização local e conflito por versão.

**Pendências antes de concluir F2:** CI completa no commit final; integração com PostgreSQL/Supabase após aplicar migrações em ambiente de teste; revisão do diff de ponta a ponta; validar Android físico e os cenários de conflito/reconexão. O APK de homologação continua reservado para o fim do plano.


## 7.11 Rodada F3–F5 — implementação inicial

Branch `feature/series-collections-f3`, PR draft #64, empilhada sobre a branch F2.

### F3 — Séries e coleções
- Adicionada projeção lógica `SeriesCollection` por `workId`, sem fundir edições nem exemplares físicos.
- Biblioteca autenticada alterna entre agrupamento por edição e por obra/série.
- Cobertura de volumes usa intervalos editoriais explícitos; edição padrão aceita número de volume estritamente numérico.
- Remix, especial, box e outros formatos não são contados como sequência normal.
- Lacunas e exemplares sem classificação ficam explícitos, sem inferência de intervalo.
- Biblioteca visitante ganhou agrupamento usando o metadado de série persistido localmente.
- Testes unitários adicionados para One Piece 3 em 1, omnibus, remix, lacunas, cópias repetidas e separação de obras; teste adicional para agrupamento visitante.
- **Limitação a revisar:** visitante usa metadado de série preenchido no inventário local; conta usa identidade de obra do catálogo (`workId`). A revisão deve confirmar que a experiência e as expectativas de agrupamento são equivalentes sem inventar identidade quando faltam metadados.

### F4 — Calendário de leitura
- API `GET /reading/pages` aceita `from` e `to` inclusivos, exige ambos juntos, limita o intervalo a 42 dias e exige que `day` esteja dentro da janela.
- Histórico mensal retorna dias sem leitura com zero páginas; consulta antiga sem intervalo mantém a janela dos últimos sete dias.
- Paginômetro apresenta calendário mensal com navegação, seleção de dia e bloqueio de datas futuras, preservando o gráfico semanal.
- Após registro manual, a tela recarrega a janela mensal em vez de voltar ao histórico padrão de sete dias.
- Atualizados DTO, contrato OpenAPI e testes de integração/API, controller, repositórios e widget.

### F5 — Empréstimos
- Entidade calcula atraso por data civil local e informa dias completos de atraso para empréstimos em andamento.
- Empréstimos atrasados são priorizados e destacados; a tela ganhou busca e filtros por estado.
- Testes adicionados para vencimento passado, hoje, futuro, ausência de vencimento e estados encerrados.

### Estado de validação
- A CI da base F2 foi aprovada no run #1548.
- A CI da rodada F3–F5 está pendente; nenhuma das fases deve ser marcada como concluída antes de todos os jobs passarem e o diff ser revisado.
- APK e homologação física continuam reservados à fase final.
- PR #64 permanece draft, base `feature/edicao-massa-f2`; nenhum merge, deploy ou alteração em `main`.
