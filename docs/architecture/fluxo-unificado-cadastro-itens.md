# Fluxo unificado de cadastro de itens do Acervo

**Estado:** aprovado para implementação incremental  
**Branch de implementação:** `feature/unified-book-registration`  
**Referência funcional:** cadastro do visitante (`GuestLibraryPage` + `BookFormPage`)  
**Data:** 21/12/2026

## 1. Decisões de produto

1. O cadastro do visitante é a referência funcional e de experiência para qualquer sessão.
2. Visitante e usuário autenticado devem executar o mesmo fluxo, com os mesmos campos, validações, recursos de identificação, seleção de capa, organização, inventário, quantidade, rascunho e confirmação.
3. A persistência não será compartilhada: visitante continua no armazenamento local visitante; conta autenticada continua no armazenamento local protegido e sincronizável, isolado pelo UUID da conta.
4. Cada exemplar físico pertence a exatamente um acervo por vez. Transferir significa retirar o vínculo anterior e criar o vínculo de destino na mesma operação lógica.
5. Exemplares diferentes da mesma edição podem pertencer a acervos diferentes. A edição bibliográfica continua única quando a identidade for a mesma.
6. A localização física pertence ao exemplar. A estante pertence a um único acervo. Uma estante de outro acervo nunca pode ser atribuída ao exemplar.
7. A ausência de rede não impede o cadastro local autenticado. A sincronização posterior deve preservar a operação e sua identidade.
8. Nenhuma migração pode descartar campos antigos de visitante, histórico de inventário, capa personalizada, rascunhos ou organização.

## 2. Referência funcional que deve ser preservada

O fluxo visitante atual inclui:
- busca por ISBN e preenchimento manual quando a busca falhar;
- leitura/fotografia de capa em plataformas compatíveis;
- seleção de capa local, fontes de capa e pré-visualização;
- título, autor e ISBN;
- quantidade de exemplares;
- escolha do acervo de destino;
- conservação;
- estante/localização;
- dados de inventário: série, volume, total, aquisição, data, valor pago e avaliação;
- validação do inventário;
- rascunho automático, recuperação e gravação ao suspender a aplicação;
- edição de exemplar individual e preservação de capa compartilhada pela edição;
- detecção de duplicidade antes de acrescentar exemplares;
- movimentação de exemplar entre acervos com preservação de identidade e histórico.

A implementação autenticada atual usa um diálogo simplificado de edição/quantidade/estante. Esse fluxo não é equivalente e deverá deixar de ser o ponto de entrada de cadastro.

## 3. Fronteiras arquiteturais

A implementação deve respeitar as camadas já adotadas no projeto:

- **presentation/pages:** composição de tela e navegação; sem regras de persistência ou sincronização.
- **presentation/widgets:** campos e componentes visuais reutilizáveis, sem conhecer Hive, vault, API ou sessão.
- **presentation/controllers:** estado do formulário, coordenação de etapas, validação de interação e recuperação de rascunho.
- **domain/entities e domain/value_objects:** dados tipados do formulário e regras invariantes independentes de Flutter.
- **domain/repositories:** contratos de cadastro, organização, capas e rascunhos.
- **data/datasources:** adaptação dos formatos visitante e autenticado, armazenamento local, cofre, fila e API.
- **data/repositories:** orquestração de operações, idempotência e persistência.

O formulário não deve importar `GuestLibrary`, `OfflineLibrary`, Hive, Supabase ou tipos de sessão. Os adaptadores podem depender de suas implementações concretas; a apresentação depende somente de contratos e modelos neutros.

## 4. Contrato de cadastro

O contrato de domínio deve representar, no mínimo:

- identidade bibliográfica: título, autor(es), ISBN e metadados disponíveis;
- origem dos metadados: catálogo, fonte externa ou entrada manual;
- capa selecionada e origem da capa;
- acervo de destino;
- estante/localização e posição, quando informada;
- quantidade (1–1.000, conforme política já existente);
- conservação por exemplar;
- inventário por exemplar, incluindo série/volume, aquisição, data, valor pago, avaliação e histórico;
- identidade do exemplar em edição;
- identificador estável da operação para reenvio idempotente.

Não converter silenciosamente dados ausentes em dados confirmados. A UI pode sugerir valores, mas a decisão de destino deve ser explícita quando houver troca de acervo.

## 5. Identidade e duplicidade

- ISBN válido normalizado é a primeira chave de correspondência da edição.
- Sem ISBN, a aplicação deve apresentar possíveis correspondências por título/autor e pedir confirmação; não fundir automaticamente obras homônimas.
- Se a edição já existir no acervo selecionado, a ação primária será adicionar exemplares à edição existente.
- Se a edição existir no catálogo global, reutilizar sua identidade.
- Se não existir, o adaptador autenticado deverá criar uma edição privada pelo fluxo de contribuições já autorizado, e então registrar os exemplares.
- O cadastro visitante preserva sua compatibilidade com snapshots legados e sua chave de edição atual até existir migração explícita e testada.

