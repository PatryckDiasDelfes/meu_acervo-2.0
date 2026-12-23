# Guia de implementação · Itens 5 a 11

## Prompt pronto para copiar

```text
Você vai implementar melhorias no Meu Acervo, no repositório PatryckDiasDelfes/meu_acervo-2.0.

O guia completo dos itens 5 a 11 está na branch feature/isbn-relatorio-financeiro, no arquivo docs/implementacao-item-5-armazenamento.md. Atualize as referências remotas e leia o arquivo inteiro. Você pode consultá-lo com:
git fetch origin feature/isbn-relatorio-financeiro
git show FETCH_HEAD:docs/implementacao-item-5-armazenamento.md

Execute um item por vez. Comece pelo item 6 (diagnóstico da sincronização) e depois faça o item 8 (revisão de duplicatas) e o item 11 (câmera em todas as consultas por ISBN). Para os demais, use a ordem 5, 7, 9 e 10, respeitando as dependências indicadas no guia. Use a base indicada em “Como trabalhar” para cada item. A branch do guia serve de referência e pode ser diferente da base do item.

Para cada item:
1. Leia AGENTS.md e as regras aplicáveis de docs/architecture/. Crie uma branch de trabalho a partir da base indicada e confira os arquivos listados no guia.
2. Implemente o fluxo completo e seus critérios de aceite. Reutilize a arquitetura, os componentes e a identidade visual existentes. Separe dados, lógica e interface conforme as convenções do projeto. Use dados fictícios nos testes.
3. Para mudanças de desempenho, siga a seção “Guia rápido de otimização”. Rode os testes focados, a verificação de arquitetura, a formatação, a análise estática e a suíte Flutter completa conforme os comandos do guia. Corrija regressões da alteração. Se alguma checagem ficar bloqueada, informe o comando e a causa.
4. Abra um PR separado em rascunho, com destino à base daquele item. Na descrição, informe o que mudou, como testar e os resultados das verificações. Mantenha todos os PRs sem merge e sem deploy.

Se receber a tarefa de um item específico, faça somente esse item. Se o acesso ou uma dependência impedir a execução, informe o bloqueio concreto.
```

## Como trabalhar

- Execute um item por vez. Use os caminhos e critérios deste guia e leia `AGENTS.md` e `docs/architecture/` antes de editar.
- Priorize os itens 6 e 8. Os itens 5 e 9 são independentes, mas compartilham o armazenamento de EPUBs. Ao combinar os dois, verifique se a limpeza ignora os arquivos de uma importação pendente.
- Para o item 6, parta de `feature/sincronizacao-preferencias-acervo` enquanto o PR #51 estiver aberto. Quando ele for integrado, use a `main` atualizada. Para o item 8, use `feature/isbn-relatorio-financeiro` enquanto o PR #52 estiver aberto. As duas branches têm histórias independentes.
- Para os itens 5, 7, 9 e 10, use a `main` atualizada ou a branch que a pessoa proprietária indicar. Encontre este guia na branch `feature/isbn-relatorio-financeiro`. Se a base escolhida não contiver o arquivo, consulte-o por `git show origin/feature/isbn-relatorio-financeiro:docs/implementacao-item-5-armazenamento.md`.
- Para o item 11, use `feature/isbn-relatorio-financeiro` enquanto o PR #52 estiver aberto. Depois da integração, use a `main` atualizada.
- Crie uma branch de trabalho para cada item. Abra um PR em rascunho apontando para a mesma base usada no desenvolvimento. Na descrição, liste as mudanças, o passo a passo de validação, os resultados dos testes e eventuais limitações. Mantenha o PR sem merge e sem deploy.
- Os caminhos nas tabelas partem de `apps/client/lib/`. Use dados fictícios nos testes e as interfaces existentes da aplicação. Mantenha persistência e I/O na camada de dados, decisões no controller ou serviço de aplicação e apresentação nos widgets. Preserve os formatos antigos de dados e a separação por conta e modo visitante.
- Use os comandos de validação do fim do item 5 em cada entrega. Rode primeiro os testes focados para corrigir regressões rapidamente e depois rode a suíte completa.

## Guia rápido de otimização

