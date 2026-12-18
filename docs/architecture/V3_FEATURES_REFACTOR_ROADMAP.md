# Plano de Refatoração Arquitetural — 15 Features (V3)

**Branch:** `v3`  
**Baseline:** `f6ead3f37fc25b31af02dfa8834dd984b6f13a4b`  
**Data:** 2026-12-18  
**Status:** auditoria global inicial concluída; refatoração por feature em andamento.

## Objetivo

Auditar as 15 features Flutter e corrigir responsabilidades mal posicionadas sem alterar contratos de produto ou comportamento observável. Cada feature será avaliada individualmente; não será criada camada vazia apenas para cumprir convenção.

## Invariantes obrigatórios

1. A biblioteca local/offline continua sendo a fonte canônica para operações locais.
2. Login/logout não pode trocar a experiência principal do acervo nem descartar dados locais.
3. Sincronização é uma operação explícita de integração; não pode substituir silenciosamente dados locais.
4. Regras de domínio não dependem de Flutter, widgets, Supabase ou APIs concretas.
5. Pages compõem a tela, conectam estado e encaminham eventos; não devem concentrar persistência ou regras.
6. Toda extração comportamental deve ter testes focados e regressão dos fluxos afetados.
7. Não remover compatibilidade pública/imports nem fazer merge sem validação e autorização.

## Inventário confirmado

- 15 features: account, auth, catalog, collection, contributions, epub, guest_library, home, loans, mascots, premium, profile, reading, settings e social.
- 246 arquivos Dart sob `apps/client/lib/features/` na árvore atual.
- 31 caminhos de Pages encontrados, incluindo duas fachadas EPUB de reexportação.
- PR #39 permanece aberto; branch de trabalho é `v3`.
- CI do commit-base acima concluiu com sucesso.

## Pages prioritárias

Contagem física de linhas obtida do conteúdo versionado no baseline. As contagens são indicadores de inspeção, não metas artificiais de redução.