## 6. Organização e transferência

Invariantes obrigatórias:
- cada exemplar tem um único `collection/acervo` atual;
- estante, se informada, deve pertencer ao acervo atual;
- movimentação deve atualizar acervo e estante como uma operação indivisível do ponto de vista do domínio;
- falha de validação, persistência local ou enfileiramento não pode deixar o exemplar nos dois acervos nem em nenhum;
- movimentação de exemplar emprestado deve respeitar a regra de empréstimos existente;
- histórico registra origem, destino, localização anterior/nova e data;
- transferência offline gera operação estável e idempotente;
- conflitos de sincronização não podem aplicar a mesma transferência duas vezes;
- posição e etiqueta são atributos do exemplar, não da edição.

## 7. Plano de execução

### Fase A — caracterização e contratos
- mapear todos os campos e callbacks do formulário visitante;
- criar modelos/contratos neutros para o formulário;
- criar testes de caracterização para cadastro, edição, rascunho, duplicidade e movimentação;
- manter o formato persistido existente.

### Fase B — extração do formulário canônico
- extrair os campos e seções do formulário visitante para widgets reutilizáveis;
- fazer a página visitante consumir os novos componentes sem alteração comportamental;
- remover dependência de tipos concretos de persistência da camada visual;
- manter os recursos de capa e leitura de ISBN.

### Fase C — adaptador autenticado
- adaptar o contrato ao armazenamento local protegido e ao catálogo/contribuições;
- reutilizar a mesma apresentação;
- criar/identificar edição e registrar cópias com metadados de exemplar;
- persistir rascunho no escopo correto da conta/dispositivo;
- preservar funcionamento offline e fila de sincronização.

### Fase D — organização
- alinhar o modelo de estantes e posições entre visitante e conta;
- assegurar estante vinculada ao acervo;
- unificar a operação de transferência e o histórico;
- manter compatibilidade com dados antigos.

### Fase E — validação e remoção de legado
- testes unitários de domínio e controllers;
- testes de repositório para visitante e conta;
- testes de widget comparando campos/validações;
- testes de integração para offline, sincronização, conflitos, troca de conta e transferência;
- builds Android e Web;
- só então remover os diálogos simplificados antigos e código duplicado.

## 8. Critérios de aceite

- [ ] Mesma composição funcional do formulário visitante para visitante e autenticado.
- [ ] Nenhum campo ou recurso do visitante foi perdido.
- [ ] Mesmo limite e validação de quantidade.
- [ ] Capa personalizada é persistida e recuperada em ambos os modos.
- [ ] Dados de inventário e conservação permanecem associados ao exemplar correto.
- [ ] Rascunhos são isolados por identidade e recuperados sem cruzar contas.
- [ ] Duplicidade não cria edições indevidas.
- [ ] Um exemplar só pode pertencer a um acervo.
- [ ] Transferência preserva identidade, inventário, histórico e localização válida.
- [ ] Falha offline/rede não perde cadastro confirmado localmente.
- [ ] Reenvio da fila não duplica edição, exemplar ou transferência.
- [ ] Dados legados do visitante e da conta continuam legíveis.
- [ ] Testes e builds Android/Web aprovados.

### Etapa 2 — adaptador do fluxo visitante

**Estado:** implementado; execução de testes ainda pendente.

- Criado `GuestBookRegistrationAdapter` na camada de dados do visitante para traduzir `GuestCopy` e `Inventory` para o contrato neutro e vice-versa.
- O adaptador não acessa Hive nem altera a persistência. `GuestLibrary` continua responsável por salvar, mover, gerar IDs e registrar histórico.
- O `BookListController.save` agora converte o resultado legado do formulário para `BookRegistrationDraft` antes de chamar o mesmo método de persistência de sempre.
- O mapeamento preserva título, autor, ISBN, destino, estante, quantidade, conservação, inventário, histórico, bytes da capa e identidade do exemplar.
- Mantidos o argumento de ID legado do salvamento, o comportamento de rascunho, a limpeza condicional, a seleção do acervo de destino e a geração de IDs pelo armazenamento.
- Adicionados testes de mapeamento, ida e volta dos campos e preservação da convenção de ID vazio para novos exemplares.

**Limite intencional:** o formulário visitante e o record `BookEdit` continuam compatíveis com seus consumidores atuais. O adaptador foi ligado na fronteira do controlador sem substituir a tela nem alterar o formato persistido.

**Validação:** testes ainda não executados; não há aprovação de build/análise estática nesta etapa.

## 9. Registro de implementação

### Etapa 1 — contrato inicial e política compartilhada

**Estado:** implementado na branch; validação automatizada ainda pendente.