1. **Meça antes de editar.** Use Flutter em modo `profile` no Android e o DevTools para investigar. Priorize a abertura a frio até a primeira tela utilizável, a primeira lista do acervo conectado sem cache local e a fluidez da navegação. Meça separadamente o tempo até a primeira lista com cache e o tempo de atualização pela rede.
2. **Corrija o gargalo medido.** Separe custo de rede, leitura local, decodificação de capas e renderização. Se a abertura estiver bloqueada por trabalho secundário, adie esse trabalho. Se a lista estiver lenta, investigue consultas repetidas, renderização dos itens fora da área visível e imagens maiores que as miniaturas. Faça primeiro a menor alteração que resolva a causa.
3. **Preserve a arquitetura e os dados.** Siga `AGENTS.md` e `docs/architecture/`. Mantenha o acervo disponível offline, preserve operações pendentes de sincronização e valide os fluxos de visitante e conta conectada.
4. **Comprove e entregue.** Repita cada cenário ao menos cinco vezes antes e depois usando o mesmo aparelho, volume de dados, estado do cache e condições de rede. Informe a mediana dos tempos e, para travamentos, a quantidade de quadros lentos no mesmo percurso. Rode os testes focados e as verificações completas do guia. Abra um PR em rascunho, sem merge, com os números, o cenário e qualquer medição que tenha ficado pendente. Testes automatizados em modo debug validam comportamento, enquanto os números de desempenho vêm do modo `profile`.

## Item 5 · Configurações de armazenamento

Implemente uma seção **Configurações → Armazenamento** no app Flutter. Ela deve mostrar o espaço ocupado por capas baixadas e arquivos EPUB locais, permitir limpar o cache de capas baixadas e permitir remover o arquivo de um EPUB por vez, depois de confirmação.

Use os componentes, as cores e a tipografia do app. O item é local ao dispositivo e dispensa novas dependências, alterações na API e migrações.

### 1. Localize os pontos de integração

| Arquivo relativo a `apps/client/lib/` | O que reaproveitar |
| --- | --- |
| `features/settings/presentation/pages/settings_page.dart` | Entrada de armazenamento disponível para conta e visitante. |
| `core/router/app_router.dart` | Mesmo identificador de escopo usado em Leitura. Use o ID da sessão ativa ou `offline-epub-preview` sem sessão. Confira o roteador do modo local também. |
| `features/catalog/data/book_cover_resolver.dart` | O box `public_isbn_covers_v1` guarda as capas de fontes externas. É este cache que a limpeza da primeira versão abrange. |
| `features/guest_library/data/guest_library.dart` | As chaves `cover-*` guardam capas escolhidas pelo usuário. Preserve esses dados. |
| `features/collection/data/local/vault.dart` | A tabela `covers` guarda miniaturas privadas da conta para uso offline. Preserve essas miniaturas nesta rodada. |
| `features/epub/data/epub_library_repository.dart` | Ponto para listar EPUBs do escopo ativo, alterar metadados e verificar se um caminho ainda é usado por outro registro. |
| `features/epub/data/epub_binary_store.dart` e os arquivos `_io.dart` e `_stub.dart` | Abstração existente de arquivos. Acrescente a consulta de tamanho nessa camada. |
| `features/epub/data/epub_open.dart` e `features/epub/controllers/epub_library_operations_controller.dart` | Confira o fluxo de arquivo ausente e reaproveite a opção de restaurar o EPUB original. |
| `features/epub/pages/epub_library_page.dart` | Confira como ações de cada livro são executadas. O `remove` atual exclui o registro e o checkpoint. A remoção apenas do arquivo precisa de uma operação separada. |

### 2. Separe o trabalho em três camadas

1. **Dados.** Acrescente as operações de medição e limpeza ao armazenamento que já conhece os caminhos e boxes. Faça os acessos ao Hive e ao sistema de arquivos nessa camada.
2. **Controller.** Coordene o carregamento dos totais, o estado de cada operação, os erros e a atualização depois de uma limpeza ou remoção. Injete as dependências para testar sem usar os arquivos do aparelho.
3. **Apresentação.** Em Configurações, inclua a entrada **Armazenamento**. A tela deve renderizar os dados e pedir confirmação. Use as rotas e a injeção existentes para entregar o controller ao widget. Ao trocar de conta, recrie o escopo e ignore resultados atrasados da conta anterior.

