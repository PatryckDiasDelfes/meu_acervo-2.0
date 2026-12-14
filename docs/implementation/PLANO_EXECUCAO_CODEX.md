# Meu Acervo 2.0 — Auditoria técnica e plano mestre de execução do Codex

**Data da auditoria:** 07/12/2026  
**Repositório:** PatryckDiasDelfes/meu_acervo-2.0  
**Branch auditada como baseline:** main  
**Commit de referência:** 83ddb29e7e43bcd1b5aac559bd2702e6f75ebc82  
**Versão Flutter:** 3.50.1  
**Versão Node:** 24.22.3  
**Versão declarada do aplicativo:** 0.9.0+9

**Finalidade:** orientar o Codex a auditar, corrigir, completar e validar o produto sem apagar decisões existentes, duplicar módulos ou declarar concluído algo que não foi testado.

---

# 0. INSTRUÇÃO EXECUTIVA AO CODEX

Você está trabalhando no Meu Acervo 2.0, um produto parcialmente implementado. **Não trate este repositório como um projeto vazio e não comece uma reconstrução geral.** Já existe uma base Flutter, uma API NestJS, banco PostgreSQL/Supabase, documentação de produto, fluxos funcionais, migrações e módulos implementados.

Seu trabalho é transformar a base existente em uma aplicação coerente, estável, segura e validada, completando as lacunas identificadas nesta auditoria.

## 0.1. Regras inegociáveis