- Criado `catalog/domain/book_registration_policy.dart` como fonte única dos limites e da validação de quantidade.
- `collection/domain/registration_policy.dart` permanece como fachada compatível, delegando à política compartilhada.
- O formulário visitante passou a consumir diretamente a mesma política, preservando limites e mensagem de validação.
- Criado `catalog/domain/entities/book_registration_draft.dart`, modelo neutro para transportar dados de cadastro/edição sem dependência de persistência ou sessão.
- Criados testes unitários para limites inclusivos, valores inválidos e rejeição no parse.
- Não houve alteração de migrations, RLS, grants, funções, tabelas ou dados Supabase.
- Não houve substituição da tela visitante nem remoção do fluxo autenticado antigo.

**Ainda não concluído nesta etapa:** o modelo neutro ainda não substituiu o record de retorno do formulário visitante nem está ligado aos adaptadores de persistência. Essa ligação exige mapear e testar todos os consumidores do retorno e os formatos de capa/inventário antes de mudar contratos existentes.

**Validação:** os arquivos foram gravados na branch e precisam de execução local de `flutter test`, análise estática e builds Android/Web. Até esses comandos serem executados, a etapa não deve ser considerada aprovada.

### Etapa 3 — auditoria e adaptador de preparação autenticado

**Estado:** adaptador de mapeamento criado; integração de persistência deliberadamente pendente.

#### Modelo autenticado confirmado na auditoria

- Edition representa a identidade bibliográfica: id, workId, categoria, rótulo editorial, título, autor, ISBN e metadados editoriais.
- Copy representa o exemplar físico, mas atualmente expõe apenas id, ordinal, quantity, edition e shelf.
- A criação de exemplares usa collection/acervos/{acervo}/registrations/{registrationId} com editionId, quantity e initialShelf.
- A localização é validada por ID de estante e pelo acervo de destino; o nome exibido no formulário visitante precisa ser resolvido para o ID autenticado.
- Conservação e inventário são gravados por exemplar em uma operação separada (copies/{copyId}/inventory/{recordId}), não no objeto Copy.
- A capa é associada à edição, não ao exemplar. O armazenamento local do OfflineLibrary usa o cofre da conta e tem retenção local limitada; não é correto tratá-lo como campo do exemplar ou afirmar que bytes enviados ao cofre já foram sincronizados remotamente.
- A fila offline cria primeiro os exemplares e reconhece seus IDs remotos depois. Operações posteriores podem resolver IDs locais, mas cadastro e gravação de inventário são comandos distintos.

#### Matriz de mapeamento e limites

| Campo neutro | Destino autenticado | Resultado |
|---|---|---|
| destinationId | collectionId | Direto |
| edição selecionada | Edition.id | Exige edição existente; título/autor/ISBN digitados permanecem no plano e divergências exigem revisão |
| operationId | registrationId | Direto; fallback explícito fornecido pelo coordenador |
| quantity | comando registrations | Direto, política compartilhada 1–1.000 |
| shelf (nome) | ID em shelfOptions | Resolvido por nome; rejeita estante ausente/estranha ao acervo |
| editingCopyId | identidade de um Copy | Preservada; edição exige quantidade 1 |
| condition + inventory | comando separado copies/{id}/inventory | Preparados por exemplar, não fazem parte de Copy |
| coverBytes | armazenamento de capa da edição | Bytes mantidos no plano; gravação ainda não executada |
| metadataOrigin | metadado de Edition | Preservado como informação do plano; não reescreve edição existente |
| inventory.history | sem campo equivalente confirmado no comando atual | Preservado no plano; persistência não aprovada |

#### Implementação

- Criado collection/data/authenticated_book_registration_adapter.dart.
- O adaptador produz um AuthenticatedRegistrationPlan, sem executar comandos, abrir cofre, importar GuestLibrary ou alterar OfflineLibrary.
- O plano mantém edição, título/autor/ISBN digitados, sinalização de divergência bibliográfica, acervo, identidade idempotente, quantidade, ID de estante, metadados do exemplar, bytes de capa e origem dos metadados.
- A resolução de estante falha explicitamente quando o nome não existe nas opções do acervo de destino ou quando o nome é ambíguo.
- A edição de exemplar exige quantidade 1, evitando que uma ação de edição individual seja convertida em cadastro em lote.
- Criados testes para mapeamento, inventário/histórico, capa, estante vazia, estante inválida, identidade de edição e quantidade inválida.

#### Bloqueios identificados antes da integração

1. O endpoint atual de inventário remove history antes de enviar o comando. O adaptador mantém o histórico no plano, mas não o envia nem o descarta silenciosamente. É necessária uma decisão de compatibilidade/persistência antes da integração.
2. Cadastro de exemplares e gravação do inventário são comandos separados. Ainda não há garantia de atomicidade entre ambos; a integração precisa definir recuperação/repetição idempotente e estado parcial em caso de falha.
3. O armazenamento local de capa e o repositório remoto de capas têm contratos diferentes. A persistência dos bytes deve ser integrada pelo repositório correto, sem supor que storeCover sincronize a capa.
4. BookRegistrationDraft não contém os campos completos necessários para criar uma nova Edition privada (workId, categoria e rótulo editorial, entre outros). Por isso, o adaptador exige uma Edition já identificada e não inventa uma criação bibliográfica incompleta.
5. O fluxo autenticado atual não possui um contrato completo de rascunho equivalente ao visitante. O isolamento por conta/dispositivo precisa ser implementado antes de declarar paridade.

