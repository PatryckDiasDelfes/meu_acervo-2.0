# Unificação segura do acervo local e do acervo da conta

## Objetivo

Permitir que uma biblioteca criada sem autenticação seja incorporada à biblioteca de uma conta sem perda de dados, sem misturar contas e sem confundir uma edição bibliográfica com um exemplar físico.

Esta especificação é incremental: mantém inicialmente o armazenamento visitante (Hive) e o armazenamento autenticado (OfflineLibrary) como fontes existentes. A unificação é uma operação explícita, idempotente e auditável; não é uma substituição de banco nem uma cópia cega.

## Invariantes obrigatórios

1. **Um exemplar físico é uma entidade independente.** Dois exemplares da mesma edição/ISBN continuam sendo dois exemplares. ISBN, título, autor ou edição não são chaves de unicidade de exemplar.
2. **Só a origem comprovada permite reconhecer uma importação anterior.** A associação `owner + destination collection + origin device + origin copy ID` identifica uma transferência repetida. Sem essa associação, semelhanças bibliográficas geram candidatos de revisão, nunca exclusão automática.
3. **Nenhuma origem é apagada durante a incorporação.** O acervo visitante só pode ser limpo mediante ação separada, explícita e posterior à confirmação de persistência e reconciliação.
4. **Isolamento por conta.** Todas as chaves, consultas, mapas de origem, filas e checkpoints remotos devem ser escopados pelo UUID autenticado do proprietário. E-mail não é identidade de armazenamento.
5. **Operações repetíveis.** Prévia e confirmação usam identificadores estáveis; repetir uma confirmação não cria exemplares adicionais.
6. **Falha segura.** Uma interrupção pode deixar uma operação pendente, mas não pode produzir perda silenciosa. O estado local e o registro de operação permitem retomar.
7. **Conflitos explícitos.** Dados divergentes não são sobrescritos silenciosamente. A interface apresenta os campos conflitantes e a origem de cada valor.
8. **Compatibilidade.** O formato visitante v1 e os backups existentes continuam legíveis durante a migração.

## Identidade e classificação

A identidade bibliográfica (obra/edição) e a identidade patrimonial (exemplar) são dimensões diferentes:

- ISBN normalizado: evidência forte de mesma edição, mas não de mesmo exemplar.
- ID de edição: evidência de mesma edição, mas não de mesmo exemplar.
- título + autor normalizados: evidência fraca para sugerir revisão.
- ID de origem previamente importado, no escopo da mesma conta e do mesmo destino: evidência de que aquele exemplar já foi incorporado.

Classificações da prévia:

- **Já incorporado:** existe mapeamento de origem válido para um exemplar remoto da mesma edição. Não criar novamente.
- **Possível correspondência:** existe exemplar remoto da mesma edição/ISBN ou título+autor. Mostrar para revisão; por padrão, manter/importar o exemplar local como outro exemplar físico.
- **Novo:** nenhuma correspondência conhecida. Importar como novo exemplar.

Mesmo quando o usuário confirma que dois registros representam o mesmo livro, a aplicação não deve fundir exemplares físicos automaticamente. A ação de vincular/descartar precisa ser explícita e preservar o registro de origem.

## Modelo canônico recomendado

Cada exemplar deve carregar identidade e proveniência estáveis, sem substituir os IDs legados de imediato:

- `globalId`: UUID estável da entidade canônica.
- `ownerId`: UUID da conta proprietária; nulo apenas para dados visitantes ainda não associados.
- `originDeviceId` e `originCopyId`: proveniência do exemplar.
- `collectionId`: acervo ao qual o exemplar pertence.
- `editionId`: edição bibliográfica.
- `createdAt`, `updatedAt`, `deletedAt`: ciclo de vida.
- `syncState`: local, pending, synced, conflict ou failed.
- `payloadVersion`: versão do formato serializado.

O mapeamento de IDs legados para `globalId` deve ser persistido. Migrações precisam ser aditivas, transacionais e repetíveis.

## Dados a preservar

A transferência não pode se limitar a `copy ID + edition ID`. Deve contemplar, quando existentes:

- acervo de origem e destino;
- cada exemplar físico individual;
- estante/localização e ordem;
- série, volume e total;
- condição e observações;
- origem, data e valor de aquisição;
- avaliação;
- histórico de alterações/aquisição;
- estado de leitura e posição de progresso, quando aplicável;
- etiquetas, arquivamento/lixeira e demais metadados;
- referências a arquivos locais, sem presumir que o arquivo binário foi enviado ao servidor.

O contrato deve declarar explicitamente os campos que não podem ser transferidos. Não descartar silenciosamente campos desconhecidos de versões futuras.

## Fluxo de reconciliação