### 3. Meça o armazenamento sob demanda

- Abra os armazenamentos e calcule os totais ao entrar na tela. Preserve o fluxo de inicialização do app.
- Para **Capas baixadas**, some o `lengthInBytes` dos valores válidos do `LazyBox<Uint8List>` do resolver. Itere as chaves e leia uma imagem por vez. Mostre o tamanho do conteúdo armazenado. O tamanho físico do Hive pode incluir espaço ainda reservado.
- Para **EPUBs neste dispositivo**, percorra somente os registros de livro do `EpubLibraryRepository` ativo. Ignore entradas de preferências, checkpoints e a fila de importação. Se houver `storagePath`, consulte o tamanho com `File.length()` na implementação nativa e trate arquivo ausente. Se o conteúdo estiver no próprio registro, conte os bytes de `bytes`. Conte cada caminho físico uma vez no total, mesmo que dois registros o compartilhem.
- No stub sem sistema de arquivos, mantenha disponível a medição dos bytes armazenados no registro. Preserve os imports condicionais.
- Exiba tamanhos legíveis em B, KiB ou MiB. Exiba a seção vazia quando houver zero arquivos e um estado de erro com **Tentar novamente** quando a medição falhar.

### 4. Implemente a limpeza de capas baixadas

1. Mostre **Limpar capas baixadas**, desabilitado durante a operação e quando o cache estiver vazio.
2. Peça confirmação. Informe que as miniaturas de fontes externas poderão ser baixadas novamente. Identifique o total como **Capas baixadas de fontes externas**.
3. Crie a operação pública no resolver para limpar somente o box `public_isbn_covers_v1`. Trate consultas externas em andamento para que uma resposta iniciada antes da limpeza não recoloque bytes automaticamente no box depois dela. Uma consulta iniciada após a limpeza pode salvar normalmente.
4. Atualize o total após o sucesso. Em caso de erro, exiba a falha e ofereça nova tentativa. Preserve capas personalizadas, miniaturas privadas, EPUBs, progresso, anotações, o cofre do acervo e a fila de sincronização.

### 5. Implemente a remoção individual de EPUBs

1. Na seção de EPUBs, mostre o título e o tamanho de cada arquivo local. A ação **Remover arquivo local** deve ficar disponível apenas para registros com conteúdo local. Peça confirmação com o título do livro e explique que o usuário precisará selecionar o EPUB original para voltar a ler.
2. Implemente no repositório uma operação separada, como `removeLocalFile(id)`. Releia o registro antes da alteração e preserve seu ID, título, hash do conteúdo, progresso, checkpoints, notas e destaques. Retire somente a referência `storagePath` ou o campo `bytes` da cópia local. Se a referência mudou durante a operação, recarregue a tela e informe a mudança ao usuário.
3. Para arquivos nativos, verifique se a localização corresponde a um arquivo gerenciado em `epub_books`. Nunca apague um arquivo externo selecionado pelo usuário. Exclua o binário somente depois de persistir o registro sem a referência e conferir que nenhum outro registro ativo depende do caminho. Se a exclusão física falhar, informe o erro e mantenha a possibilidade de tentar novamente. Evite desreferenciar o arquivo de modo que uma falha deixe um binário permanente sem caminho de recuperação.
4. Se um EPUB estiver aberto ou em importação ou restauração, aguarde a operação terminar antes de remover seu arquivo. Desabilite o botão durante a remoção.
5. Depois da remoção, mantenha o livro na biblioteca com estado **Arquivo não disponível neste dispositivo**. Ao abrir esse livro, siga o fluxo existente para restaurar o original. Confira que abrir um arquivo diferente continua dando erro e que restaurar o correto volta ao progresso já salvo.

### 6. Verifique o resultado