**Validação:** os testes do adaptador foram adicionados, mas não executados neste ambiente. Não houve análise estática, formatação automática ou builds Android/Web. Nenhuma alteração de banco, migration, RLS, grants ou dados Supabase foi feita.


### Etapa 4 — coordenação do cadastro autenticado e recuperação de falhas

**Estado:** núcleo de orquestração implementado; testes adicionados, execução pendente; integração com os gateways reais ainda pendente.

#### Contratos confirmados no backend

- PUT registrations cria a registration e todos os copies em uma única transação SQL. O identificador da registration é idempotente: repetir o mesmo identificador com acervo, edição e quantidade iguais retorna os mesmos copyIds; reutilizá-lo com dados diferentes resulta em conflito.
- PUT inventory/{id} grava acquisition_history, item_condition_history e item_valuations dentro da mesma transação. O ID do registro é idempotente por exemplar.
- PUT catalog/editions/{edition}/cover grava a capa privada da edição, normaliza a imagem para WebP e aplica limite configurado pelo backend.
- Não existe uma transação única que abranja registration, inventários de vários exemplares e armazenamento externo da capa. A coordenação deve expor progresso parcial, não prometer atomicidade inexistente.

#### Implementação

- Criado collection/data/authenticated_registration_coordinator.dart.
- A coordenação cria os exemplares uma única vez, valida o recibo de IDs e persiste o inventário individualmente para cada exemplar.
- Edição de exemplar existente não chama o endpoint de criação de registration.
- Cada inventário recebe uma chave UUID v5 determinística baseada na registration e no exemplar. Repetir a execução com a mesma identidade reutiliza as mesmas chaves.
- A capa é enviada uma única vez, associada à Edition, depois da conclusão dos inventários.
- Divergência entre os dados bibliográficos digitados e a Edition selecionada bloqueia a execução antes de qualquer operação durável.
- Falhas retornam estágio, registrationId, IDs dos exemplares e IDs cujo inventário foi confirmado. Isso permite retomar sem criar outra registration.
- O coordenador exige confirmação explícita de que o histórico textual do inventário foi persistido. Se o gateway não confirmar essa persistência, o exemplar não é contabilizado como concluído.

#### Testes adicionados

- Sequência de criação, inventário para todos os exemplares e capa única.
- Edição de um exemplar sem nova registration.
- Bloqueio prévio por divergência bibliográfica.
- Falha parcial no inventário e estabilidade das chaves na repetição.
- Falha da capa após inventários concluídos.
- Recibo inconsistente de IDs.
- Rejeição explícita quando o gateway não confirma o histórico textual.

#### Limites e decisão de integração

- O endpoint atual InventoryInput não aceita o campo history. O histórico importado é consultado a partir de imported_copy_payloads, tabela vinculada a registros de importação e não a novas registrations comuns.
- Portanto, ainda não existe gateway legítimo capaz de confirmar historyPersisted para um cadastro novo. O coordenador bloqueia a conclusão nesse caso em vez de descartar o histórico.
- O contrato de gravação de capas já existe no backend, mas o repositório Flutter atual só implementa load. A integração deverá adicionar gravação com o endpoint privado e enfileiramento offline compatível.
- O núcleo de coordenação ainda não está ligado ao formulário autenticado nem ao OfflineLibrary. Não foi alterado o fluxo atual de cadastro e não há mudança de comportamento em produção nesta etapa.
- A próxima integração deverá adicionar persistência do histórico textual com isolamento por owner e RLS, adaptar a fila offline para manter ordem registration → inventory por exemplar → cover, e só então conectar o controller/formulário.

**Validação:** testes do coordenador foram adicionados, mas não executados neste ambiente. Não houve flutter test, flutter analyze, dart format ou builds Android/Web. Nenhuma migration, política RLS, grant ou dado remoto foi alterado nesta etapa.


### Etapa 5 — persistência de histórico, capa e gateway autenticado

**Estado:** contratos de API e fila offline implementados; testes adicionados; execução e validação de ponta a ponta pendentes. O formulário/controller autenticado ainda não foi conectado ao gateway.

#### Decisões confirmadas na auditoria