| Prioridade | Feature / Page | Linhas | Motivo inicial |
|---|---|---:|---|
| P0 | epub / epub_reader_page.dart | 774 | Estado/lifecycle complexos; revisar extrações já existentes antes de novas mudanças |
| P0 | epub / epub_library_page.dart | 731 | Importação, persistência e orquestração assíncrona |
| P0 | guest_library / collector_page.dart | 525 | Operações de biblioteca e processamento assíncrono |
| P0 | guest_library / book_form_page.dart | 505 | Formulário e regras de cadastro |
| P1 | contributions / contribution_page.dart | 490 | Orquestração de contribuição |
| P1 | reading / reading_page.dart | 413 | Estado e fluxos de leitura |
| P1 | collection / guest_transfer_page.dart | 377 | Transferência e integridade dos dados |
| P1 | auth / sign_in_page.dart | 331 | Estado de autenticação e integração |
| P1 | social / social_page.dart | 330 | Dados e estado de feed |
| P1 | premium / premium_admin_page.dart | 327 | Operações administrativas |
| P2 | home / guest_home_page.dart | 314 | Composição e apresentação |
| P2 | profile / profile_page.dart | 284 | Estado e integração de perfil |
| P2 | guest_library / organize_page.dart | 276 | Regras de organização |
| P2 | loans / loans_page.dart | 239 | Fluxos de empréstimo |
| P2 | settings / settings_page.dart | 216 | Preferências e integrações |
| P2 | collection / sync_page.dart | 209 | Coordenação de sincronização |
| P2 | account / account_page.dart | 208 | Estado de conta |
| P2 | epub / epub_library_statistics_page.dart | 158 | Apresentação de estatísticas |
| P2 | premium / premium_page.dart | 162 | Fluxos de premium |
| P2 | catalog / scan_page.dart | 143 | Captura e consulta |
| P3 | collection / edition_details_page.dart | 102 | Página compacta; validar domínio |
| P3 | collection / inventory_record_page.dart | 99 | Página compacta; validar persistência |
| P3 | guest_library / book_details_page.dart | 93 | Página compacta; validar apresentação |
| P3 | auth / recovery_page.dart | 92 | Página compacta; validar integração |
| P3 | collection / recovery_page.dart | 89 | Página compacta; validar recuperação |
| P3 | home / guest_access_page.dart | 80 | Página de acesso |
| P3 | epub / presentation/pages/* | 2 cada | Fachadas de exportação; avaliar consumidores antes de remoção |

## Ordem de trabalho

1. **Acervo e integridade:** collection, guest_library, catalog e contributions.
2. **Leitura:** epub e reading.
3. **Identidade e acesso:** auth, account e profile.
4. **Experiência e preferências:** home e settings.
5. **Recursos conectados:** social, loans, mascots e premium.

A ordem pode ser ajustada se uma dependência técnica exigir, mas não se deve fazer refatorações simultâneas que concorram pelos mesmos contratos.


## Registro de execução

### Rodada 01 — estabilização do catálogo

- A busca compartilhada por ISBN ou metadados remove a operação concluída sem devolver a própria Future na limpeza. Isso resolve seis timeouts da base `ff20052`.
- A opção de fontes externas da edição privada controla a pesquisa automática, o seletor de alternativas e o acesso ao cache público. Sem permissão, o controller consulta somente a capa pessoal. A ausência de ISBN não autoriza consultas por título.
- A fila de três vagas inclui as alternativas manuais. A resposta simulada do teste editorial declara UTF-8 para reproduzir o contrato da API.
- Validação local da rodada concluída com 330 testes Flutter, três benchmarks, teste do Foliate em Chromium, 29 testes da API com autenticação local, análise estática e comparação do OpenAPI. Não houve homologação em Android físico.
- Ainda pendentes a fiscalização do teto de 500 linhas e a refatoração das Pages. Os inventários anteriores representam os respectivos commits de referência.

### Rodada 03 — cadastro e contribuições

- O diálogo de cadastro e correção tem seu próprio widget. A validação da abrangência dos volumes originais fica no domínio.
- A fila de contribuições e a moderação passam pelo controller e pelo contrato de acesso a dados. A Page ficou abaixo de 500 linhas e saiu da lista de exceções.
- A listagem e a sincronização de exemplares retornam os dados editoriais da edição. A revisão do acervo muda na implantação para atualizar caches que ainda usavam o formato anterior.

### Rodada 04 — Collector e formulário de livros

- O Collector delega a visualização de listas, estantes e desejos a um widget, com callbacks para as ações. O controller aplica a ordenação manual, remove desejos e reutiliza a normalização de ISBN do catálogo.
- O formulário delega a captura, a seleção e a consulta de capas ao controller. A revisão de texto da fotografia tem um widget próprio.
- As duas Pages ficaram abaixo de 500 linhas e saíram da lista de exceções.

### Rodada 05 — acervo local e sincronização

- A pausa impede novos envios e a aplicação de dados baixados. Uma operação já enviada pode concluir e gravar seu recibo se a conta ainda estiver ativa. A retomada reavalia a fila e a atualização do acervo.
- O acesso às páginas de sincronização persistidas e os checkpoints passam pela fila de operações do armazenamento. Chamadas concorrentes de encerramento aguardam a mesma conclusão.
- A confirmação de envio e o cancelamento de movimento conferem se o item ainda está à frente da fila. A troca de conta preserva a operação não confirmada para uma futura retomada.
- A revisão local avança assim que o novo acervo é persistido. Se o checkpoint falhar, a tentativa seguinte pode repetir o checkpoint sem ocultar os dados já gravados.
- As rotinas mantêm os formatos de dados existentes e usam o mesmo contrato de sincronização no Workspace.

### Rodada 06 — biblioteca EPUB

- O controller coordena a preparação de lotes, a atualização de registros antigos, a restauração e a exportação de arquivos. A Page conserva o estado visual e a navegação.
- O cabeçalho e a estante são widgets independentes. A Page passou de 722 para 483 linhas e saiu da lista de exceções.
- A abertura dos leitores e as estatísticas ainda usam a caixa Hive existente. O teste de regressão verifica que pausar após persistir um arquivo na fila o deixa disponível para retomada.

### Rodada 07 — leitor EPUB clássico

- A sessão agrupa os controllers de plataforma, áudio, preferências, anotações, navegação e ciclo de vida. A tela fornece os callbacks de interface e mantém a composição do leitor.
- Rodapé, ações do painel de ajustes e comportamento de Voltar foram extraídos. Os eventos interativos de um visualizador substituído são descartados pela verificação de geração.
- A Page passou de 773 para 495 linhas. Com isso, nenhuma Page reconhecida pelo verificador excede 500 linhas. O leitor clássico ainda recebe a caixa Hive pelo contrato existente com a engine.

Na revisão da Rodada 07, o leitor passou a reconciliar o CFI antes de montar o visualizador. Após três segundos ou em caso de falha, a abertura usa o CFI local. Uma resposta que chega após o prazo não altera o registro local. A reconstrução do visualizador usa as preferências atuais, inclusive ao tentar novamente após erro. Os testes simulam a abertura remota, o timeout e a nova tentativa após mudança de fonte.

### Rodada 08 — leitura e paginômetro

- O roteador injeta o histórico local por um contrato de leitura. A Page compõe o cartão sem acessar a caixa Hive.
- O cartão reage a gravações locais e troca de assinatura ao mudar de dia ou conta. Os totais diário e acumulado vêm do jornal de trechos contabilizados e continuam separados da posição do leitor, das metas e dos registros manuais.
- O teste de integração local cobre agregação por dia, atualização após a primeira emissão e isolamento entre contas.

### Rodada 09 — autenticação, conta e perfil

- Login, cadastro, Google e recuperação usam um controller de formulário para operações, mensagens e controle de concorrência. O campo de senha tem seu próprio widget.
- A tela de conta delega preferências, exportação e exclusão a um controller e a um repositório. A confirmação destrutiva fica no diálogo, e o encerramento de sessão é condicionado à confirmação da API e à mesma conta.
- A identidade do perfil é carregada sem consultar o feed comunitário. O diálogo de destaques foi separado, e as rotas renovam as telas de conta e perfil quando muda a identidade autenticada.

### Rodada 10 — Home, configurações e navegação

- A Home compõe o painel de boas-vindas e os cartões de ação. Aparência e conta ficaram em componentes próprios de configurações.
- As regras de entrada, retorno após login, recuperação de senha e acesso local ficam em funções independentes do GoRouter. O retorno preserva parâmetros de destinos internos e rejeita redirecionamentos externos ou voltados às rotas de autenticação.
- A leitura da preferência de aparência reconhece o tema Escuro salvo pelo seletor e conserva a compatibilidade com o valor legado.

### EPUB — em andamento

- A Page ainda coordena abertura da biblioteca, retomada/importação da fila, migração de metadados legados, exportação/restauração, remoção, ajuste de capas e navegação do leitor.
- `EpubLibraryRepository` já isola caixas Hive por conta, fila persistente, atualização otimista, restauração e descarte de binários sem referências.
- `EpubImportQueue` já isola preparação, validação, limite de 10 livros, detecção de duplicatas e gravação dos arquivos.
- Extraída para `domain/epub_library_catalog.dart` a projeção de ordenação e filtragem por situação; testes unitários adicionados. A Page mantém cache e estado visual, mas delega as regras de projeção ao domínio.
- A primeira execução de CI do código extraído parou exclusivamente na verificação de formatação do novo teste. A formatação foi corrigida no commit seguinte; análise, testes e builds ainda aguardam nova execução integral. Não marcar a feature como validada até a CI confirmar.

### Guest Library — auditoria em andamento

- `CollectorPage` ainda coordena seleção e prévia de CSV/XLSX/JSON, recuperação de backup, lixeira, leitura de ISBN, conferência de exemplares, lista de desejos, filtros, ordenação e estado de tela.
- O controller foi movido para `application/controllers/collector_controller.dart`, e Page/widgets/testes passaram a consumir o novo caminho. A antiga localização permanece como export de compatibilidade; comportamento e formato de persistência foram mantidos. A lógica pura de ISBN e filtros ainda será avaliada para extração de domínio em etapa posterior.
- `data/guest_library.dart` concentra modelo `GuestCopy`, serialização, persistência Hive e operações de coleção. `data/sheet.dart` e `data/backup.dart` já isolam parsing e formato de backup, com testes de integridade e recuperação.
- Próxima extração deve preservar os formatos de backup v1/v2, IDs, ISBN equivalentes, marcações de conferência e compatibilidade das importações; não duplicar os serviços de planilha/backup existentes.
- Criado `application/guest_library_import_coordinator.dart`: a prévia de CSV/XLSX/JSON continua usando o parser existente em isolate, a contagem de ISBNs presentes é centralizada na aplicação e a gravação é delegada ao `GuestLibrary` após confirmação. Page não executa mais diretamente parsing/contagem/gravação do fluxo de importação.
- Testes adicionados para prévia, contagem de duplicatas e persistência confirmada. A validação integral desta extração ainda depende da CI; não considerar concluída antes de análise, testes e builds.


## Critérios de conclusão por feature

- Auditoria de Page, widgets, controllers, domain, data, serviços e dependências cruzadas.
- Mapa explícito do estado, regras, persistência e efeitos colaterais.
- Extração apenas de responsabilidades coesas e justificadas.
- Testes unitários para regras e coordenações extraídas; testes de integração para persistência/fluxos quando necessário.
- Formatação, análise estática e testes afetados aprovados.
- Regressão de navegação e fluxos offline/online aplicáveis.
- Builds Android Debug, Android Release/App Bundle e Web na validação consolidada.
- Documentação atualizada com achados, mudanças e limitações de validação.

## Regra de qualidade

Uma feature não será marcada como concluída apenas por reduzir linhas ou criar diretórios. O comportamento anterior deve ser preservado, os limites entre camadas precisam ser reais e os testes devem demonstrar as responsabilidades extraídas. Profiling em dispositivo físico será distinguido de benchmarks automatizados.