| Caso | Resultado esperado |
| --- | --- |
| Limpar com uma capa externa e uma capa personalizada | A externa sai do cache. A personalizada permanece disponível sem internet. |
| Limpar enquanto uma busca de capa está em andamento | O resultado antigo não repopula o cache. A tela informa o total atualizado. |
| Confirmar a remoção de um EPUB com notas e progresso | O arquivo local some e o registro, o progresso e as anotações permanecem. O original pode ser restaurado. |
| Cancelar a remoção | O conteúdo e o registro permanecem. |
| Dois registros referenciam o mesmo binário | Remover o arquivo de um registro preserva o binário necessário ao outro. |
| Falha de leitura, gravação ou exclusão | A tela mostra erro e permite recuperar ou tentar novamente. |
| Visitante e duas contas no mesmo dispositivo | Cada perfil vê e remove apenas seus EPUBs. O cache público de capas é compartilhado no dispositivo. |

Escreva testes focados para os casos acima com arquivos fictícios ou repositórios injetados. Rode os testes existentes de EPUB, capas e configurações. A partir da raiz do repositório, valide também a arquitetura e a suíte completa.

```sh
python3 -m unittest discover -s tooling/dev -p test_check_architecture.py
python3 tooling/dev/check_architecture.py
cd apps/client
flutter pub get --enforce-lockfile
dart format --output=none --set-exit-if-changed lib test
flutter analyze
flutter test
```

No PR, registre o que mudou, como testar a tela e o resultado dos comandos. Mantenha o PR em rascunho para revisão.

## Item 6 · Diagnóstico da sincronização

**Fluxo esperado.** No acervo conectado, abra **Sincronização**. A tela mostra a hora da última tentativa, a hora da última conclusão bem-sucedida, o total pendente e, se houver bloqueio, a operação que interrompeu a fila e um motivo compreensível. **Tentar novamente** mantém o caminho atual de reenvio e resolução de conflitos. **Copiar diagnóstico** copia texto seguro para a área de transferência.

| Ponto de partida | Uso |
| --- | --- |
| `features/collection/data/offline_library.dart` e `offline_sync.dart` | Estados reais de fila, falha, tentativa, sucesso e conflito. |
| `features/collection/data/local/sync_history.dart` no PR #51 | Persistência leve da última sincronização por conta. Estenda para registrar a tentativa separadamente. |
| `features/collection/presentation/pages/sync_page.dart` e `features/collection/presentation/widgets/workspace_sync_action.dart` | Mostre o resumo no acervo e os detalhes na tela de sincronização. |
| `features/collection/presentation/controllers/workspace_sync_controller.dart` | Reutilize a nova tentativa e a confirmação de cancelamento de movimento recusado. |

1. Registre a tentativa quando o motor efetivamente iniciar o trabalho. Preserve a última conclusão mesmo se a nova tentativa falhar. Considere concluído o ciclo que esvaziou a fila e confirmou o estado remoto, conforme o comportamento existente no PR #51.
2. Identifique a operação bloqueada pelo primeiro envio que falhou. Se a falha for na atualização remota após o envio, mostre **Falha ao consultar o servidor**. Evite atribuir a falha a outra operação apenas pela posição na fila.
3. Produza o texto copiável a partir de campos controlados. Inclua versão do app, datas, quantidade pendente e categorias operacionais como rede, autenticação, conflito ou falha de armazenamento. Exclua mensagens brutas do servidor, conteúdo do pedido, títulos de livros, nomes, e-mails, IDs de conta, tokens, rotas completas, caminhos locais e credenciais. A cópia é local e exige tocar no botão.
4. Desabilite nova tentativa durante sincronização ativa. Preserve a ordem da fila, a revisão de diferenças e os comportamentos de pausa e retomada.

**Aceite.** Simule sucesso, falta de rede, erro na primeira operação, erro no download depois de enviar a fila e conflito. Depois de reabrir o app, confira a data da tentativa e da última conclusão. Troque de conta e comprove isolamento. Passe um erro fictício contendo e-mail e token e verifique que nenhum deles aparece no texto copiado. Confira os testes em `test/features/collection/`, especialmente `sync_retry_test.dart`, `offline_test.dart` e `workspace_sync_controller_test.dart`.

## Item 7 · QR de localização das estantes

**Fluxo esperado.** Em **Acervo → Organizar**, selecione uma estante válida e toque em **Mostrar QR da estante**. Pelo Acervo, toque em **Ler QR de estante**. Se a estante for conhecida e pertencer ao perfil ativo, o app abre o acervo correspondente e aplica o filtro. O QR funciona sem rede quando o acervo e a estante já estão no dispositivo.