- `collection.acquisition_history` já possui FK composta `(copy_id, owner_id)` para `collection.copies(id, owner_id)`, RLS habilitada e política de proprietário para o papel interno `meu_acervo_api`. A Etapa 5 adicionou a coluna dedicada `history jsonb`; a coluna `note` existente foi preservada.
- `collection.copy_locations` possui `owner_id` com default baseado em `meu_acervo.account_id`, RLS habilitada e política de proprietário. O papel `meu_acervo_api` tem SELECT/INSERT.
- A tabela `collection.imported_copy_payloads` permanece dedicada aos payloads importados; não foi reutilizada para novos cadastros.
- O endpoint privado de capa já existia em `PUT catalog/editions/{edition}/cover`; faltava o método de gravação no contrato Flutter.

#### Implementação

- Criado `collection/inventory-history.ts` na API para serializar e decodificar o array textual da coluna dedicada `acquisition_history.history` (JSONB), sem reaproveitar nem sobrescrever a coluna `note`.
- `InventoryInput.history` agora é opcional, limitado a 100 entradas de até 500 caracteres cada.
- `saveInventory` grava o histórico JSONB na mesma transação do evento de aquisição, condição e avaliação. A repetição do mesmo ID de operação valida exemplar, dados de inventário, condição, avaliação e histórico; não confirma silenciosamente uma repetição incompatível.
- A consulta individual, a listagem de inventário e `syncPage` devolvem o histórico. Para exemplares antigos, a leitura mantém fallback para `imported_copy_payloads`.
- `RegistrationInput` aceita `initialShelf`; a API valida que a estante pertence ao acervo e cria as localizações dos exemplares no mesmo contexto autenticado.
- `CoverRepository` agora define `save`; `RestCoverRepository` envia bytes em base64 ao endpoint privado existente e preserva o cache local como operação auxiliar.
- `OfflineLibrary` aceita gravação de capa como comando da fila e mantém o payload na persistência local da conta. No Android, o cofre usa AES-GCM; no Web, permanece o fallback Hive já existente, que não oferece a mesma proteção criptográfica. Uma cópia de capa só é armazenada no cache do cofre quando cabe no limite local de 256 KiB. A fila envia registration, lote opcional de estante, inventário por exemplar e capa em ordem.
- A criação offline retorna IDs locais para o coordenador. Após a confirmação remota da registration, a fila associa os IDs reais e resolve esses IDs nas operações dependentes.
- `OfflineLibrary.withQueuedCommands` mantém a sincronização suspensa durante a execução do coordenador e aguarda uma sincronização anterior terminar. Isso impede que a fila seja esvaziada e o snapshot remoto substitua IDs locais entre registration e inventory.
- Criado `AuthenticatedRegistrationGateway`, conectando o coordenador aos comandos de registration, inventory e cover. A confirmação de histórico offline só ocorre depois de a operação estar gravada na fila local; a proteção criptográfica segue a diferença Android/Web descrita acima.
- O resultado do gateway diferencia conclusão remota de aceitação local: `queued=true` indica que as operações foram gravadas na fila do `OfflineLibrary` e ainda aguardam sincronização.

#### Segurança e impacto no banco

- Foi aplicada e versionada a migration `20261222005255_inventory_history_payload.sql`, adicionando `history jsonb NOT NULL DEFAULT '[]'` e uma constraint que exige array com até 100 entradas. Não foi criada uma tabela paralela.
- A coluna `note` não é alterada. Os registros existentes recebem o default vazio; a política RLS existente continua isolando por `owner_id`. O papel `meu_acervo_api` já possuía SELECT/INSERT na tabela, portanto não foi necessário ampliar grants nem criar política adicional.
- A constraint do banco limita a estrutura a arrays com até 100 entradas; a API valida que cada entrada seja string de até 500 caracteres.
- A estante inicial usa o mesmo contexto de proprietário já aplicado pela conexão `asUser` e a política existente de `copy_locations`.

#### Testes e limitações

- Criado teste Node para serialização, leitura de arrays JSONB, entradas ausentes/malformadas e limites do histórico.
- Criado teste Flutter para a sequência do gateway autenticado, envio do histórico por exemplar e gravação única da capa.
- Esse teste cobre o gateway com API simulada; a execução integrada de fila/offline contra `OfflineLibrary` ainda precisa de validação automatizada específica.
- Os testes Flutter anteriores do adaptador/coordenador continuam presentes; não foi possível executá-los neste ambiente.
- O gateway está implementado, mas ainda não foi conectado ao formulário/controller autenticado. Portanto, a paridade funcional integral entre visitante e autenticado ainda não está liberada.
- A fila preserva operações em ordem e permite retomada, mas registration, inventários individuais e Storage continuam sendo operações remotas distintas; não há atomicidade global entre todas elas. O payload de capa pode permanecer na persistência local do Web sem criptografia, conforme o fallback Hive atual.
- Não foram executados `npm test`, `npm run lint`, `npm run typecheck`, `flutter test`, `flutter analyze`, `dart format` ou builds Android/Web nesta sessão. O CI não foi disparado porque a branch de feature não está entre os gatilhos de push configurados e não foi aberto PR.

## 10. Restrições desta implementação

