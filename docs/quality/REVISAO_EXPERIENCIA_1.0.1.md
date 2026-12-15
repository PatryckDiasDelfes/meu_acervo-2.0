# Auditoria de experiência e funcionalidades — 1.0.1

**Data:** 15/12/2026  
**Branch:** `fix/v1.0.1-estabilidade-performance`  
**Escopo revisado:** Home, perfil, Social, empréstimos, catálogo, capas e identidade visual.

## Home

- O modo visitante possui uma Home própria, com chamada para abrir o acervo e opção de entrar. A navegação do visitante não depende de autenticação.
- A Home autenticada compõe saudação, Paginômetro e feed comunitário. O cabeçalho recarrega as páginas depois que o usuário volta do registro de leitura.
- O Paginômetro tem estado de carregamento e ação de nova tentativa quando a consulta falha.
- **Validação pendente:** testar feed longo, retorno de rotas, atualização do Paginômetro e layout em telas pequenas e Web real.

## Perfil

- A tela atual exibe nome de apresentação, iniciais, quantidade de contas seguidas, publicações próprias presentes no feed carregado e atalhos para conta/comunidade.
- **Lacuna de produto:** a tela ainda não oferece a seção “Livros em destaque” com seleção manual de até quatro livros, prevista na especificação do produto.
- A tela não deve ser considerada perfil de colecionador concluído até existir contrato de persistência para os livros destacados, estado vazio, edição e testes de isolamento por conta.
- O perfil hoje depende da primeira carga do feed social para obter publicações próprias; a paginação permite carregar mais, mas não substitui uma consulta específica de publicações do usuário.

## Social

- A implementação inclui feed “Seguindo/Comunidade”, criação de publicações, preferências de nome/atividade automática, curtidas, seguir/deixar de seguir, bloqueio/desbloqueio, comentários e denúncias.
- A fila de moderação só é exposta quando o token contém a permissão de moderador; decisões de arquivamento/ocultação são enviadas ao backend.
- **Correção aplicada nesta revisão:** adicionar/remover comentário agora atualiza a lista dentro da operação em andamento. Antes, a atualização chamava o método público `load()` enquanto `busy=true`, e a nova carga era ignorada.
- Foi incluído teste cobrindo a atualização após inclusão e remoção. A CI ainda precisa executar no novo HEAD.

## Empréstimos

- A tela separa empréstimos ativos e histórico e apresenta notificações pendentes.
- Ações observadas incluem confirmar recebimento, solicitar devolução, confirmar devolução, solicitar cancelamento e confirmar cancelamento. Ações de cancelamento exigem confirmação explícita.
- O usuário pode marcar notificações como lidas; o estado do empréstimo e o histórico vêm do repositório remoto.
- **Validação pendente:** testar concorrência entre duas contas/aparelhos, vencimentos, reenvio após falha de rede, notificações duplicadas e permissões de cada participante.

## Catálogo e capas

- O leitor de ISBN valida dígitos verificadores e oferece leitura por câmera ou digitação; a entrada em lote aceita até 30 códigos distintos.
- A consulta de metadados usa Open Library, BrasilAPI para ISBNs brasileiros/portugueses compatíveis e Google Books como fallback. A busca é sequencial e a ausência de capa em um provedor não significa erro no exemplar.
- Capas privadas podem ser escolhidas da câmera/galeria e são armazenadas no endpoint da edição. A camada de capas usa cache local quando ocorre falha de rede; a prévia mantém no máximo 32 requisições/resultados em memória.
- **Lacuna de produto:** não existe nesta branch reconhecimento visual por IA que identifique a edição a partir de uma fotografia e sugira uma capa. O fluxo atual é ISBN + provedores externos + capa privada escolhida pelo usuário. Não anunciar reconhecimento automático.
- **Validação pendente:** imagens grandes, formato inválido, perda de rede, cache corrompido, substituição de capa, isolamento entre contas e busca de edições com ISBN ausente.

## Identidade visual e acessibilidade

- O tema usa Inter para texto, Space Grotesk em títulos, verde como ação primária, azul como secundária, superfícies marfim/off-white e variantes escuras.
- Componentes revisados usam limites de largura e layouts responsivos; isso não substitui inspeção visual em dispositivos reais.
- **Validação pendente:** contraste em temas claro/escuro, foco por teclado na Web, leitores de tela, escala de fonte, alvos de toque e overflow em telas compactas.

## Itens de fechamento antes de declarar a fase concluída

1. Implementar “Livros em destaque” (máximo quatro) com persistência segura por conta e testes.
2. Criar/confirmar consulta de publicações próprias paginada para o perfil, sem depender apenas do feed comunitário.
3. Acrescentar testes de fluxo para social/comentários, empréstimos e permissões entre duas contas.
4. Validar capas e ISBN com rede instável e em edições sem ISBN/capa.
5. Fazer inspeção visual e de acessibilidade em Android físico e navegador Web.
6. Registrar evidências e corrigir regressões encontradas antes de publicar.

Esta auditoria diferencia o que existe no código das lacunas e dos testes ainda não realizados. Nenhum item marcado como pendente deve ser interpretado como aprovado pela CI.
