# ADR 009 · Cadastro unificado de itens com referência no visitante

**Estado:** Aceito  
**Data:** 21/12/2026  
**Branch de implementação:** `feature/unified-book-registration`  
**Relacionados:** ADR-005, ADR-006

## Contexto

O visitante cadastra livros por meio de `BookFormPage`, coordenado por `BookFormController` e persistido por `GuestLibrary`. Esse fluxo oferece identificação por ISBN, preenchimento manual, fotografia/leitura da capa, seleção de capas, quantidade, escolha do acervo, conservação, estante/localização, inventário, rascunho automático e edição individual de exemplar.

O usuário autenticado ainda possui um caminho simplificado baseado em `WorkspaceRegistrationDialogs` e `RegistrationController`, que parte de uma edição do catálogo e solicita essencialmente quantidade e estante. Os caminhos não oferecem paridade funcional.

## Decisão

1. O fluxo do visitante é a referência funcional obrigatória para cadastro de livros em todos os estados de autenticação.
2. Sempre que tecnicamente viável, a mesma composição de formulário, widgets e controller será reutilizada. Se algum componente precisar de adaptação, a equivalência funcional será demonstrada por testes; não será aceita uma versão autenticada simplificada.
3. A apresentação dependerá de contratos neutros de domínio e não de `GuestLibrary`, `OfflineLibrary`, Hive, vault, API ou estado de sessão.
4. Visitante e autenticado manterão adaptadores de persistência distintos. Não haverá compartilhamento da caixa Hive visitante com uma conta.
5. Cada exemplar físico pertencerá a exatamente um acervo por vez. A transferência muda a associação do exemplar; não cria outro exemplar nem mantém associação simultânea.
6. A edição bibliográfica é distinta do exemplar físico. Múltiplos exemplares podem pertencer à mesma edição, inclusive em acervos diferentes.
7. Estantes pertencem a um único acervo. Um exemplar só pode referenciar estante pertencente ao acervo ao qual está atualmente associado.
8. Localização, posição, etiqueta, conservação e inventário são dados do exemplar. A capa bibliográfica é compartilhada pela edição, salvo quando o produto definir explicitamente uma capa individual.
9. O fluxo autenticado deve funcionar localmente sem rede e sincronizar operações idempotentes posteriormente.
10. Dados legados devem continuar legíveis. Migrações de formato serão versionadas, reversíveis quando aplicável e acompanhadas de testes de compatibilidade.

## Consequências

- O cadastro autenticado atual deixa de ser o destino final para inclusão de itens; será removido somente após a migração e validação do fluxo comum.
- Edições manuais autenticadas devem passar pela fronteira de catálogo/contribuições já existente antes da criação de exemplares.
- O contrato deve suportar rascunho, recuperação, capa, inventário, conservação, quantidade, destino e localização sem depender de um armazenamento concreto.
- A operação de transferência deve ser atômica no domínio e idempotente na fila offline.
- A regra de unicidade de acervo por exemplar deve ser aplicada na camada de domínio, no armazenamento local e no servidor. Restrições de banco/RLS só serão alteradas após inspeção da migration e do contrato de API atual.

## Sequência obrigatória

1. Caracterizar o fluxo visitante atual e seus dados persistidos.
2. Extrair modelos e contratos neutros.
3. Extrair os componentes do formulário sem alterar comportamento visitante.
4. Adaptar visitante ao contrato e comprovar ausência de regressão.
5. Adaptar autenticação ao mesmo formulário e ao fluxo de catálogo/contribuições.
6. Harmonizar organização e transferência com validação de pertencimento da estante.
7. Executar testes unitários, widget, integração, sincronização e compatibilidade de dados.
8. Executar builds Android e Web.
9. Remover o fluxo simplificado somente quando todos os critérios de aceite estiverem aprovados.

## Critérios de aceite

- Mesmos campos, recursos, validações e sequência de cadastro nos dois modos.
- Quantidade limitada a 1–1.000.
- ISBN inválido não é aceito como ISBN confirmado; cadastro manual continua disponível.
- Capa escolhida manualmente é preservada e vinculada à edição correta.
- Rascunhos não atravessam contas e sobrevivem ao ciclo de vida do aplicativo.
- Inventário e conservação são preservados por exemplar.
- A duplicidade reutiliza a edição sem fundir exemplares físicos.
- Um exemplar nunca aparece simultaneamente em dois acervos.
- A transferência valida acervo, estante, empréstimo, identidade e histórico.
- Reenvio de operações offline não duplica exemplares nem transferências.
- Dados antigos do visitante e do autenticado continuam recuperáveis.
- Testes e builds Android/Web aprovados.

## Limites

Este ADR não autoriza:
- apagar o formulário visitante antes da extração e equivalência;
- redirecionar a conta para a persistência visitante;
- alterar migrations ou políticas de segurança sem auditoria;
- remover funcionalidades autenticadas exclusivas sem decisão explícita;
- substituir o modelo Obra → Edição → Exemplar por um modelo simplificado.
