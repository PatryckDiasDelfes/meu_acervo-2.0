# Plano de componentização do Meu Acervo

Base 13eafcc do PR 38. Auditoria estática, com foco no Android. Nenhuma alteração funcional ou de banco nesta etapa.

## Diagnóstico reproduzível

Execute `python3 tooling/dev/audit-components.py` na raiz. O levantamento conta linhas físicas, imports e exports diretos em apps/client/lib. Não resolve todas as opções condicionais, injeção dinâmica ou ciclos transitivos. Uma dependência nos dois sentidos entre módulos não implica um ciclo de execução. A análise da API foi dirigida aos serviços maiores. Não houve medição de FPS ou auditoria de SQL.

São 165 arquivos Dart, 27.495 linhas e 15 módulos em features. 16 arquivos com sufixo _page.dart referenciam data diretamente. Avaliar cada caso pelo comportamento, pois importar um tipo e executar gravações têm riscos distintos. As três maiores unidades concentram 3.928 linhas (14,3%).

## Sequência de entregas independentes

### 1. Contratos de catálogo e organização

- Em features/contributions/data/repositories/rest_contributions_repository.dart:36, a decodificação usa RestLibraryRepository.decodeEdition. Extrair EditionMapper em catalog/data e usá-lo nos dois repositórios. Cobrir campos opcionais, ISBN e edição privada com as mesmas amostras. A referência de contributions para collection deve desaparecer.
- collection referencia guest_library 14 vezes e há quatro referências de volta. Mover Organizer para um contrato de organização e OrganizePage para a apresentação desse módulo. Manter adaptadores de conta e visitante. Mover o fluxo de guest_transfer_page.dart para a integração entre sessões, com repositórios injetados. Não incorporar livros automaticamente no login.
- Extrair os tipos de inventário e os componentes de resumo usados por ambas as sessões antes de mover CollectorPage. Evitar transformar shared em depósito de regras de acervo. Medir novamente as referências após cada mudança.
- Aceite com cadastro por ISBN e manual, organização sem estante, estante existente, transferência explícita e troca de conta sem vazamento.

### 2. Uma tela de acervo, dois adaptadores

Preservar LibraryScreen, LibraryHeader e LibraryView. Em collection/presentation/pages/workspace_page.dart (1.492 linhas), separar o fluxo de cadastro e catálogo (_register na linha 361 e _openCatalog na 1049), apresentação dos conflitos (_sync na 465) e inventário (_inventory na 735). Manter diálogos, SnackBar e navegação em widgets. O controller recebe comandos e publica estado sem BuildContext.

Criar LibraryViewState imutável por grupos de atualização (seleção, filtros, lista e sincronização). Substituir gradualmente os parâmetros do cabeçalho por estado e ações tipadas. Observar somente o grupo consumido por cada widget. Preservar a construção preguiçosa das capas, a busca com atraso e a ordenação antes da paginação. Não copiar a biblioteca a cada build.

Aceite com os testes shared_screen_test.dart, login_home_test.dart e copy_pages_test.dart. Ampliar a comparação para grade, teclado, fonte ampliada, mais de 50 exemplares e edições repetidas na fronteira entre páginas.

### 3. Biblioteca EPUB e leitura

Em epub/presentation/pages/epub_library_page.dart (1.249 linhas), separar importação (_stageFile na 155 e _resumePendingImports na 341), abertura (_openBook na 643), edição de capa e cartões. O serviço de abertura valida o hash e entrega uma sessão. Um único proprietário fecha o arquivo em cancelamento, falha e saída. A página apenas navega e exibe o resultado.

Em epub/engine/foliate_page.dart, separar a validação das mensagens da WebView, o controle de voz e a gravação da sessão. Preservar a ponte restrita ao documento principal e o limite de blocos. Alterar os fontes em tooling/foliate e regenerar o bundle. Manter o clássico isolado como recuperação até testar arquivos antigos em Android.

A posição usa CFI e fração. O paginômetro aceita somente intervalos confirmados de conteúdo. Nunca derivar contagem da página visual. Testar refluxo, visita rápida, retomada, falha de rede, dois dispositivos, notas antigas e registro físico separado.

### 4. Armazenamento offline

Em collection/data/offline_library.dart (1.187 linhas), conservar a fachada AcervoApi durante a transição. Começar pelas consultas de request (795), depois separar comandos e fila, por último o coordenador de sync (519). Manter _load (348) e _save (436) atrás do repositório local. Não dividir a transação que persiste alterações e fila. Preservar o isolamento por conta, revisão, retentativas, criptografia e recuperação. Testar encerramento durante gravação, repetição de lote e mudança de conta.

### 5. Demais áreas e API

- SocialPage (650 linhas) pode separar cartão de atividade, comentários e moderação. ReadingPage (564) pode separar calendário, intervalo e lançamento manual.
- app_router.dart monta dependências dentro das rotas. Extrair o escopo de conta mantendo as chaves por usuário, descarte dos controllers e redirects no GoRouter.
- Na API NestJS, collection.service.ts (392 linhas) reúne syncPage, register, inventory, revise, batch e move. Separar consultas e comandos por caso de uso mantendo o mesmo cliente transacional de database.asUser. Preservar endpoints e testar isolamento, autorização e idempotência. Nenhuma migração é exigida para essa extração.

## Critério de entrega

Cada PR deve ter uma responsabilidade, preservar os contratos existentes e passar pela análise estática e pelos testes da área. Ao final, rodar a suíte Flutter, os benchmarks de navegação e páginas filtradas, o smoke do Foliate e o CI da API. Comparar no mesmo Android em profile os tempos de abertura e os quadros lentos antes e depois. Reduzir linhas por arquivo não comprova ganho de desempenho.

## Andamento após 2d495be

- Comunidade. ActivityCard e os diálogos saíram de SocialPage. O envio de comentário distingue a confirmação do servidor da atualização da lista. O rascunho e o identificador da tentativa sobrevivem à falha de envio enquanto o diálogo estiver aberto.
- Leitura. O intervalo de capítulos retorna um registro tipado. A seleção por arraste só solicita reconstrução ao adicionar capítulos. Os diálogos de páginas e intervalo ficam em reading/presentation/widgets.
- Foliate. FoliateVoice controla a reprodução. FoliatePosition valida a posição, agrupa eventos por 350 ms e serializa gravações. Uma gravação com erro fica em memória até a próxima tentativa ou posição mais recente. Encerrar o processo antes da persistência ainda pode perder a última posição. ReadingDwell continua recebendo somente os intervalos de conteúdo.
- Pendências. Concluir a validação das demais mensagens da ponte, separar a composição das rotas por conta e medir a fluidez no Android físico. O leitor clássico permanece como recuperação.