- Não alterar a `main` diretamente.
- Não alterar migrations, RLS, grants ou funções do banco sem demonstrar necessidade e auditar o impacto.
- Não apagar nem renomear os fluxos antigos antes de paridade comprovada.
- Não migrar a caixa Hive visitante para a conta autenticada.
- Não transformar a tela em uma reconstrução visual que descarte a lógica já existente.
- Cada etapa deve ser pequena, revisável, testável e registrada nesta branch.


### Etapa 6 — controller autenticado e composição do workspace

**Estado:** controller implementado e conectado à composição do workspace; interface completa adicionada na Etapa 7; validação automatizada pendente.

#### Auditoria que orientou a implementação

- O diálogo autenticado atual em `workspace_registration_dialogs.dart` coleta quantidade e, quando disponível, estante.
- O formulário visitante também trabalha com conservação, inventário, histórico textual, capa personalizada, edição de exemplar e outros metadados do exemplar.
- Portanto, usar o diálogo atual para construir um `BookRegistrationDraft` exigiria preencher silenciosamente campos ausentes com valores padrão e perderia dados do contrato de referência. Essa integração foi deliberadamente recusada.

#### Implementação

- Criada a interface `AuthenticatedRegistrationExecutor` na camada de domínio para separar o controller de apresentação da implementação online/offline.
- `AuthenticatedRegistrationGateway` agora implementa essa interface sem alterar seu contrato de persistência.
- Criado `AuthenticatedBookRegistrationController`, que:
  - recebe o `BookRegistrationDraft` completo;
  - confirma que o acervo selecionado corresponde ao destino do draft;
  - resolve estantes pelo ID do acervo de destino;
  - revalida a seleção após operações assíncronas;
  - prepara o plano pelo adaptador autenticado e executa pelo gateway;
  - atualiza a listagem após confirmação remota;
  - não executa refresh remoto após uma operação aceita pela fila offline;
  - expõe estado de execução e erro sem mover regra de negócio para a Page.
- O `WorkspacePageController` agora compõe o controller autenticado com o mesmo `AcervoApi` do workspace e um `RestCoverRepository` conectado ao cache local do `OfflineLibrary`, quando presente.
- O controller é descartado junto ao ciclo de vida do workspace.

#### Testes adicionados

- Preparação de draft completo, resolução de estante e atualização após confirmação remota.
- Recusa de destino diferente do acervo selecionado, sem chamar o executor.
- Preservação do estado local quando o resultado informa `queued=true`.

#### Limite intencional

- O diálogo autenticado existente ainda não fornece os campos necessários para construir o draft completo. Ele permanece no fluxo legado até que a UI equivalente ao visitante seja implementada e validada.
- Não foi alterada a persistência visitante, não houve migração de dados, e não foram removidos os caminhos antigos.
- Não se declara paridade de interface nem conclusão do cadastro unificado nesta etapa.

**Validação:** testes adicionados, mas não executados nesta sessão. Não houve `dart format`, `flutter test`, `flutter analyze` ou builds Android/Web. A implementação permanece na branch de feature e não foi aberto PR.


### Etapa 7 — formulário autenticado conectado ao cadastro unificado

**Estado:** formulário autenticado implementado e conectado ao fluxo de registro do workspace; equivalência funcional parcial; testes e builds pendentes.

#### Implementação

- Criado `AuthenticatedRegistrationFormDialog`, consumindo `BookRegistrationDraft` e sem dependência de `GuestLibrary`, Hive visitante ou persistência visitante.
- O formulário coleta título, autor, ISBN, quantidade, conservação, estante, capa personalizada, origem e data de aquisição, valores pagos/estimados, série, volume, total e histórico textual.
- A capa usa o componente compartilhado `ManualCoverActions` e é encaminhada ao gateway para gravação privada da edição.
- O histórico textual é enviado como lista de linhas no campo `RegistrationInventory.history`; o gateway e a API existentes são responsáveis por persistir esse conteúdo por exemplar.
- A validação monetária usa centavos inteiros e aceita vírgula ou ponto decimal; validação de série/volume mantém os limites do formulário visitante.
- O formulário consulta as estantes do acervo selecionado e o controller revalida o destino antes de executar.
- Divergências entre título, autor ou ISBN digitados e a edição selecionada exigem confirmação explícita. Foi adicionado `bibliographicReviewApproved` ao draft e ao plano para distinguir divergência ainda não revisada de divergência confirmada. A confirmação informa que o cadastro continua vinculado à Edition existente: o endpoint atual não persiste os valores digitados como metadados privados alternativos, e os metadados compartilhados não são sobrescritos.
- O workspace passou a abrir o novo formulário no fluxo de registro. A confirmação de edição duplicada continua permitindo adicionar exemplares adicionais, preservando a regra anterior.
- O ID de operação é UUID gerado no início do envio e reutilizado dentro do draft durante a execução, em vez de derivar uma identidade temporal frágil.

#### Testes