1. Leia este documento, AGENTS.md, README.md, a Especificação Mestra, READ.ME.Banco e os documentos de fluxo v0.3 a v0.9 antes de alterar código.
2. Leia também a especificação do EPUB em docs/leitor-epub.md, disponível na branch/PR docs/especificacao-leitor-epub (PR #3). Ela é a especificação detalhada mais recente dessa funcionalidade.
3. Inspecione o estado real da branch atual antes de começar. Este documento foi produzido a partir da main no commit indicado e de PRs abertas em 07/12/2026. O repositório pode ter avançado.
4. Verifique as PRs abertas antes de duplicar trabalho. Não faça merge automático de PRs apenas porque elas existem.
5. Preserve dados, contratos, identificadores, migrações e comportamentos que já funcionam.
6. Não substitua uma funcionalidade real por mock, protótipo, tela estática ou botão sem ação.
7. Não concentre regra de negócio em widgets Flutter.
8. Não permita acesso direto do cliente a operações críticas no banco.
9. Não exponha service-role key, segredo JWT, token de pagamento ou qualquer segredo no Flutter, Web, logs ou repositório.
10. Não altere migrações já aplicadas. Crie novas migrações aditivas, versionadas e compatíveis.
11. Não execute operação destrutiva, alteração de produção, exclusão de dados ou mudança irreversível sem aprovação explícita do proprietário.
12. Não introduza microserviços, Redis, broker, observabilidade paga ou dependências pesadas sem necessidade demonstrada.
13. Não reintroduza Next.js. O cliente oficial é Flutter para Android e Web.
14. Não presuma que uma biblioteca EPUB funciona no Android e no Web só porque compila em uma plataforma.
15. Não declare tarefa concluída sem evidência: comando executado, resultado, teste, build ou verificação manual reproduzível.
16. Quando encontrar uma decisão de produto realmente ausente, registre a lacuna, apresente opções com impactos e pare somente aquela parte que dependa da decisão. Continue tarefas independentes.
17. Trabalhe em branch própria e entregue por Pull Request. Não faça commit direto na main.

## 0.2. Método de trabalho

Antes de implementar cada fase:
- Liste os arquivos e módulos envolvidos.
- Identifique os contratos existentes.
- Leia controllers, repositories, datasources, entidades, DTOs, endpoints, migrações e testes relacionados.
- Registre o comportamento atual.
- Escreva os critérios de aceite.
- Implemente a menor mudança coerente.
- Rode os testes específicos e a suíte aplicável.
- Atualize a documentação.
- Informe limitações e pendências.

Não faça uma alteração gigantesca que misture autenticação, acervo, EPUB, cobrança e Social em um único commit.

---

# 1. ESTADO DO REPOSITÓRIO NA AUDITORIA

## 1.1. Estrutura e stack identificadas

O repositório já contém:
- apps/client: aplicativo Flutter.
- apps/api: API NestJS + TypeScript.
- supabase: configuração e migrações do banco.
- docs: especificações e documentação de produto/engenharia.
- tooling: scripts e infraestrutura local.
- .github/workflows: CI e workflows de build.
- AGENTS.md: instruções para agentes.
- README.md: visão e instruções de execução.
- READ.ME.Banco: guia de API, PostgreSQL, Supabase e homologação.

Stack observada:

| Camada | Tecnologia |
|---|---|
| Cliente | Flutter + Dart |
| Navegação | GoRouter |
| Estado | Provider / ChangeNotifier |
| Backend | NestJS + TypeScript |
| API | REST + OpenAPI |
| Banco | PostgreSQL |
| Autenticação | Supabase Auth |
| Arquivos/imagens | Supabase Storage e armazenamento privado local, conforme ambiente |
| Cliente HTTP | package http |
| Tema | Material UI do projeto + tokens próprios |
| CI | GitHub Actions |
| Preview Web | Vercel |

Versões verificadas na baseline:
- Flutter: 3.50.1.
- Node: 24.22.3.
- API: NestJS 12.6.3.
- Constraint Dart do cliente: ^3.14.0.
- Aplicativo: 0.9.0+9.

Não reduza versões de SDK ou dependências para contornar erro. Primeiro entenda o motivo e mantenha lockfiles coerentes.

## 1.2. Módulos encontrados no backend

O AppModule registra:
- Catalog.
- Collection.
- Reading.
- Organization.
- Portability.
- Contributions.
- Social.
- Covers.
- Billing.
- Account.

Também existe endpoint de saúde /health.

## 1.3. Módulos encontrados no Flutter

A aplicação já possui áreas ou componentes para:
- Auth e recuperação de senha.
- Conta.
- Catálogo e prévias de capas.
- Acervo e workspace.
- Contribuições/moderação.
- Empréstimos/organização.
- Mascotes.
- Premium e administração Premium.
- Leitura e Paginômetro.
- Social.
- Perfil.
- Configurações.
- Navegação principal.

A existência de um módulo ou uma tela não prova que todos os requisitos daquele domínio estejam completos. Verifique implementação, persistência, autorização, tratamento de falhas e testes.

## 1.4. Navegação existente

A navegação inferior em acervo_navigation.dart já contém cinco destinos, nesta ordem:
1. Acervo — /acervo.
2. Leitura — /leitura.
3. Home — /.
4. Perfil — /perfil.
5. Configurações — /configuracoes.

A Home é construída com SocialPage(home: true). A Home utiliza HomeHeader, saudação, Paginômetro e seção de comunidade/feed.

Preserve essa estrutura. Não crie outro shell, outra barra inferior ou um segundo aplicativo para o EPUB.

## 1.5. Design system existente

O código já possui AppColors e AppTheme.

Tokens observados em app_colors.dart:
- Verde principal: #8FAD15.
- Azul secundário: #001489.
- Marfim: #FFFFD0.
- Tinta oliva: #455600.
- Painel claro: #F5F2B9.
- Controle claro: #EBE8AF.
- Canvas escuro: #191D17.
- Painel escuro: #252A20.
- Controle escuro: #343A2A.
- Texto escuro: #F0F0D1.

Fontes já declaradas no pubspec.yaml:
- Space Grotesk.
- Inter.

Aplique os tokens existentes e valide contraste, legibilidade e consistência. Não crie outra paleta paralela. A cor marfim atual deve ser mantida como token existente até que o proprietário aprove eventual ajuste; não a substitua silenciosamente.

Direção de produto: identidade editorial/literária, colecionável e geek, com cantos arredondados, efeitos moderados, hierarquia clara e capas valorizadas. Não transformar a interface em dashboard administrativo genérico.

---

# 2. PRs E BRANCHES IDENTIFICADAS

Na data da auditoria foram encontradas estas PRs abertas:

| PR | Branch | Estado | Conteúdo |
|---|---|---|---|
| #1 | fix/android-sdk-workflow | Aberta, não Draft | Ajuste do workflow Android e validação de variáveis |
| #2 | feature/epub-reader-library | Aberta, Draft | Primeira implementação da biblioteca/leitor EPUB |
| #3 | docs/especificacao-leitor-epub | Aberta | Especificação detalhada do leitor EPUB |

Links:
- PR #1: https://github.com/PatryckDiasDelfes/meu_acervo-2.0/pull/1
- PR #2: https://github.com/PatryckDiasDelfes/meu_acervo-2.0/pull/2
- PR #3: https://github.com/PatryckDiasDelfes/meu_acervo-2.0/pull/3

## 2.1. PR #1 — build Android

A PR troca a instalação manual de pacotes Android por android-actions/setup-android@v3 e ajusta a validação de variáveis do script de build.

A PR deve ser revisada e validada. Não presuma que o APK está homologado só porque o deploy Web está Ready.

Verificar:
- Instalação do SDK e NDK.
- Licenças Android.
- flutter pub get --enforce-lockfile.
- Variáveis SUPABASE_URL, SUPABASE_PUBLISHABLE_KEY e API_BASE_URL.
- Build APK.
- Inicialização do APK com ambiente válido.
- Comunicação real com Auth e API.
- Ausência de segredos no artefato.

## 2.2. PR #2 — implementação EPUB atual

A PR adiciona quatro arquivos/alterações principais:
- apps/client/lib/features/epub/presentation/pages/epub_library_page.dart.
- apps/client/lib/features/home/presentation/widgets/home_header.dart.
- apps/client/lib/main.dart.
- apps/client/pubspec.yaml.

Dependências adicionadas na branch:
- flutter_epub_viewer.
- hive_ce.
- hive_ce_flutter.

A implementação atual é um protótipo funcional inicial, não uma entrega final.

O próprio texto da PR registra que ainda não foram executados flutter pub get, flutter analyze, testes, nem leitura real de EPUB em Android/Web.

**Não fazer merge automático da PR #2.** Reaproveitar o que for útil, corrigir a arquitetura e validar a engine antes de integrar.

## 2.3. PR #3 — especificação EPUB

A PR contém docs/leitor-epub.md, documento de aproximadamente 927 linhas.

É a especificação detalhada para a funcionalidade EPUB, com:
- Objetivo e fluxo central.
- Direção visual.
- Biblioteca.
- Importação.
- Leitor imersivo.
- Progresso e retomada.
- Histórico.
- Integração com Paginômetro e catálogo.
- Persistência e offline.
- Avaliação da engine.
- Segurança.
- Testes.
- Critérios de aceite.
- Relatório obrigatório do Codex.

Ler o documento integralmente antes de implementar EPUB. Se houver divergência entre o código provisório da PR #2 e a especificação, a especificação e as decisões de produto prevalecem.

---

# 3. ACHADOS PRIORITÁRIOS DA AUDITORIA

## P0 — Bloqueadores e divergências que precisam ser resolvidos

### P0.1. Autenticação global impede o modo sem login

**Evidência:** em apps/client/lib/main.dart, o redirect global do GoRouter faz:
- Se não autenticado e não estiver em /entrar, redireciona para /entrar.
- A exceção é a recuperação de senha.

Isso bloqueia inclusive /acervo.

**Conflito de produto:** o planejamento aprovado permite iniciar o aplicativo sem login e gerenciar o acervo básico sem autenticação. Recursos vinculados à conta, Social e outras ferramentas podem exigir login, mas o gerenciamento do acervo não deve ser bloqueado por uma tela de autenticação obrigatória.

**O que fazer:**
1. Mapear o fluxo atual de autenticação, repositórios remotos, banco, IDs e persistência.
2. Criar uma matriz de acesso por funcionalidade.
3. Permitir entrada no Acervo como visitante.
4. Implementar persistência local segura para dados de visitante.
5. Garantir que o visitante consiga criar, editar, listar, organizar e remover registros do próprio acervo local.
6. Preservar UUIDs e referências dos registros para uma futura migração.
7. Ao criar conta ou entrar, oferecer fluxo de incorporação/mesclagem dos dados locais.
8. A mesclagem deve ser idempotente e nunca sobrescrever silenciosamente registros remotos.
9. Resolver conflitos com prévia e política explícita.
10. Não enviar dados locais para uma conta diferente sem confirmação.
11. Proteger rotas e ações que realmente exigem conta.
12. Exibir convites de login apenas nos pontos em que a autenticação é necessária.

**Exemplo de aceite:** uma pessoa instala o aplicativo, abre Acervo, cadastra cinco livros e fecha o app. Ao abrir novamente, os cinco registros continuam disponíveis. Ela cria uma conta depois e consegue incorporar esses registros sem duplicar ou perder exemplares.

**Atenção:** a persistência de visitante e a mesclagem com conta são uma mudança arquitetural. Antes de implementar, apresente um ADR curto com estratégia, conflitos, armazenamento local, segurança e migração. A decisão de produto (Acervo básico sem login) já está aprovada; não volte a exigir cadastro para essa área.

### P0.2. EPUB está fora da main e a PR de implementação não foi validada

A rota /epubs, o cartão de acesso e a página EPUB aparecem na branch feature/epub-reader-library, não na main auditada.

A implementação atual:
- Guarda bytes e metadados mínimos em um box Hive.
- Usa nome do arquivo como título.
- Verifica extensão e assinatura ZIP superficial.
- Salva CFI e percentual em onRelocated.
- Exibe uma lista simples.
- Abre o viewer com AppBar sempre visível.

Ainda não atende à especificação completa.

**Ação:** seguir a seção 8 deste plano e a especificação docs/leitor-epub.md.

### P0.3. Compatibilidade da engine EPUB não comprovada

A dependência flutter_epub_viewer foi adicionada na PR #2, mas não há evidência de leitura real validada em Android e Web.

Antes de construir toda a interface sobre ela:
- Conferir suporte real e atual à versão Flutter usada.
- Validar EPUB 2 e EPUB 3.
- Validar Android e Web em navegadores reais.
- Validar fontes, CSS, imagens, sumário, navegação, CFI e lifecycle.
- Medir arquivos grandes.
- Confirmar comportamento offline.
- Documentar limitações.

Não assumir que uma implementação baseada em WebView ou plugin nativo funciona igual no Web.

Se necessário, criar uma abstração de engine para permitir implementação específica por plataforma sem acoplar domínio e interface a um plugin.

### P0.4. Build Android ainda requer validação

A PR #1 está aberta. A PR #2 também declara ausência de validação Flutter. O status retornado na auditoria mostrou deploy Vercel, mas isso não comprova build Android nem execução funcional.

Executar os workflows e registrar resultados reais.

### P0.5. Hospedagem e ambiente integrado

READ.ME.Banco informa que:
- O desenvolvimento local usa PostgreSQL/Supabase Auth local.
- A aplicação de migrações no Supabase hospedado ficou para etapa posterior.
- A hospedagem da API NestJS precisa ser resolvida antes de staging/produção.
- Mercado Pago e credenciais reais ainda dependem de homologação.

Não confundir preview Vercel com ambiente de produção integrado. Mapear API, banco, Auth, Storage, CORS, variáveis, domínio, webhooks e disponibilidade.

## P1 — Funcionalidades que precisam de validação funcional e refinamento

- Biblioteca EPUB completa.
- Acervo sem login e migração de visitante.
- Consistência entre Obra, Edição, Volume e Exemplar.
- Catálogo global e moderação.
- Organização física e movimentação de exemplares.
- Paginômetro, releituras e deduplicação.
- Fluxo integral de empréstimos.
- Social e privacidade.
- Perfil e livros em destaque.
- Mascotes, XP e recompensas.
- Importação/exportação.
- Conta, privacidade e exclusão.
- Premium, cobrança e entitlements.
- Responsividade e acessibilidade.

## P2 — Preparação para lançamento

- Homologação real do Supabase hospedado.
- Homologação de cobrança e webhooks.
- Política de retenção e exclusão.
- Verificação de backups e restauração.
- Observabilidade mínima sem contratar ferramentas desnecessárias.
- Teste de carga compatível com a escala planejada.
- Revisão de LGPD, privacidade, termos e comunicação.
- Testes completos de Android e Web.

---

# 4. PRINCÍPIOS DO PRODUTO QUE DEVEM SER PRESERVADOS

O Meu Acervo não é apenas uma lista de livros. É uma plataforma literária que combina colecionismo, leitura, identidade e comunidade.

## 4.1. Separar propriedade, leitura e compartilhamento

- Possuir um exemplar não é requisito para acompanhar a leitura.
- Ler um arquivo digital não significa possuir uma edição física.
- Publicar uma atividade não torna a biblioteca inteira pública.

Exemplo: a pessoa lê um EPUB emprestado. O progresso pertence à atividade de leitura, mas o livro não precisa aparecer como exemplar de sua propriedade.

## 4.2. Obra → Edição → Exemplar

Preservar a distinção:
- Obra: identidade intelectual.
- Edição: publicação concreta.
- Exemplar: unidade individual pertencente ao usuário.

Exemplo: uma obra pode ter edição brasileira, edição inglesa e edição digital. O usuário pode possuir dois exemplares físicos de uma edição. Cada exemplar tem sua localização e histórico próprios.

## 4.3. Catálogo global e acervo pessoal

Dados bibliográficos globais não devem ser misturados com propriedade e privacidade do usuário.

O catálogo global deve ser reutilizável. O acervo, os exemplares, os locais, os empréstimos e as preferências são particulares.

## 4.4. Leitura não linear

Marcar capítulos 2 e 80 como lidos não marca automaticamente capítulos 3 a 79.

O sistema preserva lacunas. Um volume só é concluído quando todos os capítulos associados estiverem efetivamente concluídos.

## 4.5. Privacidade por padrão

Atividades sociais automáticas nascem privadas por padrão, conforme o fluxo v0.4. O usuário escolhe o que publicar.

## 4.6. Dados do usuário não podem ficar reféns do Premium

O plano pago pode limitar recursos adicionais, mas não deve corromper, apagar imediatamente ou tornar inacessíveis os dados que o usuário criou.

---

# 5. FASE 0: BASELINE E DIAGNÓSTICO REPRODUZÍVEL

**Objetivo:** conhecer o estado atual antes de alterar qualquer coisa.

## Tarefas

1. Confirmar branch e commit.
2. Verificar todas as PRs abertas e seus arquivos alterados.
3. Verificar git status e evitar sobrescrever trabalho existente.
4. Ler documentação obrigatória.
5. Mapear a estrutura real de apps/client/lib, apps/api/src, supabase/migrations, docs e tooling.
6. Mapear rotas, controllers, repositories, datasources e entidades.
7. Mapear endpoints REST e contratos OpenAPI.
8. Mapear tabelas, schemas, policies RLS, triggers, funções e seeds.
9. Mapear testes existentes e o que cada um realmente cobre.
10. Executar baseline de validação antes das mudanças.

## Comandos de referência

A partir da raiz:

~~~bash
flutter --version
node --version
npm --version
git status --short
git branch --show-current
~~~

Flutter:

~~~bash
cd apps/client
flutter pub get --enforce-lockfile
dart format --output=none --set-exit-if-changed lib test
flutter analyze
flutter test
~~~

API:

~~~bash
npm --prefix apps/api ci
npm --prefix apps/api run lint
npm --prefix apps/api run typecheck
npm --prefix apps/api test
npm --prefix apps/api run openapi
~~~

Supabase local, quando Docker estiver disponível:

~~~bash
supabase start
supabase db lint --local --level error --fail-on error
supabase test db
supabase stop
~~~

Se algum comando não puder ser executado, registrar exatamente:
- comando;
- ambiente;
- erro;
- consequência;
- o que ainda pode ser validado.

Não declarar sucesso com base em leitura estática do código.

## Entregável da Fase 0

Criar/atualizar relatório de baseline com:
- commit auditado;
- branches e PRs;
- arquivos relevantes;
- comandos;
- resultados;
- falhas;
- funcionalidades confirmadas;
- funcionalidades apenas documentadas;
- funcionalidades sem teste;
- divergências entre documentação e código.

---

# 6. FASE 1: AUTENTICAÇÃO, MODO VISITANTE E INTEGRIDADE DO ACERVO

**Prioridade:** P0.

## 6.1. Matriz de acesso

Criar documentação explícita de quais recursos são:
- livres/visitante;
- exigem conta;
- exigem Premium;
- exigem permissão administrativa.

O Acervo básico deve ser acessível sem login.

Recursos sociais, operações vinculadas a outras contas, empréstimos entre usuários, sincronização, administração e demais operações autenticadas devem respeitar suas regras de conta.

Não fazer apenas uma exceção no redirect e deixar o controller chamar uma API que exige JWT. O modo visitante precisa funcionar de ponta a ponta.

## 6.2. Persistência de visitante

Implementar repositório local separado por abstração, sem espalhar verificações de autenticação em widgets.

Requisitos:
- Criar, listar, editar e remover acervos e exemplares.
- Persistir após reinicialização.
- Preservar UUIDs.
- Tratar erros e corrupção local.
- Não vazar dados entre perfis/contas no mesmo dispositivo.
- Não depender de rede para operações locais básicas.
- Permitir exportação dos dados do visitante.
- Não apagar dados locais durante login/logout.

A escolha de tecnologia deve considerar as dependências existentes e a estratégia offline. Drift/SQLite foi considerado na arquitetura, mas não deve ser adicionado sem ADR que compare opções e justifique custo, Web e migração.

## 6.3. Migração/mesclagem para conta

Exemplo: visitante cadastrou 12 exemplares, cria conta e já possui 3 registros remotos.

A operação precisa:
- apresentar prévia;
- reconhecer IDs já existentes;
- evitar duplicatas;
- preservar exemplares individuais;
- preservar dados locais não encontrados remotamente;
- não sobrescrever metadados globais sem permissão;
- ser repetível sem duplicar registros;
- informar conflitos e resultados.

Criar testes com duas contas e dados de visitante. Uma conta nunca pode receber dados de outra.

## 6.4. Rotas protegidas por recurso

Revisar GoRouter e SessionController.

Não usar autenticação global para bloquear tudo. A proteção deve ser aplicada por rota/ação. Preservar recuperação de senha e redirecionamento de sessão.

---

# 7. FASE 2: ACERVO E CATÁLOGO

**Prioridade:** P1, com dependência da Fase 1.

## 7.1. Catálogo global

Validar:
- busca por título, autor, editora e ISBN;
- filtros por livros, mangás e quadrinhos;
- deduplicação;
- relação obra/edição/volume;
- cadastro manual;
- sugestão de correção;
- moderação antes de publicar alterações globais;
- imagens/capas e direitos;
- tratamento de dados incompletos.

Não bloquear cadastro manual quando a fonte externa não encontra o item.

### ISBN e exceções

Há documentos que registram ISBN obrigatório para edição física e fluxos v0.4 que permitem cadastro manual com identificação de edição, com editora/ISBN opcionais. O próprio contrato docs/catalogo-acervo.md deixa exceções e moderação em aberto.

**Resolver essa divergência como regra de produto antes de impor validação rígida.** Não quebrar dados legados nem impedir publicações que legitimamente não possuem ISBN.

## 7.2. Cadastro por quantidade

O contrato atual permite registrar lote de 1 a 1.000 exemplares em uma operação, com UUID por exemplar e idempotência por identificador de registro.

Validar:
- transação atômica;
- UUID individual;
- idempotência;
- conflito de payload para mesmo identificador;
- concorrência;
- limite por operação, sem limite total artificial;
- prévia e confirmação no Flutter.

Exemplo: cadastrar três cópias de uma edição cria três exemplares individualizados, não uma única linha com quantidade 3.

## 7.3. Organização física

O fluxo v0.3 descreve estantes por acervo e mudança de localização por exemplar, preservando UUID. O movimento deve recusar comandos desatualizados.

Validar:
- criação e edição de estantes/locais;
- listagem;
- destino;
- movimento de um exemplar;
- consistência concorrente;
- histórico, se já implementado;
- comportamento de exemplares emprestados;
- atualização visual sem recarregar todo o app desnecessariamente.

Não inventar movimentação em lote ou hierarquia complexa se não estiver aprovada.

## 7.4. Capas

A v0.5 define capas privadas por conta e edição, recebidas por câmera/galeria, validadas pela API e normalizadas para WebP.

Validar:
- JPG, PNG e WebP;
- tamanho máximo configurado;
- normalização;
- autorização;
- bucket privado;
- URL assinada quando aplicável;
- remoção de capa;
- exclusão de conta;
- falhas parciais;
- não remover capa se houver operação bloqueada por empréstimo ativo.

O histórico de commits contém correções para impedir exclusão durante empréstimo ativo e preservar a remoção de capas antes da exclusão de conta. Não reintroduzir regressões nesses casos.

---

# 8. FASE 3: BIBLIOTECA DIGITAL E LEITOR EPUB

**Prioridade:** P0/P1.  
**Especificação principal:** docs/leitor-epub.md na PR #3.

Esta seção resume os pontos essenciais. A especificação de 927 linhas deve ser lida integralmente e prevalece para detalhes visuais e funcionais.

## 8.1. Resultado esperado

O usuário abre a aba existente Leitura, importa um EPUB, encontra-o na biblioteca, abre o livro em um leitor imersivo, lê, fecha e retorna exatamente ao ponto salvo.

O EPUB complementa o acompanhamento de obras/capítulos e o Paginômetro já existentes. Não deve substituir a página de leitura atual nem apagar marcação não linear.

## 8.2. Importação

Implementar:
- seletor de arquivo compatível com plataforma;
- validação estrutural real do EPUB;
- tratamento de EPUB 2 e EPUB 3;
- extração de título, autor, idioma, identificador, editora e metadados disponíveis;
- extração da capa;
- extração do sumário/TOC;
- validação de container.xml e OPF;
- hash para detectar duplicatas;
- tratamento de arquivo corrompido;
- cancelamento;
- falha de armazenamento;
- progresso de importação;
- arquivos grandes;
- limpeza de temporários;
- mensagens acionáveis em pt-BR.

A validação atual da PR #2 verifica somente extensão .epub e bytes iniciais de ZIP. Isso não prova que o pacote EPUB é válido.

Não usar nome de arquivo como única fonte de título. Exemplo: 9780000000000_download_final.epub pode conter o título editorial correto dentro do OPF.

## 8.3. Armazenamento

A implementação provisória guarda os bytes completos em um registro Hive dinâmico. Não assumir que essa estratégia é suficiente para arquivos grandes ou todas as plataformas.

Definir:
- repositório de biblioteca EPUB;
- armazenamento binário por plataforma;
- armazenamento de metadados separado;
- identificador estável do arquivo;
- integridade/hash;
- versão do schema local;
- migração de registros;
- limites de tamanho justificados;
- tratamento de quota no navegador;
- backup/sincronização somente conforme a matriz Free/Premium aprovada;
- limpeza segura;
- comportamento offline.

Não enviar automaticamente EPUB protegido ou conteúdo do usuário para um servidor. A leitura local deve permanecer possível. A política de sincronização deve respeitar a especificação e a privacidade.

## 8.4. Biblioteca visual

A tela Leitura deve integrar:
- livro em leitura/continuar lendo;
- importação;
- grade e lista;
- 2, 3 ou 4 colunas quando aplicável;
- capas;
- título e autor;
- progresso;
- busca;
- filtros;
- ordenação;
- estados vazios;
- erro;
- carregamento;
- menu de ações;
- remoção da biblioteca;
- exclusão de arquivo com confirmação;
- metadados;
- vínculo opcional com Obra/Edição do catálogo.

Distinguir:
- remover da biblioteca;
- excluir o binário;
- desvincular do catálogo.

Não apagar um arquivo compartilhado ou referenciado sem confirmar a política de propriedade.

## 8.5. Leitor imersivo

**Decisão expressa:** a leitura deve ocupar praticamente toda a tela, semelhante à experiência Kindle.

Durante a leitura:
- esconder barra superior;
- esconder navegação inferior;
- esconder ferramentas;
- deixar o conteúdo como foco;
- respeitar margens e tipografia;
- evitar elementos permanentes que reduzam a área útil.

Ao tocar na área central/área definida:
- revelar controles;
- oferecer ação clara para ocultá-los;
- não alterar acidentalmente a página;
- permitir que o usuário continue lendo sem distrações.

Controles e recursos a implementar conforme especificação:
- navegação anterior/próxima;
- sumário;
- progresso;
- configurações de leitura;
- tema claro/escuro/sépia;
- tamanho e família de fonte quando suportados;
- espaçamento e margens;
- retorno à biblioteca;
- restauração do estado.

Não desenhar controles que não estejam conectados a ações reais.

## 8.6. Posição e retomada

Persistir localizador estável (por exemplo CFI, se suportado pela engine) e progresso.

Requisitos:
- salvar automaticamente;
- salvar ao mudar de capítulo/página;
- salvar ao sair;
- salvar ao ir para background;
- evitar gravações excessivas;
- não regredir posição por gravações atrasadas;
- restaurar posição após reiniciar;
- lidar com arquivo substituído/corrompido;
- permitir reiniciar progresso com confirmação;
- preservar histórico quando reiniciar, salvo ação explícita de apagar histórico.

A implementação atual salva CFI e percentual em onRelocated; isso é um início, mas não cobre lifecycle, histórico, concorrência e migração.

## 8.7. Sessões e Paginômetro

Registrar sessões de leitura de maneira idempotente.

Distinguir:
- progresso/localizador do livro;
- páginas estruturais do EPUB, quando existirem;
- percentual estimado;
- tempo efetivo de leitura;
- páginas registradas manualmente;
- páginas automaticamente contabilizadas.

Não converter percentual estimado em quantidade exata de páginas sem uma regra explícita e confiável.

Não contabilizar tempo com o app parado ou em background. Evitar duplicidade ao retomar sessão.

Integrar ao Paginômetro existente sem duplicar páginas. Se a engine não fornece página editorial confiável, apresentar percentual/progresso estimado sem inventar páginas.

## 8.8. Segurança EPUB

- Scripts embutidos desativados.
- Validar pacote e caminhos.
- Evitar path traversal em extração.
- Não confiar em metadados.
- Não abrir links externos sem ação consciente.
- Não executar conteúdo ativo.
- Tratar conteúdo malformado.
- Não expor caminhos locais ou dados privados.
- Limitar uso de memória e recursos.

## 8.9. Engine e plataformas

Antes de fixar dependência:
- testar Android;
- testar Web em navegador real;
- testar EPUB 2 e 3;
- testar imagens, CSS, fontes, tabelas, notas e links internos;
- testar TOC;
- testar CFI;
- testar rotação/redimensionamento;
- testar teclado/mouse no Web;
- testar lifecycle mobile;
- testar offline;
- medir arquivos grandes.

Se a engine escolhida não atender, comparar alternativas e criar uma abstração. Não esconder limitações nem marcar como multiplataforma sem prova.

## 8.10. Testes EPUB obrigatórios

- EPUB válido com capa.
- EPUB sem capa.
- Metadados ausentes.
- Arquivo ZIP inválido.
- OPF ausente.
- EPUB 2.
- EPUB 3.
- Duplicata idêntica.
- Mesmo título com bytes diferentes.
- Importação cancelada.
- Quota insuficiente.
- Arquivo grande.
- Grade/lista.
- Pesquisa/filtro/ordenação.
- TOC.
- Controles imersivos.
- Temas e configurações.
- Posição restaurada.
- App encerrado inesperadamente.
- Sessão sem duplicação.
- Offline.
- Android real/emulador.
- Web real.
- Acessibilidade e teclado.

---

# 9. FASE 4: LEITURA NÃO LINEAR E PAGINÔMETRO

A página de leitura existente já implementa acompanhamento de obras e capítulos, seleção explícita e Paginômetro. Preserve e complete.

## 9.1. Leitura por capítulos

A v0.3 define:
- progresso por obra e conta;
- leitura independente de posse;
- seleção explícita;
- volume reflete capítulos associados à edição;
- lacunas preservadas.

A v0.4 define que o plano gratuito mantém seleção explícita por capítulo e Premium pode marcar/desmarcar intervalo no servidor.

A tela reading_page.dart já contém:
- busca de obra;
- seleção de capítulos;
- seleção por toque;
- seleção por arraste;
- marcação/desmarcação;
- marcação de intervalo para Premium;
- conclusão de volume;
- registro manual de páginas;
- meta diária;
- releituras.

Validar comportamento e testes. Não reescrever sem necessidade.

## 9.2. Regras de XP

A v0.5 registra:
- 1 XP por capítulo lido pela primeira vez;
- 100 XP por nível;
- desmarcar e remarcar não duplica XP.

A releitura não gera XP, conforme refinamento v0.8.

## 9.3. Paginômetro

A v0.3 define:
- páginas catalogadas;
- páginas lidas;
- páginas do dia;
- meta opcional;
- capítulos sem paginação não geram páginas artificiais.

A v0.8 define:
- releitura explícita por capítulo;
- releitura conta uma vez por capítulo em dia posterior à primeira leitura;
- releitura não gera XP;
- histórico de sete dias;
- registro manual pode ser adicional ou total do dia;
- quando informado total do dia, somar apenas diferença que exceder contagem automática;
- registros antigos continuam como adicionais.

A tela page_meter.dart já mostra páginas do dia, meta e histórico de sete dias quando disponível.

Validar:
- fuso local;
- mudança de data;
- correção retroativa;
- deduplicação;
- total manual versus adicional;
- releituras;
- capítulos sem paginação;
- integração EPUB;
- offline;
- idempotência.

Não converter capítulos em páginas sem número editorial conhecido.

---

# 10. FASE 5: EMPRÉSTIMOS E ORGANIZAÇÃO

A API já possui módulo OrganizationModule, e o Flutter possui telas/repositórios de empréstimos. A v0.3 e v0.6 registram fluxos específicos.

## 10.1. Fluxo de empréstimo

Regras documentadas:
- proprietário registra o empréstimo;
- destinatário confirma recebimento;
- destinatário solicita devolução;
- proprietário confirma retorno;
- exemplar volta à disponibilidade do proprietário;
- ambas as partes têm histórico e notificações internas.

A v0.6 acrescenta:
- proprietário pode definir vencimento;
- vencimento vale até o fim do dia no fuso do dispositivo;
- lembrete interno ao destinatário 24 horas depois do vencimento, se o empréstimo continuar ativo e o exemplar estiver com ele;
- processamento a cada 15 minutos pelo Supabase Cron com recuperação de lembretes atrasados;
- no máximo um lembrete por vencimento;
- antes do recebimento, proprietário solicita cancelamento e destinatário confirma;
- depois do recebimento, encerramento segue fluxo de devolução.

## 10.2. Testes obrigatórios

- empréstimo pendente;
- recebimento confirmado;
- devolução solicitada;
- devolução confirmada;
- cancelamento antes do recebimento;
- bloqueio de cancelamento indevido;
- prazo ausente;
- prazo existente;
- virada de fuso/data;
- lembrete único;
- job reiniciado;
- empréstimo duplicado;
- exemplar já emprestado;
- isolamento entre proprietário e destinatário;
- tentativa de excluir/mover exemplar com empréstimo ativo.

Exemplo: João recebeu três exemplares e devolveu dois. O terceiro deve continuar emprestado. A devolução não pode encerrar indevidamente os três.

---

# 11. FASE 6: SOCIAL, PERFIL E PRIVACIDADE

## 11.1. Social

A v0.4 define:
- publicações manuais;
- atividades automáticas de leitura;
- atividade automática desativável nas preferências;
- atividade nasce privada por padrão;
- usuário escolhe publicar;
- bloqueio recíproco de visibilidade no feed;
- desbloqueio restaura visibilidade segundo permissões;
- denúncias;
- moderação pode arquivar denúncia ou ocultar atividade.

A v0.5 acrescenta:
- curtir;
- comentar;
- seguir contas;
- filtrar feed pelas contas seguidas;
- privacidade e bloqueio também valem para interações.

Mensagens privadas foram adiadas na especificação mestra. Não implementar chat/DM no escopo sem aprovação.

## 11.2. Home

A Home é o destino central da navegação e deve manter:
- saudação personalizada;
- Paginômetro no topo da área de atividade;
- feed/comunidade;
- atualizações coerentes;
- estados de carregamento e erro;
- atalhos aprovados.

As saudações usam variações por período do dia e evitam repetição consecutiva, conforme HomeHeader e GreetingPicker.

## 11.3. Perfil

O perfil representa identidade literária e colecionável, não apenas estatísticas.

A decisão posterior do produto estabelece até quatro livros em destaque, selecionados manualmente pelo próprio usuário, sempre respeitando privacidade do acervo.

Validar:
- dados públicos e privados;
- seleção manual;
- limite máximo de quatro;
- remoção/substituição;
- livro excluído ou removido do acervo;
- não expor biblioteca completa;
- identidade e handle público;
- integração com seguir e feed.

## 11.4. Bloqueio e denúncia

Testar efeitos de bloqueio sobre:
- feed;
- perfil;
- comentários;
- curtidas;
- avaliações;
- seguidores;
- empréstimos já existentes.

Não cancelar empréstimos automaticamente ao bloquear alguém. A v0.4 especifica que empréstimos existentes seguem seus próprios estados.

---

# 12. FASE 7: MASCOTES E GAMIFICAÇÃO

A especificação mestra e os fluxos registram cinco gatos iniciais, cada um com cor, raça, nome e personalidade próprios.

Regras:
- IDs permanentes;
- atribuição inicial aleatória entre elegíveis;
- atribuição persistida na conta;
- desativar elegibilidade afeta novas atribuições, não usuários já associados;
- separar isActive de isAvailableForAssignment;
- catálogo extensível por dados/metadados/assets;
- adicionar mascotes sem reescrever distribuição ou telas.

A v0.5 registra XP:
- 1 XP por capítulo único lido;
- 100 XP por nível.

A v0.6 registra recompensas de teste:
- nível 2: patinha de bronze;
- nível 3: lenço azul;
- nível 5: coroa dourada;
- usuário pode equipar uma recompensa desbloqueada por vez;
- equipamento salvo na conta;
- pode trocar ou retirar acessório.

A v0.8 estabelece que releituras não geram XP.

Validar:
- atribuição inicial;
- persistência;
- elegibilidade;
- novos mascotes;
- XP idempotente;
- níveis;
- acessórios;
- equipamento;
- conta sem mascote;
- sincronização;
- antifraude.

Não inventar novas mecânicas, mascotes, moedas ou lojas sem decisão de produto.

---

# 13. FASE 8: PORTABILIDADE, CONTA E PRIVACIDADE

## 13.1. Importação/exportação de acervo

A v0.3 define:
- CSV e JSON por acervo;
- JSON versão 1;
- importação por mesclagem;
- prévia;
- sem sobrescrever silenciosamente dados existentes;
- identificadores de edição do catálogo;
- falha integral quando há conflito, edição inexistente ou identificadores de origem repetidos;
- mesma importação repetida não cria duplicatas;
- leitura, empréstimos e estantes ficam fora do contrato inicial v1.

Validar exatamente esse contrato. Não ampliar silenciosamente o schema de exportação v1.

## 13.2. Exportação da conta

A v0.9 define ZIP com:
- dados-da-conta.json;
- capas privadas em capas/;
- imagens WebP nomeadas pelo código da edição;
- histórico de empréstimos em que a conta participa;
- papel, estado, prazo e última atualização;
- identificadores da outra conta omitidos.

O endpoint JSON permanece disponível e também inclui histórico de empréstimos.

Validar:
- autorização;
- conteúdo;
- privacidade da outra parte;
- arquivos faltantes;
- exportação grande;
- geração de ZIP;
- expiração/limpeza de temporários;
- testes de isolamento.

## 13.3. Exclusão de conta

A v0.8 define confirmação digitando EXCLUIR.

A exclusão deve:
- apagar dados da conta conforme política aprovada;
- remover capas privadas;
- encerrar acesso;
- manter edições já incorporadas ao catálogo público desvinculadas da conta;
- impedir que tokens antigos recriem dados por meio de identificador derivado;
- exigir assinatura cancelada antes da exclusão;
- respeitar registros do provedor de pagamento.

A v0.6 também exige anonimizar publicações preservadas, retirando nome, associação e identificadores exibidos.

O fluxo completo de exclusão e retenção ainda tem pendências documentadas. Não afirmar que exclusão está concluída sem verificar backend, Storage, banco, feed, pagamentos, empréstimos e auditoria.

---

# 14. FASE 9: PREMIUM, COBRANÇA E ADMINISTRAÇÃO

## 14.1. Plano e preço

READ.ME.Banco registra Premium de **R$ 19,90 por mês**.

A v0.5 define:
- checkout Web via Mercado Pago;
- cancelamento de renovação;
- confirmação por webhook;
- validação da assinatura da notificação;
- consulta ao provedor antes de conceder acesso;
- acesso mantido até o fim da vigência paga;
- estorno revoga a vigência associada;
- checkout de desenvolvimento desativado até configuração de credenciais de teste.

Não colocar token do Mercado Pago no Flutter.

## 14.2. Entitlements

Distinguir:
- assinatura ativa;
- período pago após cancelamento;
- concessão manual;
- benefício lifetime, se aprovado;
- permissão administrativa;
- permissões de moderação.

A v0.8 define que administradores Premium podem:
- conceder acesso manual por até 365 dias;
- revogar concessões;
- consultar os últimos 30 eventos;
- separar totais de assinaturas de teste e produção.

A v0.9 define consulta de conta por código antes de conceder/revogar e apresentação de status/validade das assinaturas e concessões.

Validar:
- webhook idempotente;
- assinatura e origem;
- reconsulta no provedor;
- estados de cobrança;
- cancelamento;
- estorno;
- expiração;
- concessão manual;
- revogação;
- auditoria;
- acesso sem pagamento;
- isolamento de administrador.

## 14.3. Limites e armazenamento

A matriz Free/Premium e a política completa de armazenamento/sincronização precisam permanecer coerentes com as decisões de produto mais recentes. Não inventar limites, retenção ou perda de dados.

A regra geral é que recursos pagos não podem corromper nem apagar imediatamente os dados criados pelo usuário.

---

# 15. FASE 10: DESIGN, RESPONSIVIDADE E ACESSIBILIDADE

Validar todas as telas em Android e Web.

## 15.1. Responsividade

- Android: toque, áreas de interação confortáveis, teclado virtual, safe areas.
- Web desktop: largura útil, navegação adequada, mouse e teclado.
- Web estreita: comportamento responsivo, sem overflow.
- Tablet: composição intermediária.
- Capas: proporção preservada.
- Formulários: labels, erros e foco.
- Dialogs: não ultrapassar viewport.
- Listas grandes: desempenho e paginação.

Não ampliar a interface mobile para ocupar desktop sem redesenhar a composição.

## 15.2. Acessibilidade

- contraste WCAG adequado;
- textos escaláveis;
- sem depender apenas de cor;
- semântica para leitor de tela;
- foco visível;
- navegação por teclado;
- alvos de toque;
- tooltips/labels em ícones;
- movimento reduzido;
- mensagens de erro compreensíveis;
- estados de loading acessíveis.

## 15.3. Identidade

Preservar:
- verde #8FAD15;
- azul #001489;
- marfim e superfícies atuais;
- Space Grotesk e Inter;
- linguagem editorial e colecionável;
- cantos arredondados;
- efeitos moderados.

Qualquer mudança global de Design System deve ser consistente e testada em tema claro e escuro.

---

# 16. FASE 11: BACKEND, BANCO E SEGURANÇA

## 16.1. Arquitetura

Manter monólito modular NestJS + TypeScript, REST/OpenAPI e PostgreSQL/Supabase.

Schemas planejados:
- catalog;
- collection;
- reading;
- social;
- loans;
- gamification;
- notifications;
- system.

Não criar módulo/schema novo se o domínio já estiver coberto por módulo existente.

## 16.2. Autenticação e autorização

- Supabase Auth emite JWT.
- Flutter envia token para NestJS.
- API valida assinatura, emissor, audiência, expiração e claims.
- Não confiar em user ID do corpo da requisição.
- RLS é segunda camada de proteção.
- Service role nunca no cliente.
- Operações privilegiadas devem definir contexto seguro do usuário.
- Testar duas contas distintas e tentativas de acesso cruzado.

## 16.3. Contratos

- DTOs validados.
- OpenAPI atualizado.
- Erros padronizados.
- Paginação e filtros coerentes.
- Idempotência em operações que podem ser repetidas.
- Transações em operações que criam múltiplos registros.
- Eventos secundários sem duplicação.
- Não quebrar contratos usados pelo Flutter.

Sempre que alterar endpoint:
1. atualizar DTO/controller/service;
2. atualizar OpenAPI;
3. atualizar cliente/repository Flutter;
4. atualizar testes;
5. atualizar documentação.

## 16.4. Migrações

- Migrações aplicadas são imutáveis.
- Novas mudanças são migrações novas.
- Usar Expand and Contract.
- Seeds fictícios somente em DEV/CI.
- Não usar dados pessoais reais em testes.
- Não executar migração em produção sem revisão.
- Verificar RLS, índices, constraints, triggers e rollback operacional.

---

# 17. FASE 12: INFRAESTRUTURA E ENTREGA

## 17.1. Ambiente local

O READ.ME.Banco descreve Compose com PostgreSQL e Supabase Auth local, além da opção Supabase CLI.

Comandos documentados:

~~~bash
node tooling/dev/create-env.mjs
docker compose -f tooling/dev/compose.yaml up -d
curl -fsS --retry 20 --retry-all-errors --retry-delay 2 http://127.0.0.1:55421/auth/v1/health
npm --prefix apps/api ci
npm --prefix apps/api run build
node --env-file=tooling/dev/.env apps/api/dist/main.js
~~~

A API local escuta em http://127.0.0.1:3000.

O endpoint /health confirma apenas que o processo HTTP responde. Não prova que banco, Auth, Storage, webhook ou fluxos de negócio estão operacionais.

## 17.2. CI existente

O workflow ci.yml contém jobs para:
- API: lint, typecheck, testes, OpenAPI e npm audit.
- Flutter: lockfile, format, analyze e tests.
- Supabase: start, db lint e db tests.
- Fluxo de catálogo/acervo: Auth local, CORS e integração com duas contas.
- Secrets: Gitleaks no histórico.

Não enfraquecer nem remover verificações para fazer a pipeline ficar verde.

Se uma verificação falhar:
- identificar causa;
- corrigir código ou contrato;
- não mascarar erro;
- não substituir teste por continue-on-error;
- registrar resultado.

## 17.3. Deploy

Separar claramente:
- preview;
- homologação;
- produção.

Confirmar:
- URL pública da API;
- URL do Supabase;
- CORS;
- variáveis;
- Storage;
- autenticação;
- webhook;
- domínio;
- logs;
- backup;
- restauração;
- monitoramento básico.

O status Vercel Ready não comprova que o APK Android, o banco remoto ou os webhooks estão prontos.

---

# 18. MATRIZ DE TESTES E CRITÉRIOS GLOBAIS DE ACEITE

O produto só pode ser considerado pronto para homologação quando todos os itens críticos abaixo tiverem evidência.

## 18.1. Aplicativo e acesso

- [ ] Visitante abre o app sem login.
- [ ] Visitante acessa Acervo.
- [ ] Visitante cria e edita registros.
- [ ] Dados locais persistem após reiniciar.
- [ ] Rotas que exigem conta são protegidas.
- [ ] Login não apaga dados locais.
- [ ] Mesclagem visitante → conta não duplica nem sobrescreve silenciosamente.
- [ ] Logout não expõe dados da conta anterior.
- [ ] Recuperação de senha continua funcionando.

## 18.2. Catálogo e acervo

- [ ] Busca por ISBN/título/autor funciona conforme fontes configuradas.
- [ ] Cadastro manual não fica bloqueado por ausência de API.
- [ ] Obra/Edição/Exemplar permanecem separados.
- [ ] Cadastro por quantidade cria unidades individuais.
- [ ] Idempotência evita duplicatas.
- [ ] Capas privadas funcionam.
- [ ] Moderação preserva versão anterior e conflito concorrente.
- [ ] Movimento de estante preserva UUID e integridade.
- [ ] Empréstimo ativo impede operações incompatíveis.

## 18.3. Leitura e Paginômetro

- [ ] Leitura não exige posse de exemplar.
- [ ] Capítulos 2 e 80 podem ser lidos sem preencher lacunas.
- [ ] Volume não é concluído com capítulos faltantes.
- [ ] Intervalo Premium respeita permissão server-side.
- [ ] XP não duplica.
- [ ] Releitura não gera XP.
- [ ] Páginas manuais e automáticas não duplicam.
- [ ] Meta e histórico respeitam data/fuso.
- [ ] Capítulos sem paginação não geram páginas fictícias.

## 18.4. EPUB

- [ ] Importa EPUB válido.
- [ ] Rejeita arquivo inválido/corrompido.
- [ ] Extrai metadados, capa e sumário quando disponíveis.
- [ ] Duplicatas são identificadas.
- [ ] Biblioteca tem grade/lista, busca, filtros e ordenação.
- [ ] Leitor abre imersivo.
- [ ] Toque revela/oculta controles.
- [ ] TOC e navegação funcionam.
- [ ] Temas e ajustes funcionam.
- [ ] Posição é salva e restaurada.
- [ ] Arquivo persiste offline.
- [ ] Histórico de sessão é idempotente.
- [ ] Integração com Paginômetro não inventa páginas.
- [ ] Android foi testado em dispositivo/emulador.
- [ ] Web foi testado em navegador real.
- [ ] Engine e limitações estão documentadas.

## 18.5. Empréstimos e Social

- [ ] Recebimento é confirmado pelo destinatário.
- [ ] Devolução é solicitada pelo destinatário e confirmada pelo proprietário.
- [ ] Cancelamento segue regras pré/pós recebimento.
- [ ] Lembretes são únicos e recuperáveis.
- [ ] Bloqueio e privacidade são aplicados no backend.
- [ ] Atividades automáticas respeitam preferências.
- [ ] Denúncia e moderação funcionam.
- [ ] Mensagens privadas continuam fora do escopo.

## 18.6. Conta e Premium

- [ ] Exportação JSON/ZIP é completa conforme contrato.
- [ ] Capas privadas são exportadas com autorização.
- [ ] Exclusão exige confirmação explícita.
- [ ] Publicações preservadas são anonimizadas conforme política.
- [ ] Cobrança é confirmada via webhook validado.
- [ ] Cancelamento, estorno e expiração atualizam entitlement.
- [ ] Concessão manual é auditada.
- [ ] Administrador não consegue conceder permissão a si mesmo pelo cliente.
- [ ] Segredos nunca aparecem no cliente.

## 18.7. Qualidade

- [ ] dart format sem diferenças.
- [ ] flutter analyze sem erros.
- [ ] flutter test aprovado.
- [ ] API lint aprovado.
- [ ] API typecheck aprovado.
- [ ] API tests aprovados.
- [ ] OpenAPI sincronizado.
- [ ] Supabase db lint aprovado.
- [ ] Supabase db tests aprovados.
- [ ] Integração com duas contas aprovada.
- [ ] Secrets scan aprovado.
- [ ] Build Android concluído.
- [ ] Build Web concluído.
- [ ] Testes manuais reais documentados.

---

# 19. ORDEM RECOMENDADA DE EXECUÇÃO

Não implementar todos os módulos ao mesmo tempo. Executar nesta ordem:

## Etapa A — Baseline e estabilidade
- Auditar estado atual.
- Corrigir falhas que impedem build/test.
- Revisar PR #1.
- Confirmar ambiente local.
- Registrar relatório baseline.

**Saída:** projeto reproduzível e pipeline confiável.

## Etapa B — Modo visitante
- ADR de persistência local.
- Matriz de acesso.
- Rotas por recurso.
- Acervo visitante.
- Migração/mesclagem para conta.
- Testes de isolamento.

**Saída:** usuário consegue gerenciar acervo sem cadastro.

## Etapa C — EPUB
- Ler PR #3 integralmente.
- Auditar PR #2.
- Provar engine Android/Web.
- Domínio e persistência.
- Importação/validação.
- Biblioteca.
- Leitor imersivo.
- Retomada.
- Sessões e Paginômetro.
- Testes reais.

**Saída:** biblioteca EPUB funcional dentro da aba Leitura.

## Etapa D — Qualidade do acervo e catálogo
- Regras ISBN/cadastro manual.
- Deduplicação.
- Edição/exemplar.
- Capas.
- Movimentação.
- Testes de concorrência.

**Saída:** catálogo e biblioteca confiáveis.

## Etapa E — Leitura e empréstimos
- Leitura não linear.
- Paginômetro.
- Releituras.
- XP.
- Fluxo completo de empréstimo.
- Lembretes e cancelamento.

**Saída:** leitura e circulação de livros consistentes.

## Etapa F — Social, perfil e gamificação
- Feed.
- Preferências.
- Privacidade.
- Bloqueios/denúncias.
- Perfil.
- Quatro livros em destaque.
- Mascotes e recompensas.

**Saída:** comunidade e identidade literária estáveis.

## Etapa G — Conta, portabilidade e Premium
- Exportação.
- Exclusão/anonimização.
- Mercado Pago.
- Entitlements.
- Administração.
- Homologação.

**Saída:** ciclo de vida da conta e monetização auditáveis.

## Etapa H — Polimento e lançamento
- Responsividade.
- Acessibilidade.
- Desempenho.
- Segurança.
- Backup/restauração.
- Testes Android/Web.
- Documentação.
- Homologação final.

**Saída:** release candidate.

---

# 20. RELATÓRIO OBRIGATÓRIO DO CODEX AO FINAL DE CADA ETAPA

Entregar sempre:

1. Resumo objetivo.
2. O que já existia e foi reutilizado.
3. O que foi implementado.
4. Arquivos criados.
5. Arquivos modificados.
6. Migrações criadas e impacto.
7. Endpoints/contratos alterados.
8. Dependências adicionadas e justificativa.
9. Testes executados, comandos e resultados reais.
10. Builds executados e plataformas testadas.
11. Evidências de validação manual.
12. Limitações conhecidas.
13. Pendências que dependem de decisão humana.
14. Riscos residuais.
15. Próxima etapa recomendada.

Nunca escrever “tudo funcionando” sem demonstrar o que foi executado.

---

# 21. FORMATO DE ENTREGA E GOVERNANÇA

- Criar branch por etapa ou conjunto coeso de tarefas.
- Commits pequenos e descritivos.
- PR com escopo claro.
- Não misturar documentação e grandes refatorações sem necessidade.
- Atualizar README.md, documentos de domínio e OpenAPI.
- Manter AGENTS.md coerente.
- Não fazer merge automático.
- Não publicar produção.
- Não alterar secrets.
- Não apagar dados.
- Não reduzir testes.
- Não encerrar etapa com falhas ocultas.

Modelo de checklist de PR:

~~~markdown
## Objetivo
## Contexto e decisões preservadas
## Implementação
## Arquivos alterados
## Migrações/contratos
## Testes executados
## Resultado Android
## Resultado Web
## Segurança e privacidade
## Limitações
## Critérios de aceite
## Pendências humanas
~~~

---

# 22. PRIMEIRA TAREFA DO CODEX AO RECEBER ESTE DOCUMENTO

**Não comece implementando tudo imediatamente.**

Primeiro execute a Fase 0 e produza um relatório atualizado do repositório no commit/branch em que o Codex estiver trabalhando.

Depois:
1. Compare o estado atual com esta auditoria.
2. Confirme se PRs #1, #2 e #3 continuam abertas, foram integradas ou sofreram alterações.
3. Identifique diferenças entre o baseline e o código atual.
4. Liste os P0 com arquivos e evidências.
5. Apresente o ADR do modo visitante.
6. Apresente o plano técnico de engine EPUB Android/Web.
7. Proponha uma sequência de PRs pequenas.
8. Comece a execução das tarefas independentes e não bloqueadas.
9. Pare somente quando houver uma decisão de produto/segurança realmente necessária.

**Não reescreva a aplicação. Não remova módulos existentes. Não transforme documentação em código sem verificar contratos. Não marque o EPUB como concluído apenas porque a tela abre.**

O objetivo é evoluir o repositório existente até que o Meu Acervo 2.0 corresponda ao produto planejado, com comportamento real, dados íntegros, segurança, boa experiência visual e validação nas plataformas suportadas.