| Ponto de partida | Uso |
| --- | --- |
| `features/guest_library/presentation/pages/organize_page.dart` e `shared/widgets/shelf_selector.dart` | Ações ligadas à estante selecionada e filtro existente. |
| `features/catalog/presentation/pages/scan_page.dart` | Reutilize a câmera e acrescente um modo explícito para QR de estante. Preserve os modos de ISBN e lote. |
| `features/collection/presentation/controllers/library_controller.dart` e `features/collection/data/local/copy_pages.dart` | Selecione o acervo e aplique o filtro antes de carregar os resultados. |
| `features/guest_library/data/guest_library.dart` e `features/guest_library/presentation/controllers/book_list_controller.dart` | Resolva a identidade local da estante e use a listagem visitante existente. |

1. Defina um payload curto e versionado. Use `meuacervo:estante:v1:<acervo>:<estante>`, com IDs válidos e sem nomes, URLs, tokens ou dados pessoais. Aceite o identificador legado `snapshot` para o acervo inicial do visitante, além dos UUIDs que o app gera para os demais acervos. Faça o parser em código Dart puro e rejeite prefixos, versões e segmentos desconhecidos. O QR serve para navegação e exige validação de acesso no perfil ativo.
2. Para contas, use os IDs do acervo e da estante retornados pelo armazenamento existente. Para visitante, confira `customizeShelf` em `GuestLibrary`. Se a estante estiver identificada apenas pelo nome, atribua um ID local estável e preserve esse ID ao renomear. Mantenha os dados legados legíveis. Exiba **Estante indisponível neste acervo** para um QR desconhecido, excluído ou pertencente a outro perfil.
3. Reutilize o scanner atual para leitura. Verifique as dependências existentes para renderização. Se for necessário adicionar uma biblioteca de QR, escolha uma compatível com Flutter, registre-a no manifesto e no lockfile, e limite seu uso à geração da imagem. A leitura e geração devem funcionar localmente.
4. Após validar o conteúdo, aplique a seleção do acervo e a estante pelo controller. A leitura do QR apenas navega e filtra. Impeça que múltiplos frames disparem mais de uma seleção.

**Aceite.** Teste geração e leitura offline em conta e visitante, troca de acervo, estante renomeada, QR malformado, QR de outro perfil e estante indisponível. Confirme que ISBN e lote continuam funcionando e que ler o QR não move nem cadastra exemplares.

## Item 8 · Revisão de duplicatas

**Fluxo esperado.** Ao salvar um livro pelo cadastro manual ou pelo scanner, se a mesma edição já estiver no acervo de destino, mostre a edição, a quantidade de exemplares e a distribuição por estante. A pessoa escolhe **Abrir o existente**, **Adicionar outro exemplar** ou cancelar.

| Ponto de partida | Uso |
| --- | --- |
| `features/collection/presentation/controllers/registration_controller.dart` e `features/collection/presentation/widgets/workspace_registration_dialogs.dart` | A confirmação já recebe um indicador de duplicata. Passe os exemplares encontrados para um diálogo compartilhado. |
| `features/collection/presentation/widgets/connected_book_form.dart` e `features/collection/presentation/widgets/workspace_inventory_flow.dart` | Ligue o cadastro conectado e o scanner em lote à mesma decisão antes da gravação. |
| `features/guest_library/presentation/controllers/book_list_controller.dart` e `features/guest_library/presentation/guest_library_page.dart` | Aproveite a checagem e a confirmação do modo visitante. |
| `features/catalog/domain/isbn.dart` | Normalize ISBN-10 e ISBN-13 equivalentes. |

