# ADR 006 · Experiência canônica do Acervo local-first

**Estado:** Aceito — decisão de produto em 15/12/2026  
**Substitui:** a separação de experiência descrita no ADR 005 para a tela de Acervo.  
**Complementa:** ADR-009 — cadastro unificado com referência funcional no visitante.  
**Escopo:** apresentação e fluxo do Acervo; não remove autenticação, sincronização ou recursos sociais.

## Contexto

O produto possui duas implementações de Acervo com experiências distintas:
- a experiência local/visitante, baseada em `GuestLibrary` e `GuestLibraryPage`;
- a experiência autenticada, baseada em `OfflineLibrary`, `LibraryController` e `WorkspacePage`.

A duplicidade faz com que login altere a tela e o comportamento do Acervo. Isso não corresponde à decisão atual do produto: a experiência offline existente é a referência funcional e visual oficial.

## Decisão

1. A experiência de Acervo atualmente apresentada sem perfil será a única experiência de produto para visitantes e usuários autenticados.
2. A tela autenticada antiga (`WorkspacePage`) será descontinuada como destino de navegação e, depois da migração de todas as responsabilidades necessárias, removida do código ativo.
3. A experiência unificada será local-first: leitura, cadastro, edição, organização, pesquisa e operações suportadas no aparelho não podem depender de resposta da API para aparecer ou funcionar.
4. Autenticação não seleciona uma segunda interface. Ela habilita sincronização e recursos vinculados à conta, sem substituir a fonte local nem interromper o uso offline.
5. A persistência continua isolada por identidade:
   - visitante: armazenamento local visitante existente;
   - usuário autenticado: armazenamento local protegido e escopado pelo UUID da conta, usando `OfflineLibrary`.
6. A unificação é da apresentação e dos contratos de domínio, não uma mistura dos bancos. Não se deve apontar a conta para a caixa Hive do visitante nem reutilizar dados de uma conta em outra.
7. Incorporação do acervo visitante permanece explícita, com prévia, confirmação, idempotência e preservação da origem. Não executar importação automática no login.
8. A remoção de `WorkspacePage` só pode ocorrer quando todos os seus recursos exclusivos estiverem migrados ou tiverem sido explicitamente classificados como fora de escopo. Dados, funcionalidades e integrações não podem ser descartados apenas para simplificar a navegação.

## Fronteira arquitetural requerida

Criar uma fronteira de apresentação comum para o Acervo, independente do mecanismo de persistência. Os adaptadores local visitante e local autenticado devem entregar os mesmos conceitos de domínio e operações à interface, sem expor detalhes de Hive, vault, API ou sessão aos widgets.

Antes da implementação, mapear a paridade funcional entre `GuestLibraryPage` e `WorkspacePage`, incluindo:
- acervos e troca de acervo;
- exemplares, edições e quantidades;
- estantes, posições, etiquetas e filtros;
- importação/exportação e backups;
- capas e cache;
- histórico, aquisição, conservação e avaliação;
- lixeira/arquivamento;
- pesquisa e consulta de catálogo;
- fila offline, conflitos, sincronização e recuperação;
- navegação, atalhos e responsividade.

Toda capacidade deve ter um destino explícito na experiência comum. Quando um recurso depender de autenticação ou conectividade, a interface deve explicar o requisito sem trocar de tela ou perder o estado local.

## Migração segura

1. Congelar a experiência local atual como referência de aceite, com testes de caracterização e capturas visuais Android/Web.
2. Construir matriz de paridade e inventário de responsabilidades do `WorkspacePage`.
3. Extrair a interface comum sem mudar o formato dos dados nem a lógica de persistência.
4. Adaptar o armazenamento visitante e o `OfflineLibrary` autenticado aos contratos comuns.
5. Migrar uma capacidade por vez, mantendo os testes existentes e adicionando testes de equivalência.
6. Alterar a rota `/acervo` para usar a mesma apresentação nos dois estados de autenticação.
7. Testar login, logout, troca de conta, modo avião, reinício, falha de disco, fila pendente, conflito e retomada.
8. Remover a tela antiga somente após provar que nenhuma responsabilidade exclusiva ficou para trás.

## Critérios de aceite obrigatórios

- A árvore de widgets e a identidade visual da tela principal de Acervo são as mesmas com e sem sessão.
- Visitante e conta têm o mesmo conjunto de operações locais, exceto as diferenças de autorização explicitamente documentadas.
- Dados da conta A nunca aparecem na conta B; logout não limpa dados locais.
- A experiência não perde dados ao ficar offline, reiniciar, trocar de aba ou alternar entre visitante e conta.
- A sincronização não bloqueia a interação local e não sobrescreve silenciosamente alterações locais.
- Incorporação visitante continua explícita, idempotente e não destrutiva.
- Os testes Flutter, integração API/PostgreSQL/RLS, builds Android e Web passam.
- A exclusão de `WorkspacePage` ocorre apenas após a matriz de paridade ser integralmente aprovada.

## Temas e navegação associados

A experiência comum deve suportar três aparências persistidas localmente:
- **Snapchat:** modo escuro, fundo preto, mantendo a identidade de acento definida para esse tema;
- **Instagram 2016:** tema claro estilizado correspondente à aparência clara atual;
- **Claro:** tema branco, neutro e de alto contraste.

A seleção não pode depender de autenticação. A troca de tema deve atualizar todas as rotas e componentes, inclusive leitor e diálogos.

As transições devem manter o estado das abas e evitar reconstruções integrais do Acervo. Otimizações precisam ser medidas e testadas em Android e Web; não remover animações ou estados sem evidência de ganho e sem preservar acessibilidade.

## Relação com ADR 005

O ADR 005 continua válido quanto a armazenamento local visitante, preservação de dados, isolamento por conta e incorporação explícita. Esta decisão substitui somente a premissa de que visitante e conta devem usar telas de Acervo distintas. A persistência autenticada continua separada e protegida.