1. Resolver o UUID da conta autenticada; bloquear se não houver sessão válida.
2. Carregar snapshot local sem modificá-lo e obter o destino remoto.
3. Construir uma prévia determinística, com contagens e candidatos de possível correspondência.
4. Permitir revisar conflitos e confirmar a intenção de manter exemplares separados.
5. Enviar lotes idempotentes com IDs de operação estáveis e chave de origem.
6. O servidor valida propriedade, destino, edição e origem dentro da mesma transação.
7. Persistir exemplar, metadados, histórico e mapeamento de origem atomicamente.
8. Confirmar no cliente somente os IDs efetivamente reconhecidos pelo servidor.
9. Retomar operações pendentes após falha/reabertura; nunca inferir sucesso por timeout.
10. Só oferecer limpeza local em fluxo independente, depois de uma verificação de integridade.

## Troca de conta e logout

- Logout não apaga o acervo visitante nem dados locais da conta anterior.
- A conta A e a conta B têm checkpoints e mapeamentos distintos.
- Ao trocar de conta, fechar o OfflineLibrary anterior e drenar/encerrar operações antes de abrir o armazenamento do novo proprietário.
- Dados da conta A não devem ser exibidos como dados da conta B. O visitante permanece um espaço local separado; sua incorporação na conta B exige prévia e confirmação próprias.
- E-mail é apenas apresentação; o escopo técnico usa sempre o UUID do usuário autenticado.

## Estratégia de entrega

### Fase 1 — núcleo e contrato
Criar classificação determinística e testes para identidade de exemplar, candidatos bibliográficos, origem repetida e isolamento por proprietário. Documentar invariantes e formato.

### Fase 2 — persistência e API
Adicionar identificadores de origem, operações idempotentes, payload completo e persistência transacional dos metadados/históricos. Cobrir RLS e validação de propriedade. Manter endpoints v1 compatíveis até concluir a migração.

### Fase 3 — orquestração no cliente
Introduzir serviço de reconciliação que coordene GuestLibrary e OfflineLibrary, sem acoplar a lógica ao widget ou ao SessionController. Salvar checkpoint por proprietário e operação.

### Fase 4 — experiência e autenticação
Apresentar revisão de candidatos e conflitos. Integrar login/logout somente depois de o serviço ser idempotente e testado. Nunca executar merge destrutivo em background.

### Fase 5 — validação
Executar testes unitários, integração API/PostgreSQL/RLS, cenários de falha/retry, troca de conta, importação repetida, múltiplos exemplares da mesma edição e regressão dos backups v1.

## Critérios de aceite

- Repetir a mesma incorporação não aumenta o número de exemplares.
- Dois exemplares locais com o mesmo ISBN são preservados como dois exemplares.
- Um exemplar local com ISBN igual a um remoto é sinalizado, mas não removido automaticamente.
- A mesma origem incorporada em dois destinos é tratada conforme escopo explícito e nunca confundida entre contas.
- Nenhuma conta consegue consultar ou retomar operações de outra conta.
- Metadados, histórico e estantes têm equivalência verificável após transferência.
- Falhas antes/depois de cada etapa podem ser retomadas sem duplicar nem perder dados.
- Backup e restauração do formato visitante v1 continuam funcionando.
- Nenhuma alteração visual do App Shell é necessária para esta camada de domínio.

## Implementação entregue nesta branch

- A API de transferência aceita os metadados do exemplar visitante: título/autor de origem, localização, conservação e inventário (série, volume, total, aquisição, avaliação e histórico textual).
- O payload original completo é guardado em `collection.imported_copy_payloads`, com RLS e chave composta por proprietário, destino e ID de origem. Isso preserva campos de origem para auditoria e reexportação.
- Os campos estruturados compatíveis são materializados nas tabelas atuais de estantes/localização, aquisição, conservação e avaliação.
- A prévia sinaliza candidatos por ID de edição, ISBN normalizado ou título+autor normalizados. A busca considera os acervos da mesma conta. A sinalização nunca elimina nem funde exemplares.
- A incorporação é executada em transação por lote, com chave de origem persistente. O cliente limita cada lote por quantidade e tamanho aproximado; se a rede falhar entre lotes, repetir a operação reconhece os lotes já persistidos.
- A tabela de payloads é protegida por RLS e a prontidão da API verifica seus privilégios. O banco de desenvolvimento local também aplica a nova migração.
- A incorporação continua explícita na tela existente. Login, logout e troca de conta não disparam merge em background; a origem visitante permanece intacta.

### Limitações ainda deliberadas

- A prévia atual apresenta a quantidade de correspondências potenciais, não uma lista interativa de cada candidato. O comportamento seguro é manter os exemplares separados.
- O histórico textual original é preservado no payload JSONB, mas ainda não foi convertido em eventos estruturados navegáveis na tela de inventário.
- A reconciliação automática durante login permanece desativada até existir uma experiência de revisão por exemplar e cobertura de integração completa para interrupções, troca de conta e restauração.