1. Busque somente no acervo de destino. Priorize identidade da edição já selecionada e ISBN normalizado. Se faltar ISBN, use o agrupamento local existente e trate correspondência aproximada como sugestão, sem fusão automática. Preserve a distinção entre edições diferentes com o mesmo título.
2. Use dados do repositório local conectado quando offline. Evite buscar duplicatas externamente ou inferir estantes a partir da página atualmente visível. Use a consulta de exemplares da edição, incluindo a indicação **Sem estante**.
3. Abra os detalhes existentes sem enviar uma gravação. Se a pessoa confirmar nova cópia, mantenha a quantidade, a estante e o identificador de operação do fluxo atual. Ao cancelar, preserve o formulário e a capa selecionada sempre que o fluxo retornar para edição.
4. No scanner em lote, aplique a mesma confirmação a cada edição. Trate repetições do scanner sem disparar duas gravações para a mesma confirmação. Na edição de um exemplar existente, exclua o próprio exemplar da verificação.

**Aceite.** Cubra cadastro manual, scanner individual e em lote, ISBN equivalente, título igual com edição diferente, outro acervo de destino, visitante e conta offline. Verifique que abrir ou cancelar gera zero gravações, que confirmar gera somente a quantidade escolhida e que repetir após falha não duplica a operação.

## Item 9 · Pausa e retomada da importação de EPUBs

**Fluxo esperado.** A fila mostra cada EPUB como **Aguardando**, **Importando**, **Importado**, **Já existente** ou **Falhou**. A pessoa pode pausar, fechar o app e retomar os itens pendentes. Falhas individuais têm motivo e, quando recuperáveis, ação para tentar novamente.

| Ponto de partida | Uso |
| --- | --- |
| `features/epub/data/epub_import_queue.dart` | Estágio local e resultado por arquivo. Reutilize os identificadores da fila e a detecção de duplicatas. |
| `features/epub/data/epub_library_repository.dart` | `process` coordena os itens e persiste a biblioteca. Acrescente estados duráveis na fila existente. |
| `features/epub/controllers/epub_library_operations_controller.dart` | Reutilize orquestração, cancelamento e callbacks de progresso. |
| `features/epub/pages/epub_library_page.dart` e widgets de `features/epub/widgets/library/` | Mostre resumo e ações de pausa, retomada e repetição por item. |

1. Preserve a leitura de itens legados que ainda não têm estado, tratando-os como aguardando. Cada conta usa sua fila atual. Grave resultados pequenos e libere os bytes temporários de itens terminais importados ou duplicados.
2. A pausa deve parar antes do próximo arquivo e preservar o resultado do arquivo em andamento. Ao reabrir, reconcilie itens marcados como importando com a biblioteca existente antes de retomar. Se o livro já foi gravado e só faltou concluir a fila, marque o resultado correspondente usando a identidade de conteúdo existente.
3. Permita uma execução ativa por fila. Mantenha os dados necessários para repetir um erro recuperável. Para arquivo inválido ou indisponível, mostre o motivo e permita selecionar um novo arquivo quando for necessário. Evite repetir automaticamente falhas definitivas.
4. Respeite a operação de armazenamento do item 5. Ela só atua em livros já registrados e preserva arquivos temporários e importações em execução.

**Aceite.** Use um lote com um EPUB válido, um duplicado, um inválido e um item recuperável. Pause depois do primeiro, feche e reabra, então retome. Simule encerramento entre gravação do livro e confirmação da fila. Verifique ausência de cópias duplicadas, persistência dos resultados por perfil e limpeza dos bytes temporários que já não são usados.

## Item 10 · Backup com prévia de restauração

**Fluxo esperado.** Antes de restaurar um backup do acervo local, a pessoa escolhe o destino e vê a contagem de exemplares novos, já existentes e inválidos. Só grave depois de **Confirmar restauração**. Mostre a data do último backup completo e quais dados aquele formato inclui.

| Ponto de partida | Uso |
| --- | --- |
| `features/guest_library/application/guest_library_import_coordinator.dart` | Já prepara prévia fora da UI e separa leitura de importação. Amplie o resultado com as contagens do destino. |
| `features/guest_library/data/backup.dart`, `backup_files.dart` e `sheet.dart` | Reutilize decodificação, verificação dos blocos e exportação em partes. |
| `features/guest_library/presentation/pages/collector_page.dart` | Mostre a prévia antes da confirmação e o resumo do último backup. |
| `features/collection/presentation/pages/recovery_page.dart` e o fluxo de transferência do acervo conectado | Preserve a distinção entre recuperar uma cópia local e importar registros da conta. Reutilize os pontos que já suportam prévia em cada formato. |

