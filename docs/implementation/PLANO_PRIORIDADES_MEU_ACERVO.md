# Plano de execução e retomada do Meu Acervo

Base funcional: branch `feature/library-parity-contract`, PR #65, commit `85560443`.
Correção de abertura: PR #66, branch `fix/android-apk-startup-smoke`.
As etapas funcionais desta rodada ficam em `feature/prioridades-meu-acervo`.
Manter revisão em rascunho e usar dados fictícios no Supabase local. Concluir a
prioridade 0 no aparelho em paralelo às etapas que dependem apenas do código.

## 0. Abertura no Android

- [x] PR #66 habilita KVM, instala o APK e confirma a Home visível e o processo
  estável. Os modos visitante e unificado passaram no emulador.
- [ ] Usar no aparelho afetado o [APK unificado testado](https://github.com/PatryckDiasDelfes/meu_acervo-2.0/actions/runs/52580475836).
  Testar abertura fria, abertura sem rede e atualização por cima da instalação
  existente quando a assinatura permitir. Preservar os dados locais.
- [ ] Se houver falha, capturar Logcat do processo, versão do Android, modelo
  e execução do APK. Reproduzir e corrigir a causa no PR #66. Aceite: Home
  aparece após instalar/atualizar e o app reabre em modo avião.

## 1. Acervo, busca e cadastro

- [ ] **Paridade:** mapear em `book_list_controller.dart`, nos widgets de
  workspace e nos adaptadores os campos, ordenação e agrupamento atuais.
  Reutilizar `LibrarySearch` no domínio e aplicar a busca antes da paginação.
  Usar a mesma semântica no visitante, conta offline e API autenticada.
  Aceite: o mesmo conjunto de livros e filtros retorna os mesmos IDs e ordem.
- [ ] **Pesquisa e contagem:** alinhar acentos, caixa, ISBN equivalente,
  série, editora e estante. Calcular contagens com o conjunto filtrado inteiro,
  sem depender da página visível. Testar mudanças de busca, filtros combinados,
  lista vazia e acervo grande.
- [ ] **Duplicatas:** no editor compartilhado, distinguir edição existente de
  obra com título semelhante. Oferecer adicionar exemplar ou cadastrar nova
  edição a partir dos dados confirmados. Usar o ISBN normalizado e a identidade
  editorial. Preservar o ID da operação e as capas por exemplar ao repetir.
  Testar cadastro manual, ISBN-10/13, mesmo título com outra editora e reenvio.

## 2. Sincronização e recuperação

- [ ] **Conflito por exemplar:** partir da tela Sincronização e do detalhe do
  livro. Comparar versões local e remota para capa, estante e inventário.
  Persistir somente a escolha explícita com a revisão esperada. Testar revisão
  obsoleta, offline, login em outra conta e retomada depois de fechar.
- [ ] **Capa pendente:** aproveitar o rascunho do cadastro conectado e a fila
  offline. Mostrar no livro o estado do exemplar e da capa e oferecer retomada.
  Testar falha após confirmar o exemplar, reinício e reenvio sem duplicar.
- [ ] **Prévia de restauração:** reutilizar os leitores dos formatos legados.
  Mostrar novos, existentes, inválidos e capas vinculadas antes de aplicar.
  Fazer a prévia sem escritas. Testar cancelamento, formatos v1/v2/v3, backup
  dividido e preservação de capas já cadastradas.

## 3. Leitura EPUB

- [ ] **Grade de leitura:** separar Para ler, Em leitura e Concluídos usando o
  histórico e o progresso existentes. Reaproveitar capa e retomada por posição
  estável. Testar livro sem progresso, concluído e retomada offline.
- [ ] **Paginômetro:** extrair total por livro e dia de registros já persistidos.
  Separar origem EPUB e manual. Identidade de páginas lidas permanece baseada
  em posições estáveis; a página visual continua no leitor. Testar mudança de
  fonte, revisita, reinício e sincronização sem duplicidade.
- [ ] **Controles do leitor:** agrupar navegação, capítulos, marcadores, notas
  e destaques em widgets próprios. Preservar o painel de tipografia. Testar
  modo imersivo, gesto de retorno e acesso a todas as ações.

## Testes e retomada

1. Cada item concluído tem commit próprio e evidência vinculada a um SHA.
2. Rodar formatação, análise e testes Flutter da área, depois a fiscalização
   arquitetural e a suíte integral. Quando mudar o contrato, executar a matriz
   local autenticada e os testes da API/Supabase. Para fluxo Android, validar
   abertura e cadastro em APK usando serviços descartáveis.
3. Se a rodada parar, registrar abaixo o último commit, a última execução,
   a próxima pendência e o bloqueio concreto. Retomar pelo primeiro item aberto
   cuja dependência esteja disponível. O teste em aparelho físico da prioridade
   0 fica aberto até haver evidência no dispositivo afetado.

### Estado inicial

- PR #66: visitante e unificado passaram no emulador; teste físico pendente.
- PR #65: cadastro de um exemplar com editora e capa privada passou em Android
  API 34 com Supabase e API locais, incluindo reabertura.
- Próximo passo funcional: ampliar a paridade de busca com uma alteração pequena
  e verificável no contrato atual.
