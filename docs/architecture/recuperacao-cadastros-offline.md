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
