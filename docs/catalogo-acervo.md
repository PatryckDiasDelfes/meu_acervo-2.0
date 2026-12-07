# Catálogo → Acervo

## Fluxo funcional

1. O usuário cria uma conta ou entra com e-mail e senha. O Supabase
   controla a necessidade de confirmação de e-mail.
2. O usuário cria um acervo com nome ou seleciona um dos seus acervos.
3. O catálogo resolve a busca por título, identificação da edição,
   editora ou ISBN e permite filtrar livros, mangás e quadrinhos.
4. O usuário escolhe uma edição e informa a quantidade a registrar.
5. A API registra o lote e seus exemplares em uma transação. Cada
   exemplar recebe um UUID e aparece separadamente no acervo.
6. O usuário pode filtrar os exemplares por categoria.

## Contrato e dados

| Operação | Caminho |
|---|---|
| Pesquisar | `GET /catalog/editions?q=&category=&offset=` |
| Listar acervos | `GET /collection/acervos` |
| Criar acervo | `PUT /collection/acervos/{acervoId}` |
| Listar exemplares | `GET /collection/acervos/{acervoId}/copies?category=&offset=` |
| Registrar exemplares | `PUT /collection/acervos/{acervoId}/registrations/{registrationId}` |

A API verifica assinatura, emissor, audiência, validade e identidade
do JWT. Ela usa essa identidade na transação PostgreSQL para aplicar
RLS. As chaves estrangeiras de acervo e cadastro incluem o proprietário,
e o catálogo global é somente leitura para a API nesse fluxo.

Acervos e registros usam UUID para permitir nova tentativa com o mesmo
identificador. Se o mesmo cadastro for repetido com os mesmos dados,
o resultado é retomado sem criar exemplares adicionais. Alterar os
dados de um identificador existente gera conflito. A faixa de 1 a
1.000 refere-se a uma única operação. Não há limite total de exemplares
ou acervos imposto por este módulo.

O teste de integração usa duas identidades, consulta edições distintas
da mesma obra, verifica campos inválidos e confirma o isolamento e a
idempotência do cadastro concorrente.

## Escopo da versão

Os rótulos de edição são descritivos. O relacionamento entre
obra, edição, volume e capítulo será detalhado ao implementar leitura.
A publicação de cadastro manual no catálogo, exceções de ISBN e
moderação dependem das decisões de produto em aberto. A configuração
de catálogo contempla dados sem ISBN para preservar essas exceções.

## Consulta complementar por ISBN

Após uma busca sem resultados por ISBN, o usuário pode consultar a Open
Library. A API exige sessão, valida o dígito verificador e consulta apenas
o ISBN, com timeout e cache local ao processo. Falha ou limite da fonte
externa mantém o cadastro manual disponível.

A sugestão traz título, editora quando disponível e ISBN. Revise a
identificação da edição e a categoria antes de salvar. A consulta não
cria registros. O usuário decide se salva como edição privada, seguindo
o fluxo de moderação existente para contribuições ao catálogo global.