1. Para backups JSON, classifique exemplares já existentes pelo ID no acervo de destino. Duas cópias com o mesmo ISBN e IDs diferentes continuam sendo exemplares distintos. Use ISBN repetido apenas como informação complementar em planilhas. Conte linhas ou blocos rejeitados com base na validação existente. Se o arquivo inteiro for inválido, apresente o erro e desabilite a restauração.
2. Recalcule a prévia se o arquivo ou o acervo de destino mudar. Se existir destino antigo selecionado, confirme que ele ainda está disponível. Durante a gravação, use a regra de identidade já adotada pelo repositório, de modo que repetir a mesma restauração seja seguro.
3. Registre a data do último sucesso apenas depois que o gravador confirmar todas as partes. Cancelamento, falha parcial e falha do gravador mantêm a data anterior. Guarde a data no perfil e contexto corretos. Reutilize o contrato de exportação existente ou evolua-o com compatibilidade para obter um resultado estruturado de sucesso.
4. Descreva o conteúdo do formato usado. O backup JSON local inclui dados dos exemplares e inventário, incluindo moedas e os metadados persistidos pelo item 3. Capas, EPUBs e posições de leitura só devem constar como incluídos se o formato usado realmente os exportar e restaurar. Mantenha a compatibilidade com arquivos já criados e com os backups divididos em partes.

**Aceite.** Teste backup antigo, backup atualizado com BRL/USD, dois exemplares do mesmo ISBN, restauração repetida, arquivo parcialmente inválido, arquivo totalmente inválido, cancelamento e falha na segunda parte. Confira que a prévia não grava, que as contagens correspondem ao resultado real da restauração e que a data só avança após uma exportação completa.


## Item 11 · Câmera em todas as consultas por ISBN

**Fluxo esperado.** Coloque um ícone de câmera visível junto de cada campo que dispara uma consulta por ISBN, tanto no modo visitante quanto no acervo conectado. Ao tocar em **Ler ISBN com a câmera**, abra o scanner existente. Um ISBN válido preenche o campo e inicia a mesma consulta usada na busca manual, uma única vez. Mostre o resultado no fluxo de confirmação existente, preservando os dados já digitados conforme as regras desse fluxo.

1. Mapeie todas as entradas de consulta por ISBN, incluindo cadastro, edição, catálogo, contribuições e busca avulsa de capa quando oferecerem consulta por ISBN. Comece por `features/guest_library/presentation/widgets/book_identity_fields.dart`, `features/guest_library/presentation/pages/collector_page.dart` e `features/collection/presentation/widgets/catalog_panel.dart`. Confira os ícones existentes para evitar duplicação. Campos de exibição e formulários que apenas armazenam o ISBN ficam fora desse escopo. Liste as telas verificadas na descrição do PR.
2. Reaproveite `scanBooks` de `features/catalog/presentation/pages/scan_page.dart` e a validação e normalização de ISBN do projeto. Use a leitura individual para preencher um campo. Mantenha os fluxos existentes de leitura em lote e de QR de estante em seus próprios contextos.
3. Use um componente compartilhado de apresentação para o botão quando os campos tiverem o mesmo comportamento. Encaminhe o resultado ao controller ou à ação de consulta existente. Bloqueie aberturas simultâneas do scanner, evite disparos duplicados e ignore resultados quando a tela já tiver sido fechada. Use tooltip e rótulo de acessibilidade **Ler ISBN com a câmera**.
4. Continue aceitando digitação e colagem. Ao cancelar, negar a permissão ou ler um código inválido, preserve o ISBN digitado e os demais dados e não envie consulta. Se a rede ou a busca falhar depois da leitura, mantenha o ISBN no campo e ofereça as ações habituais de tentar novamente ou continuar manualmente.

**Aceite.** Confira o botão em cada tela inventariada. Teste, com scanner e consulta simulados, que uma leitura válida preenche o ISBN e aciona a busca uma vez, que cancelar, negar a permissão ou receber um código inválido preserva o formulário e que a busca manual continua funcionando. No Android, valide em modo visitante e com conta a abertura da câmera, a leitura de um código de livro e a recuperação quando a permissão é negada. Registre as verificações de câmera física que ficarem pendentes.
