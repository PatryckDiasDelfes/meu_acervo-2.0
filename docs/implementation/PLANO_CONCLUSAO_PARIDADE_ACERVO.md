# Plano de conclusão — paridade entre acervo visitante e autenticado

> Documento de execução para o agente responsável pelo repositório.
> PR de trabalho: #65 — `feature/library-parity-contract`
> Base atual: `main`
> Repositório: `PatryckDiasDelfes/meu_acervo-2.0`

## 1. Objetivo

Concluir a equivalência funcional entre o acervo visitante (persistência local) e o acervo autenticado (persistência remota protegida), sem criar uma segunda tela de cadastro e sem perder dados existentes.

**Regra central:** `BookFormPage` já é compartilhado pelos dois modos. Não criar outra tela, fluxo paralelo ou duplicação de regras. Corrigir as diferenças nos serviços, controllers, adaptadores, contratos e sincronização.

O estado local/offline deve continuar utilizável. A autenticação não pode substituir silenciosamente o acervo local nem apagar dados da conta.

## 2. Estado conhecido no início

- PR #65: aberta, draft, branch `feature/library-parity-contract`, head conhecido `ab4546b52e9424a3c37fe2e21377c5f7b5eff0be`.
- CI da PR #65 no run [#52000854734](https://github.com/PatryckDiasDelfes/meu_acervo-2.0/actions/runs/52000854734): todos os seis jobs concluídos com sucesso — arquitetura, fluxo de catálogo, Flutter, Supabase, secrets e API.
- No job Flutter: formatação, análise estática, bateria completa de testes, regressão de navegação/consultas, Android App Bundle release unsigned e Web release passaram.
- Build Android debug e publicação do APK de homologação foram ignorados intencionalmente. Não gerar/publicar APK nesta etapa.
- CI verde valida o commit testado; **não** comprova, por si só, os itens de aceite ainda abertos abaixo.
- A PR #65 permanece draft e não está liberada para merge. O head/base precisam ser atualizados e revalidados se houver novos commits.

## 3. Restrições obrigatórias

1. Não fazer merge de nenhuma PR, não alterar `main`, não fazer deploy e não publicar APK.
2. Trabalhar na branch `feature/library-parity-contract`, respeitando a base da PR #65. Não reescrever histórico compartilhado.
3. Antes de alterar arquivos, inspecionar implementação, migrations, schema real, contratos REST/OpenAPI, RLS/grants e testes existentes. Não presumir nomes de tabelas, colunas ou políticas.
4. Preservar compatibilidade com snapshots locais antigos e dados existentes.
5. Não inferir `workId` canônico a partir de provedores ISBN externos. Só atribuir quando houver associação interna confiável com `catalog.works`.
6. Não permitir que uma capa pessoal substitua a capa compartilhada da obra/edição, nem perder a referência local da capa pessoal.
7. Um exemplar físico pertence a exatamente um acervo por vez. Transferência deve ser atômica ou ter compensação segura.
8. Conflitos de versão devem ser explícitos; nunca aplicar “last write wins” silencioso em dados divergentes.
9. Não enfraquecer RLS, grants ou validações para fazer testes passarem. Operações privilegiadas devem ter escopo e autorização verificados.
10. Não marcar tarefas como concluídas sem teste reproduzível e evidência (comando, resultado e arquivos cobertos).

## 4. Etapa A — auditoria e matriz de paridade

Primeiro, mapear os fluxos e adaptadores atuais, incluindo persistência local, API, domínio compartilhado e sincronização. Criar/atualizar uma matriz parametrizada para executar os mesmos casos de uso contra os dois adaptadores sempre que o contrato permitir.

Cobrir, no mínimo:

- [ ] Cadastro manual e por ISBN; validações e mensagens de erro equivalentes.
- [ ] Edição de obra/edição/exemplar; preservar IDs e relações existentes.
- [ ] Quantidade de exemplares e invariantes de unicidade.
- [ ] Capa: selecionar, importar, câmera quando suportada, salvar, reabrir, editar e excluir.
- [ ] Estantes: a matriz já cobre criação, movimentação, remoção e destino sem a estante solicitada. Falta validar seleção e renomeação de ponta a ponta.
- [ ] Conservação e metadados de inventário, incluindo controle de versão e conflito obsoleto.
- [ ] Busca, filtros, ordenação e agrupamento com resultados semanticamente equivalentes.
- [x] Transferência entre acervos e entre estantes.
- [ ] Exclusão, lixeira, restauração e idempotência. A matriz cobre arquivar e restaurar o mesmo exemplar.
- [x] Persistência após reinício e funcionamento offline.
- [ ] Importação/exportação e compatibilidade com snapshots antigos. Já passaram a leitura de backups legados e a exportação e restauração de capas pessoais em JSON v3. Falta validar os demais formatos e fluxos de exportação.

Para cada caso, verificar estado final persistido, não apenas a interface. Comparar os resultados normalizados dos dois adaptadores, ignorando apenas campos que legitimamente diferem (por exemplo, timestamps ou IDs gerados por adaptador), com justificativa explícita.

## 5. Etapa B — capas pessoais e compartilhadas

- [x] Identificar o modelo atual de capa compartilhada e de capa pessoal/local.
- [x] Definir precedência de exibição sem sobrescrever o recurso compartilhado.
- [ ] Preservar arquivo/URI local e metadados necessários após edição, exportação, logout/login e sincronização. Já passaram o backup de capas e a retomada de cadastro após reabrir o armazenamento local. Falta a homologação completa em aparelhos.
- [ ] Tratar arquivo ausente, formato inválido, falha de upload/download, permissão negada e conflito.
- [x] Garantir que editar a capa pessoal de um exemplar não altere a capa de outros usuários ou de outras cópias.
- [ ] Adicionar testes unitários, de integração e de regressão para os cenários acima.

Critério de aceite: a capa pessoal continua vinculada ao exemplar correto e a capa compartilhada permanece intacta em todos os fluxos.

## 6. Etapa C — contrato parametrizado dos adaptadores

- [x] Definir o contrato compartilhado de organização e inventário no domínio, independente de Hive, HTTP e Supabase.
- [x] Executar a mesma suíte de contrato contra o adaptador local e o remoto.
- [ ] Cobrir sucesso, validação, ausência de dados, falha de persistência, repetição/idempotência e concorrência.
- [ ] Garantir semântica consistente para cadastro, edição, quantidade, capas, estantes, conservação, inventário, transferência, exclusão e restauração.
- [x] Manter testes específicos de cada adaptador para comportamento técnico que não é compartilhado.
- [ ] Evitar abstrações genéricas sem uso real; manter arquitetura Feature-First e arquivos de página abaixo de 500 linhas.

Critério de aceite: a suíte compartilhada passa nos dois adaptadores e as diferenças inevitáveis estão documentadas, não escondidas por condicionais de tela.

## 7. Etapa D — sincronização sem perda, duplicação ou sobrescrita

Testar os sentidos visitante → conta e conta → dispositivo, incluindo:

- [ ] Conta vazia com acervo visitante preenchido.
- [ ] Conta já preenchida e visitante também preenchido.
- [x] Mesmo exemplar/origem enviado mais de uma vez (idempotência).
- [ ] Livros semelhantes, mas edições/exemplares distintos.
- [ ] Duplicidade real e regra explícita de resolução.
- [ ] Alterações concorrentes no mesmo exemplar.
- [ ] Falha parcial de rede, timeout, retry e retomada.
- [ ] Logout/login, troca de dispositivo e reinício do app.
- [ ] Conflito de exclusão/restauração e transferência.
- [x] Snapshot antigo sem os campos adicionados recentemente.

Requisitos de implementação:

- [x] Operação de incorporação com prévia antes de gravar quando houver risco de conflito.
- [x] Chave de idempotência/origem estável; não deduplicar apenas por título/autor.
- [ ] Transação ou estratégia de compensação para operações compostas.
- [ ] Conflitos apresentados/registrados de modo recuperável; nenhuma sobrescrita silenciosa.
- [ ] Logs sem tokens, dados pessoais desnecessários ou conteúdo sensível.
- [ ] Testes de integração cobrindo falhas e repetição, não apenas o caminho feliz.

Critério de aceite: nenhuma operação de sincronização causa perda, duplicação indevida ou substituição silenciosa; retries são seguros e conflitos podem ser resolvidos sem descartar dados.

## 8. Etapa E — revisão de Supabase, RLS e API

- [ ] Revisar migrations e estado real do schema usado pela API, especialmente joins/colunas de metadados de série e histórico de aquisição.
- [ ] Confirmar ownership e isolamento entre contas em todas as operações de leitura/escrita.
- [ ] Verificar RLS, grants, policies e funções SECURITY DEFINER: menor privilégio, search_path seguro e validação do chamador.
- [x] Testar usuário A tentando ler/alterar dados do usuário B.
- [ ] Testar operações privilegiadas e cenários sem autenticação.
- [ ] Confirmar que a API não confia em user_id enviado livremente pelo cliente quando a identidade deve vir do token.
- [ ] Validar contratos DTO/OpenAPI e compatibilidade de clientes antigos.
- [ ] Não introduzir bypass de RLS nem credenciais privilegiadas no cliente.

Critério de aceite: isolamento entre contas demonstrado por testes negativos e positivos; migrations, API e schema estão consistentes.

## 9. Etapa F — bateria final e evidências

Depois de concluir A–E, executar na branch da PR:

1. Formatação Dart e análise estática.
2. Suíte completa Flutter, incluindo matriz de contrato e regressões.
3. Testes/lint/typecheck da API e verificação OpenAPI.
4. Testes de integração do fluxo de catálogo e isolamento entre contas.
5. Supabase start, db lint e `supabase test db`.
6. Verificações de arquitetura e secrets.
7. Build Android App Bundle release unsigned e Web release.

Não executar build debug para homologação nem publicar APK nesta rodada. Registrar os IDs/links das execuções e confirmar que todos os jobs do commit HEAD terminaram em sucesso. Se algum job falhar, corrigir e repetir a bateria relevante; depois, executar novamente o CI integral no HEAD final.

## 10. Critérios para concluir a PR #65

A PR só pode sair de draft para revisão final quando:

- [ ] Etapas A–E concluídas com evidências.
- [x] Matriz compartilhada passa no visitante, na conta offline e na API autenticada.
- [ ] Capas pessoais e compartilhadas preservadas.
- [ ] Sincronização visitante ↔ conta testada sem perda, duplicação indevida ou sobrescrita silenciosa.
- [ ] RLS/isolamento entre contas aprovado.
- [ ] CI integral verde no HEAD final. A execução do commit `8ee8548d` passou. A execução de `d801c5a2` foi interrompida no Flutter pela formatação. O resultado de cada SHA consta no [histórico da branch](https://github.com/PatryckDiasDelfes/meu_acervo-2.0/actions/workflows/ci.yml?query=branch%3Afeature%2Flibrary-parity-contract).
- [ ] Documentação e descrição da PR atualizadas com resultados e limitações.
- [ ] Revisão final do diff confirma ausência de mudanças não relacionadas.

Mesmo após esses critérios, **não fazer merge** sem autorização explícita do proprietário do projeto.

## 11. Base atual da PR

| PR | Base | Head | Situação observada |
|---|---|---|---|
| #62 — V5 | `main` | `V5` | fechada |
| #63 — F2 | `V5` | `feature/edicao-massa-f2` | fechada |
| #64 — F3–F5 | `feature/edicao-massa-f2` | `feature/series-collections-f3` | fechada |
| #65 — paridade | `main` | `feature/library-parity-contract` | aberta, draft |

A pilha acima é histórica. A revisão atual da #65 compara diretamente com `main`. Conferir o diff e os checks no SHA exato antes de avaliar qualquer publicação. O merge depende de autorização explícita.

## 12. Relatório obrigatório ao terminar

O agente deve devolver:

- Resumo das alterações e commits criados.
- Arquivos alterados por etapa.
- Matriz de testes executada, com comandos e resultados.
- Evidências de sincronização, idempotência, conflito e isolamento RLS.
- Link e SHA do CI integral no HEAD final.
- Pendências remanescentes, riscos e justificativas.
- Confirmação explícita: nenhuma PR mesclada, `main` não alterada, nenhum deploy e nenhum APK de homologação publicado.

## 13. Entrega incremental de capas e matriz

- A API mantém capas privadas por exemplar, com chave separada da capa de edição e leitura autorizada pela propriedade do exemplar. Os arquivos entram na exportação ZIP da conta. A edição da capa compartilhada continua no fluxo do catálogo.
- Editar um exemplar conectado grava nesse recurso. A lista e os detalhes consultam primeiro a capa individual e usam a capa existente da edição como fallback. O cache local segue o isolamento da conta.
- A matriz parametrizada executa cadastro de duas cópias, busca normalizada, conservação com conflito de estado obsoleto, movimentação sem duplicação, lixeira, restauração e reabertura contra visitante e adaptador autenticado offline. A CI mantém os testes específicos da API autenticada e do Supabase.
- A incorporação devolve a correspondência entre o ID de origem e o exemplar da conta. Depois de confirmar o lote, o app envia somente capas referenciadas como pessoais e preserva qualquer capa individual já existente. Uma falha mantém a imagem no visitante e orienta repetir no mesmo acervo.
- Edições de capa na conta usam a fila persistente do acervo. O app mostra a imagem pendente e resolve o ID de um exemplar criado offline antes de enviar. A edição explícita da capa requer a versão observada pelo aparelho e abre revisão quando há divergência.
- A matriz também cobre criação e persistência de estantes. A cobertura posterior de cadastro por ISBN e histórico financeiro consta na seção 15. A validação em aparelhos físicos permanece aberta. A CI deve validar esta rodada no SHA publicado.


## 14. Conflito de capas e remoções

- A API compara a versão da capa individual sob o mesmo lock de gravação e remoção. Alterações obsoletas recebem conflito. A fila conserva os dados locais até a escolha entre manter a capa da conta e aplicar a própria alteração. Uma edição iniciada sem versão conhecida exige revisão se o estado do servidor divergir.
- O editor compartilhado permite remover a capa pessoal. No visitante, remove a referência do exemplar. Na conta, a remoção entra na fila, usa a mesma verificação de versão e deixa as capas de edição e de outros exemplares disponíveis.
- A tela Organizar permite remover uma estante nos dois modos. A confirmação explica que os exemplares ficam no mesmo acervo, sem estante. A migração `20261227180000_remove_shelf.sql` desfaz apenas os vínculos de localização quando a estante é excluída. A migração precisa preceder a publicação da API que usa essa operação.
- A validação inclui conflito com duas versões, tentativa de alteração de outra conta, remoção idempotente, preservação de exemplares e reabertura da fila offline. Permanecem pendentes a validação em aparelhos físicos e os demais cenários de paridade das seções 4 a 8.


## 15. Matriz de cadastro, estantes, histórico e backups

| Cenário | Evidência na matriz Flutter |
|---|---|
| Cadastro manual e por ISBN | Em ambos os modos, confirma cadastro manual sem ISBN, criação quando falta correspondência interna, agrupamento de ISBN-10 e ISBN-13 equivalentes, quantidade e reabertura. O adaptador autenticado offline usa a mesma resolução de edição que o formulário conectado. |
| Movimentação entre estantes | Confirma a mudança dentro do mesmo acervo, rejeita origem obsoleta, mantém o exemplar na estante correta após reabrir e preserva o exemplar ao remover a estante. |
| Histórico financeiro | Confirma dois lançamentos, cada um com valores e moedas de compra e avaliação, além dos valores atuais após reabrir. O visitante armazena mensagens e a conta armazena eventos estruturados. |
| Backups antigos | Importa JSON visitante v1 sem moedas e sem identidade editorial nova. Migra snapshot Hive da conta sem lista de estantes para o SQLite protegido, preservando valores e fila após reabrir. O teste da API também importa um backup sem campos de moeda. |

A matriz local roda com `flutter test test/features/collection/library_adapter_contract_test.dart`. O cenário autenticado está documentado na seção 16. Continuam abertas a validação física e a comparação dos demais casos da seção 4, como falhas de provedores de ISBN no aparelho e filtros de todas as telas.


## 16. Validação autenticada e pendências

- A mesma matriz de cadastro, busca, histórico BRL/USD, conservação, movimentação, lixeira, restauração e remoção de estantes roda nos modos visitante, conta offline e API autenticada. Cada modo também recupera seu formato de backup antigo. No servidor, o JSON de transferência v1 conserva a identidade de origem em reenvios.
- A API usa login real no GoTrue descartável e o NestJS atende por HTTP. A reabertura no modo conectado recria o cliente e relê o estado persistido no Postgres. O reenvio da mesma transferência é idempotente na API. Os adaptadores locais sinalizam origem obsoleta. Os três inspecionam o destino e confirmam a existência de um único exemplar.
- Para reproduzir a etapa de CI, use o Compose local de `tooling/dev`, aplique as migrações de `apply-post-auth-migrations.sh`, carregue o `.env` local, compile a API com `npm --prefix apps/api run build` e execute `node tooling/dev/run-library-contract.mjs` após preparar as dependências Flutter. O script recusa serviços fora do loopback.
- A [CI integral anterior no SHA `c4aac7ea`](https://github.com/PatryckDiasDelfes/meu_acervo-2.0/actions/runs/52178024764) passou, inclusive Android release unsigned e Web. A nova matriz deve ser confirmada no SHA atual pelo job `fluxo-catalogo-acervo`.
- Pendências de aceite: câmera e sincronização real em dois aparelhos, logout/login e rede instável, equivalência visual das mensagens e dos filtros, edição de vínculos entre obra e exemplar e revisão ampliada de permissões e compatibilidade. Antes de publicar a remoção de estantes, confirmar a migração correspondente no ambiente de destino.

## 17. Capa manual no cadastro autenticado

- O formulário compartilhado envia a imagem ao recurso privado de cada exemplar confirmado pela incorporação, assim como a edição. Em cadastros de várias cópias, cada exemplar recebe sua própria capa. A edição e os exemplares cadastrados anteriormente conservam suas capas.
- Se o envio parar após confirmar o cadastro, o diálogo informa quantas capas ficaram pendentes. Uma nova tentativa reaproveita os mesmos IDs de origem e preenche apenas capas ausentes, preservando mudanças feitas após o primeiro envio.
- A matriz autenticada testa o cadastro de dois exemplares da mesma edição, a falha no segundo upload, o reenvio sem duplicação e a preservação da capa da edição, de um exemplar anterior e de uma capa individual atualizada entre tentativas.

## 18. Backup, retomada e contrato de organização

| Ponto | Comportamento |
|---|---|
| Backup visitante | Arquivos com imagens pessoais usam JSON v3, com a capa vinculada ao ID do exemplar no mesmo bloco de integridade. A importação mantém a leitura de JSON v1/v2 e nunca troca a capa de um exemplar que já está no acervo. Exportações grandes continuam divididas em partes. |
| Retomada de capas | O cadastro autenticado grava no armazenamento local da conta a imagem, o destino, o identificador da operação e a edição resolvida antes dos envios. Ao reabrir **Adicionar livro**, o app retoma o mesmo cadastro. O reenvio usa os mesmos IDs e preserva as capas que já foram gravadas. É possível descartar a pendência após confirmação. |
| Estante ausente | A organização resolve a estante a partir do acervo de destino. Se o nome não estiver disponível, o exemplar continua no destino como **Sem estante**. Os testes conferem o estado persistido nos três modos. |
| Contrato compartilhado | O contrato de organização, a leitura de exemplares para inventário e os dados da edição ficam no domínio, sem dependência de Hive ou HTTP. Visitante e conta implementam o mesmo contrato de estantes, movimentação, conservação e metadados de série. A camada de tela usa as mesmas operações para os dois modos. |

A [CI integral de `8ee8548d`](https://github.com/PatryckDiasDelfes/meu_acervo-2.0/actions/runs/52184476844) passou nos seis jobs, com 483 testes Flutter, 34 testes da API e 8 da matriz autenticada na validação local da rodada. O cenário autenticado reabre o armazenamento de rascunhos após falhar o segundo envio de capa e confirma que a retomada usa os mesmos exemplares e a mesma edição, sem duplicar nem sobrescrever capas. A validação em aparelhos físicos e a revisão ampliada de permissões continuam abertas.

## 19. RLS e compatibilidade com clientes antigos

- O inventário de clientes antigos pode ser gravado sem versão quando a série enviada corresponde à versão atual ou ainda não há metadados versionados. Uma série divergente recebe conflito e os valores não são gravados parcialmente. O cliente offline usa a mesma regra e conserva a moeda atual se o payload não a informar.
- A migração `20261229120000_limit_copy_series_update.sql` restringe o grant de atualização a série, volume, total, versão e data. As chaves de proprietário e exemplar ficam fora do grant. O histórico continua apenas legível e gravável por inserção para o papel da API. O health check verifica os grants por coluna e a permissão de remoção de estantes.
- A suíte de segurança verifica permissões efetivas dos papéis cliente, inclusive privilégios herdados, públicos e por coluna. Os testes autenticados confirmam que outra conta não lê metadados nem histórico e que sua tentativa de alterar uma série afeta zero linhas. A API rejeita identidade fornecida no payload e gravações sem sessão. Também há testes para os formatos anteriores de leitura, transferência, moeda e capas.
- Os testes usam banco local descartável. Antes de publicar a API, confirmar no ambiente de destino as migrações de metadados de série, remoção de estantes e grants por coluna. A homologação com binários antigos e aparelhos físicos permanece aberta.

## 20. Cadastro com editora e capa na API de homologação

- A API antiga retorna HTTP 400 ao receber `publisher` no item da incorporação. O cadastro conectado salva primeiro a editora na edição. Quando o servidor rejeita especificamente esse campo, o app repete a mesma operação com os mesmos IDs sem repetir a editora no item. A transferência do acervo visitante conserva seu contrato e outros erros retornam normalmente.
- A capa manual é vinculada ao exemplar. Se o servidor não devolver o ID do exemplar, a capa fica pendente no rascunho da conta. Em uma API compatível, a retomada envia somente capas ausentes.
- A matriz autenticada confere a editora após reler os exemplares no servidor, a capa privada por exemplar, a recuperação após falha no upload e a ausência de duplicatas.
- Para gerar o APK, use **APK Android** na branch `feature/library-parity-contract` com modo `autenticado`. O workflow usa as variáveis do ambiente `homologacao` e verifica a prontidão da API e a presença da rota autenticada de capas antes de empacotar. O teste de aceitação no Android é cadastrar um livro com editora e capa manual, reiniciar o app e reabrir os detalhes do exemplar.

### Checklist de homologação hospedada

- [ ] Provisionar um projeto Supabase de teste, aplicar as migrações da branch em ordem e provisionar o papel `meu_acervo_backend` com `tooling/supabase/provision-backend.sql`. Confirmar o bucket privado `meu-acervo-covers`.
- [ ] Implantar o código do PR em um projeto Vercel separado. Configurar `SUPABASE_URL`, `DATABASE_URL` com o papel do backend e TLS verificado, e `SUPABASE_STORAGE_SERVICE_ROLE_KEY` nas variáveis privadas dessa API. Se a cadeia TLS exigir CA explícita, configurar `DATABASE_SSL_CA`.
- [ ] Confirmar HTTP 200 em `/health/ready` e HTTP 401 sem sessão na rota `/collection/copies/:copy/cover/version`, com UUID válido.
- [ ] Configurar no ambiente GitHub `homologacao` as variáveis `HOMOLOGACAO_SUPABASE_URL`, `HOMOLOGACAO_SUPABASE_PUBLISHABLE_KEY` e `HOMOLOGACAO_API_BASE_URL`. Gerar o APK no modo `autenticado` e registrar o link da execução.
- [ ] Instalar o APK, entrar com uma conta fictícia e cadastrar um livro com editora e imagem manual. Fechar e reabrir o app, confirmar a editora e a capa do mesmo exemplar e verificar que existe um único registro.
- [x] Executar a matriz autenticada em serviços locais descartáveis e verificar os seis jobs da [CI do PR](https://github.com/PatryckDiasDelfes/meu_acervo-2.0/actions/runs/52300662362).

A [tentativa de gerar o APK](https://github.com/PatryckDiasDelfes/meu_acervo-2.0/actions/runs/52300663176) parou na validação de `SUPABASE_URL` antes do build. A matriz local confirmou o cadastro com editora e capa, incluindo retomada de upload. O aceite no Android depende do APK configurado para os serviços de teste.

### Aceite Android com Supabase local

O workflow **Cadastro Android com API local** monta Postgres e GoTrue descartáveis, aplica as migrações e inicia o NestJS. O APK debug se conecta aos serviços do runner pelo loopback com `adb reverse`. O roteiro usa uma conta e uma capa fictícias, testa o formulário e a importação do arquivo no Android, reinicia o app e verifica na API autenticada se há um único exemplar com editora e capa privada. Esse cenário grava as capas no diretório descartável da API, sem usar o bucket hospedado.

O roteiro fixa o tamanho e a densidade da tela do emulador para preservar a área rolável do formulário. Os campos de título e editora têm identificadores de acessibilidade. O aceite exige uma execução concluída com a editora e a capa privada recuperadas após reiniciar o app, e exatamente um exemplar na conta fictícia.

A [execução de diagnóstico](https://github.com/PatryckDiasDelfes/meu_acervo-2.0/actions/runs/52525764787) preencheu o título e a editora, selecionou a capa e reabriu os detalhes com **Exemplares (1)**. A verificação parou porque **Dados da edição** estava recolhida. O roteiro agora expande a seção antes de conferir a editora e segue para a leitura autenticada da capa privada.

Na [execução seguinte](https://github.com/PatryckDiasDelfes/meu_acervo-2.0/actions/runs/52527642101), o APK mostrou a editora após reabrir e a API autenticada retornou exatamente um exemplar com essa editora. A consulta de capa retornou os bytes da imagem privada. O teste ainda esperava a assinatura PNG/JPEG do arquivo de entrada. A API converte a capa para WebP, então o roteiro agora valida o cabeçalho RIFF/WEBP e o tamanho do arquivo retornado.

- [x] **Aceite Android local concluído.** A [execução no emulador Android API 34](https://github.com/PatryckDiasDelfes/meu_acervo-2.0/actions/runs/52529080041) instalou o APK, cadastrou um livro com editora e capa manual e reiniciou o app. A tela mostrou **Exemplares (1)** e a editora. A API autenticada confirmou um único exemplar com a mesma editora e retornou a capa privada em WebP.
