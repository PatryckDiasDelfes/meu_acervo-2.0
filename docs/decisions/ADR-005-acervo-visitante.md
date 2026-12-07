# ADR 005 · Acervo local para visitante

**Estado** Proposto para a fase de modo visitante  
**Decisão de produto** Acervo básico acessível sem cadastro, conforme o plano mestre.

## Contexto

O GoRouter redireciona todo visitante para `/entrar`. A tela de acervo depende
de `LibraryRepository` e o cliente REST exige JWT. O contrato de portabilidade
v1 reconhece IDs de origem e previne duplicação dentro de um acervo, mas exige
IDs de edições válidas no catálogo remoto. Um livro criado offline pode não ter
edição remota correspondente.

## Estratégia

- Usar um repositório local de visitante atrás da fronteira de domínio. Manter o
  repositório remoto para contas. A escolha ocorre na composição do app e nas
  regras de acesso por recurso.
- Reusar Hive CE, já instalado, com uma caixa dedicada ao visitante do dispositivo
  e um snapshot versionado para o primeiro recorte. Uma gravação de snapshot
  pode persistir a alteração do acervo e seus exemplares juntos. Enfileirar as
  alterações locais do mesmo snapshot em uma instância de repositório.
- Preservar UUIDs para obra, edição e exemplar. Modelar a associação de estante
  separadamente. Quando houver catálogo externo, guardar a referência separada
  do identificador local. Permitir exportação antes de qualquer migração.
- Mostrar falha de leitura ou gravação com ação de recuperação. Exigir
  confirmação para reset e preservar os dados após login/logout. Uma sessão
  autenticada usa somente seu próprio acervo remoto, salvo incorporação explícita.
- SQLite/Drift pode ser reavaliado se medição com acervos grandes mostrar
  necessidade de consultas indexadas ou se o snapshot ficar caro. Ele não é
  necessário para o primeiro recorte Android.

## Acesso e incorporação

| Acesso | Recursos |
| --- | --- |
| Visitante | Acervo local, cadastro/edição/remoção, organização local e exportação local |
| Conta | Sincronização, catálogo remoto, funções de leitura já autenticadas, histórico, empréstimos entre contas e Social |
| Premium | Intervalos e demais benefícios já protegidos pelo backend |
| Administração e moderação | Permissões adquiridas no servidor para cada função |

A incorporação será um PR separado. Mostrar conta de destino, acervo e prévia.
Relacionar edições pelo ID remoto confirmado. Para edições locais sem
correspondência, pedir confirmação para vincular a uma existente ou cadastrar
uma edição privada. Não alterar metadados globais por causa de uma importação.

Reusar as garantias de prévia e idempotência do contrato v1 para edições já
resolvidas. Preservar o UUID local como identidade da origem mesmo se o servidor
emitir outro ID. A mesma tentativa na mesma conta/acervo não deve duplicar
exemplares. Após uma falha parcial, manter o acervo local e permitir nova
tentativa. Informar conflitos e resultados. A mesma origem só segue para outra
conta após confirmação explícita.

## Aceite por etapa

1. Com rede desligada, visitante abre Acervo, cria e organiza cinco exemplares,
   edita um registro e remove outro. Após reiniciar, os quatro restantes mantêm
   seus IDs e posições.
2. Login, logout e troca de conta preservam o acervo local e não revelam dados
   de outra conta. Recursos vinculados à conta e recuperação continuam protegidos.
3. Incorporação apresenta prévia, trata edições sem correspondência e pode ser
   repetida, inclusive após interrupção, sem perda ou duplicação.
