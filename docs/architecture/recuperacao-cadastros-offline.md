# Recuperação de cadastros autenticados e sincronização offline

## Etapa 9 — recuperação visível das operações pendentes

### Diagnóstico confirmado

A fila do `OfflineLibrary` já é persistida junto ao documento do acervo e, no Android, fica dentro do cofre local criptografado e isolado por proprietário. No Web, continua usando o fallback Hive por proprietário. O replay mantém a ordem dos comandos, grava a remoção do comando e a associação dos IDs remotos na mesma atualização durável e reutiliza o identificador de registration e os identificadores idempotentes de inventário.

Isso significa que a recuperação técnica de comandos offline já existia. O problema remanescente era de observabilidade: depois de reiniciar o aplicativo, a tela de Sincronização mostrava apenas uma lista plana de ações, sem relacionar uma registration pendente aos exemplares cujos inventários ainda aguardavam replay. Também não distinguia uma registration ainda não confirmada de uma registration já confirmada cuja etapa de inventário permanecia na fila.

### Implementação desta etapa

- Criada uma projeção somente leitura dos comandos persistidos, agrupando registration e inventários por `registrationId`.
- A projeção também reconhece inventário pendente depois que a registration já foi confirmada e removida da fila, usando os registros locais de exemplares e seus IDs locais/remotos.
- A tela de Sincronização passa a exibir o identificador da operação, o acervo, a quantidade de exemplares relacionados e quantos inventários ainda aguardam envio.
- A tela informa separadamente uploads de capa pendentes.
- A fila existente continua sendo a fonte de verdade e o worker existente continua responsável pelo replay automático. Nenhum comando é recriado pela projeção, nenhum novo ID é gerado e a UI não executa replay paralelo.
- Nenhuma nova tabela, migration, política RLS, grant, função ou alteração de dados remotos foi necessária.

### Limites e validação

- A projeção é informativa; não reconstrói o formulário nem permite editar o payload pendente. A retomada é feita pelo replay da fila persistida.
- Operações de inventário de um exemplar já existente podem aparecer agrupadas pela registration original do exemplar; o rótulo na UI deixa claro que se trata de operações pendentes relacionadas àquele cadastro, não de uma nova registration.
- Foram adicionados testes unitários para agrupamento de registration + inventários, inventário pendente após confirmação da registration e exclusão de comandos não relacionados.
- Não foi possível executar Dart/Flutter neste ambiente. Portanto, os testes foram adicionados, mas não executados; formatação, análise estática e builds Android/Web também permanecem pendentes.
- Não foi aberto PR nem realizado merge.

## Etapa 10 — integridade de transferências entre acervos

### Modelo e garantias confirmadas

- Um exemplar é uma única linha em `collection.copies`; seu acervo atual é derivado por `coalesce(destination_id, registrations.acervo_id)`. A transferência não cria outra cópia nem altera a registration original.
- `destination_id` possui chave estrangeira composta com `owner_id`, impedindo apontar para acervo de outra conta.
- `collection.copy_locations.copy_id` é chave primária, portanto um exemplar não pode ter duas localizações de estante simultâneas. A tabela também usa chaves estrangeiras compostas por proprietário.
- A transferência individual adquire advisory transaction lock pelo ID do exemplar, verifica o acervo atual e só atualiza quando a origem ainda é a proprietária. Se o destino já for o atual, a repetição é reconhecida como sucesso; se o exemplar estiver em outro acervo, a operação é recusada.
- A transferência em lote adquire os mesmos locks por exemplar, valida a seleção e o destino e usa `batch_receipts(owner_id, operation_id)` com fingerprint para repetição idempotente. Recibo e movimentação são executados na mesma transação.
- O replay offline consome a fila em ordem. O comando só é removido depois da resposta remota e da gravação durável do estado atualizado. IDs locais são resolvidos para IDs remotos antes do envio.

### Lacuna corrigida no cliente

O caminho offline da transferência individual atualizava o exemplar local sem confirmar que o acervo de destino existia no manifesto pertencente à conta. Também aceitava uma transferência para o próprio acervo e não reproduzia localmente a restrição de exemplar emprestado que o backend já aplicava.

A validação local agora exige exemplar na origem, destino presente no conjunto de acervos da conta, destino diferente da origem e exemplar não emprestado. A rejeição ocorre antes de alterar o exemplar ou acrescentar um comando à fila. O fluxo de movimentação em lote permanece inalterado.

### Testes adicionados

- Cliente: rejeição de destino inexistente e de transferência para o mesmo acervo sem alterar a fila.
- Cliente: transferência offline, persistência após reinício e verificação de que o exemplar aparece em exatamente um acervo.
- Cliente: duas transferências sequenciais com perda da confirmação da primeira; após reinício, o replay repete a primeira operação com o mesmo caminho/ID remoto antes de executar a segunda.
- API: duas transferências concorrentes do mesmo exemplar para destinos distintos; exatamente uma deve vencer e a consulta deve encontrar o exemplar em apenas um dos acervos envolvidos.

### Decisão sobre banco

Nenhuma migration foi adicionada. As garantias de unicidade e propriedade já existem no modelo atual; adicionar uma tabela de associações paralela ou duplicar a relação de acervo criaria uma segunda fonte de verdade. Os recibos de lote, as chaves estrangeiras compostas, a chave primária de localização e os locks transacionais existentes são suficientes para o contrato atual.

### Validação pendente

Os testes foram adicionados, mas não executados neste ambiente. Permanecem pendentes `flutter test`, `dart format`, `flutter analyze`, builds Android/Web e a execução do teste de integração da API com PostgreSQL/Supabase de teste configurado.