- Adicionado teste do adaptador para aprovação explícita de divergência bibliográfica.
- Os testes anteriores do controller, adaptador, coordenador e gateway permanecem como cobertura de unidade.
- Não foram adicionados testes de widget do novo formulário nesta etapa; a validação visual e de interação permanece pendente.

#### Limites conhecidos

- O formulário autenticado trabalha com o acervo atualmente selecionado. A seleção de outro destino dentro do próprio formulário ainda não foi adicionada; o usuário pode selecionar o acervo antes de abrir o cadastro.
- Os campos título/autor/ISBN permitem conferência, mas o endpoint atual de registration persiste somente o vínculo com `editionId`; quando há divergência confirmada, os valores alternativos não são gravados. A criação de Edition privada precisa de um fluxo de catálogo separado.
- Edição de exemplar existente ainda não está ligada a este formulário. O adaptador/coordenador já suportam identidade de edição individual, mas a tela de detalhes autenticada precisa expor a ação e preencher o draft com os metadados existentes.
- A busca/escaneamento e recuperação automática de rascunho do visitante não foram replicadas ainda.
- A aprovação de divergência mantém os valores digitados no plano, mas não altera a Edition global. O endpoint de registro atual continua vinculando exemplares à Edition existente; se o usuário pretende criar uma edição bibliográfica privada diferente, isso exige o fluxo separado de criação de Edition e não pode ser inferido a partir deste cadastro.
- O novo formulário coleta histórico livre por linhas; ele não reproduz automaticamente eventos de auditoria já gerados por outras operações.
- A UI não é declarada equivalente ao visitante. Paridade completa exige resolver destino múltiplo, edição, recuperação de rascunho, busca/scan e testes de comportamento.

#### Validação e segurança

- Nenhuma migration, política RLS, grant, função ou dado Supabase foi alterado nesta etapa.
- Não houve alterações no formulário visitante nem em sua persistência.
- Testes foram escritos/atualizados, mas não executados. Não houve `dart format`, `flutter test`, `flutter analyze`, builds Android/Web ou execução de CI nesta sessão.
- Nenhum PR foi aberto e nenhum merge foi realizado.


### Etapa 8 — edição de exemplar e destino explícito

**Estado:** fluxo de edição de inventário conectado ao mesmo contrato autenticado; seleção de destino adicionada ao formulário de novo cadastro; testes de controller ampliados; execução automatizada pendente.

#### Edição de exemplar existente

- `InventoryRecordPage` agora oferece a ação **Editar cadastro completo** quando aberta pelo fluxo autenticado de histórico do exemplar.
- A tela recupera os dados pelo endpoint autenticado `GET collection/acervos/{acervo}/copies/{copy}/inventory` e entrega o snapshot ao formulário unificado.
- O formulário preenche conservação, origem, data, série, volume, total, valores e histórico textual com os dados retornados pelo backend.
- Em modo de edição, o título, autor e ISBN ficam somente para leitura: a operação altera metadados do exemplar, não a identidade bibliográfica compartilhada da Edition.
- A edição envia `editingCopyId` e quantidade 1. O coordenador usa o ID do exemplar existente e **não cria uma nova registration**.
- O salvamento utiliza o endpoint de inventário já existente. A API mantém os eventos como registros históricos idempotentes; o formulário não sobrescreve o exemplar nem altera sua localização física.
- A edição da estante e a transferência entre acervos continuam sendo operações separadas, com os fluxos existentes de localização e movimentação.
- O datasource legado `InventoryRecord.save` deixou de remover o campo `history` do payload. Assim, atualizações feitas pela tela histórica antiga também preservam o histórico textual existente, em vez de gravar uma nova versão vazia.

#### Seleção do acervo de destino

- O formulário de novo cadastro agora permite escolher qualquer acervo pertencente à conta, não apenas o atualmente selecionado.
- A lista de estantes é recarregada para o destino escolhido. Uma resposta assíncrona antiga não pode sobrescrever as estantes do destino mais recente.
- A verificação de edição duplicada foi movida para depois da escolha do destino; portanto, a consulta é feita no acervo correto.
- O controller valida a existência do destino na lista de acervos da conta e só atualiza a listagem visível quando o destino cadastrado é o acervo atualmente selecionado.
- A edição de um exemplar existente mantém o acervo de origem fixo. Para mover o exemplar, usa-se a operação de transferência, que altera a propriedade do exemplar em uma única operação no backend.

#### Idempotência e retorno de sincronização

- O formulário mantém o mesmo UUID de operação durante novas tentativas com o mesmo conteúdo, permitindo que registration e inventários idempotentes reconheçam uma resposta perdida.
- Se o usuário alterar o conteúdo depois que uma tentativa já começou, o formulário bloqueia a submissão com outro payload usando a mesma identidade, para evitar uma segunda registration acidental. O usuário deve restaurar os dados originais e repetir a tentativa.
- O resultado do diálogo agora distingue cadastro remoto de operação aceita pela fila offline. As mensagens não apresentam uma operação enfileirada como já sincronizada.
- A identidade de operação ainda vive no estado do diálogo; recuperação após encerramento do aplicativo ou abandono do diálogo durante uma falha parcial depende da futura persistência de rascunhos/recibos de recuperação. Não se declara essa recuperação implementada.

#### Testes e limites

- Testes de controller cobrem destino pertencente à conta diferente do acervo atualmente selecionado, resolução de estantes do destino, edição de um único exemplar e ausência de refresh indevido na tela de origem.
- Novo teste do datasource confirma que o histórico textual é enviado e que uma repetição idêntica reutiliza o mesmo ID de operação.
- Os testes existentes do coordenador já cobrem edição de um exemplar sem nova registration, falha parcial e reuso de IDs determinísticos.
- Não foram adicionados testes de widget para o formulário nem testes end-to-end de movimentação entre acervos nesta etapa.
- A edição completa é acessada a partir da tela de histórico do exemplar. A ação antiga de gerenciamento de localização/empréstimos permanece separada e inalterada.
- Nenhuma migration, política RLS, grant ou dado Supabase foi alterado. O DTO e serviço existentes já aceitam e persistem até 100 entradas de histórico, cada uma com até 500 caracteres.
- Testes, formatação, análise estática e builds continuam pendentes de execução em ambiente com Flutter/Dart. Nenhum PR ou merge foi realizado.


### Etapa 5 — primeira integração da apresentação compartilhada

**Estado:** em andamento; não aprovada como equivalência completa.

- Criado `BookRegistrationFormLayout`, usado pela página visitante e pela página autenticada. Ambas agora compartilham a mesma moldura de página, AppBar e área segura.
- O cadastro autenticado deixou de usar o diálogo compacto e passou a abrir em uma rota de página.
- Extraído `BookIdentityFields` para a camada de apresentação do catálogo; visitante e autenticado consomem o mesmo widget, incluindo validação ISBN, leitor de código e ação de busca.
- O autenticado passou a oferecer busca de ISBN por fontes externas e criação manual de edição privada por `ManualEditionDialog`, mantendo a confirmação bibliográfica e o fluxo de contribuições.
- Extraídos os campos de quantidade, conservação e inventário para widgets compartilhados. Visitante mantém seu `InventoryEditor`; autenticado mantém seu draft e seu executor.
- Seletores de acervo e estante, opções de capa e ações de capa já eram widgets compartilhados e permanecem assim.
- A apresentação compartilhada não importa `GuestLibrary`, `OfflineLibrary`, Hive, Supabase ou tipos de sessão. Os controladores continuam separados.
- Criados testes de widget para a moldura e os campos compartilhados.

**Pendências obrigatórias antes da conclusão:**
- pré-visualização de capa autenticada, seleção por galeria/câmera e leitura OCR da capa foram integradas por serviços compartilhados na camada de catálogo;
- ampliar os testes de equivalência para validar as duas rotas completas e os estados de edição (a composição compartilhada e sua ordem já possuem teste de widget);
- implementar e testar rascunhos autenticados isolados por conta/dispositivo, sem reutilizar o rascunho visitante;
- concluir a execução integral da bateria Flutter e confirmar os testes offline/retomada/sincronização na execução mais recente;
- executar os builds Android/Web após a bateria Flutter; os testes manuais em dispositivos físicos permanecem necessários.

**Validação:** CI acionada para os commits desta etapa; resultados ainda pendentes. Não declarar a etapa aprovada até que a execução mais recente conclua com sucesso.


### Etapa 6 — cobertura de capa e edição de estante

- Os serviços de seleção de imagem, fotografia, OCR e revisão da foto foram movidos para `catalog/data` e `catalog/presentation`. Os caminhos antigos do visitante permanecem como reexports de compatibilidade.
- Visitante e autenticado agora utilizam os mesmos serviços de capa: galeria, câmera, OCR, revisão do texto reconhecido, opções externas e seleção manual.
- A pré-visualização autenticada usa `CoverPreviewsController` e respeita `allowsExternalCover`.
- O formulário autenticado passou a carregar e editar a estante atual do exemplar, normalizando o nome legado para o identificador da estante.
- Os campos de inventário compartilhados preservam o teclado decimal e normalizam os valores antes de atualizar o modelo visitante.
- O wrapper visitante atualiza seus controladores quando recebe outro `InventoryEditor`, preservando a edição e a recuperação.
- Os seletores de acervo continuam bloqueados durante a edição autenticada porque a transferência entre acervos é uma operação transacional separada; não será simulada como simples alteração de metadados.

**Validação pendente:** a execução anterior aprovou formatação e análise estática, mas a bateria Flutter apontou overflow no teste de widget do inventário por falta de rolagem no harness. O teste foi ajustado para usar `SingleChildScrollView`; a nova execução precisa confirmar a correção e concluir os builds. Os jobs Docker continuam sujeitos ao limite externo do registry.
