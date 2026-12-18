# Auditoria Arquitetural V3 — Linha de Base

**Branch auditada:** `v3`  
**Commit analisado:** `5e975296ee5e4dd84f42e4e0f835e6bc008cb9f5`  
**Escopo desta etapa:** inventário estático da estrutura Flutter, contagem de arquivos/linhas, distribuição de responsabilidades e verificação das regras arquiteturais documentadas.  
**Status:** diagnóstico inicial; nenhuma alteração funcional foi realizada.

## 1. Resumo do inventário

| Indicador | Resultado |
|---|---:|
| Entradas na árvore do repositório | 867 |
| Arquivos Dart em `apps/client/lib` | 210 |
| Features identificadas | 15 |
| Arquivos de teste Flutter (`*_test.dart`) | 71 |
| Pages identificadas | 28 |

As 15 features encontradas são: `account`, `auth`, `catalog`, `collection`, `contributions`, `epub`, `guest_library`, `home`, `loans`, `mascots`, `premium`, `profile`, `reading`, `settings` e `social`.

## 2. Conformidade estrutural por feature

A convenção V3 exige que cada feature possua `pages/`, `widgets/` e `controllers/`. A tabela abaixo registra os arquivos atualmente encontrados em cada camada; ausência de arquivos não significa necessariamente ausência de comportamento, mas indica que a estrutura ainda não cumpre a convenção formal.

| Feature | Dart | Pages | Widgets | Controllers | Data |
|---|---:|---:|---:|---:|---:|
| account | 1 | 1 | 0 | 0 | 0 |
| auth | 3 | 2 | 0 | 1 | 0 |
| catalog | 16 | 1 | 3 | 1 | 8 |
| collection | 37 | 6 | 6 | 4 | 16 |
| contributions | 5 | 1 | 0 | 1 | 2 |
| epub | 61 | 3 | 14 | 6 | 13 |
| guest_library | 22 | 4 | 4 | 6 | 7 |
| home | 3 | 2 | 1 | 0 | 0 |
| loans | 8 | 1 | 0 | 1 | 2 |
| mascots | 1 | 1 | 0 | 0 | 0 |
| premium | 2 | 2 | 0 | 0 | 0 |
| profile | 1 | 1 | 0 | 0 | 0 |
| reading | 11 | 1 | 1 | 1 | 3 |
| settings | 1 | 1 | 0 | 0 | 0 |
| social | 8 | 1 | 2 | 1 | 2 |

**Desvios identificados:**

- 8 features não possuem widgets próprios: `account`, `auth`, `contributions`, `loans`, `mascots`, `premium`, `profile` e `settings`.
- 6 features não possuem controllers próprios: `account`, `home`, `mascots`, `premium`, `profile` e `settings`.
- 5 features não possuem nem widgets nem controllers próprios: `account`, `mascots`, `premium`, `profile` e `settings`.
- A feature EPUB utiliza diretório singular `presentation/controller/`, enquanto a convenção definida é `controllers/`. A migração deverá considerar imports e compatibilidade, sem renomeação em massa cega.

## 3. Auditoria do limite de 500 linhas por Page

A contagem foi feita sobre o conteúdo dos arquivos versionados, contando linhas físicas. O teto de 500 linhas é absoluto.

| Page | Linhas | Situação |
|---|---:|---|
| `epub/presentation/pages/epub_reader_page.dart` | 1004 | Violação crítica |
| `collection/presentation/pages/workspace_page.dart` | 877 | Violação crítica |
| `epub/presentation/pages/epub_library_page.dart` | 731 | Violação crítica |
| `guest_library/presentation/pages/collector_page.dart` | 525 | Violação |
| `guest_library/presentation/pages/book_form_page.dart` | 505 | Violação |
| `contributions/presentation/pages/contribution_page.dart` | 490 | Próxima do limite |
| `reading/presentation/pages/reading_page.dart` | 413 | Acima do alerta preventivo de 400 |

As demais 21 Pages verificadas estão abaixo de 400 linhas.

**Resultado:** 5 das 28 Pages (17,9%) já ultrapassam o teto obrigatório. Duas delas têm mais de 800 linhas e o leitor EPUB ultrapassa 1.000 linhas. Essas três devem receber prioridade alta, mas não devem ser refatoradas simultaneamente.

## 4. Indícios de mistura de responsabilidades

A inspeção dos imports e das classes das Pages maiores identificou pontos que exigem revisão detalhada:

- `workspace_page.dart` importa diretamente módulos de dados, repositórios, API, preferências, autenticação e funcionalidades de outras features. A Page também concentra composição de tela e integração entre vários domínios. É candidata a decomposição em widgets e coordenação por controller/facades, preservando os fluxos existentes.
- `epub_library_page.dart` importa diretamente fila de importação, abertura de EPUB, repositório, armazenamento binário, Hive, seleção e salvamento de arquivos. É necessário separar a orquestração de importação/persistência da composição visual.
- `collector_page.dart` importa diretamente estruturas de dados da biblioteca e executa processamento assíncrono, além de compor a tela. Deve-se avaliar a transferência dessas operações para controller e camada de dados.
- `sign_in_page.dart` importa diretamente `supabase_flutter`. A autenticação deve ser coordenada pela camada de aplicação/controller e abstraída por um contrato de autenticação, evitando dependência da Page no SDK.
- `epub_reader_page.dart` já possui diversos controllers, serviços, dialogs e widgets extraídos. Apesar disso, ainda tem 1.004 linhas. O próximo passo não é simplesmente criar mais arquivos: é mapear o estado e as responsabilidades restantes, reduzindo acoplamento e preservando a experiência do leitor.

Esses são achados de inspeção estática inicial. A confirmação de todos os fluxos, efeitos colaterais e dependências requer leitura integral dos arquivos e dos testes relacionados.

## 5. Testes existentes

Foram encontrados 71 arquivos Flutter de teste. A distribuição por diretório indica concentração em:

- EPUB: 26 arquivos;
- Collection: 11;
- Guest Library: 10;
- Auth: 2;
- Catalog: 2;
- outros testes gerais, offline, comentários e posições do motor de leitura.

A existência de testes não comprova cobertura completa. Na próxima etapa, será necessário mapear cada Page/Controller/Repository crítico aos testes que realmente exercitam seus comportamentos e identificar lacunas de regressão.

## 6. CI e fiscalização arquitetural

O workflow `.github/workflows/ci.yml` executa formatação, análise estática, testes Flutter, testes de navegação/benchmark e builds Android/Web, além das verificações de API, Supabase e segurança.

**Lacuna:** o CI ainda não executa uma verificação que reprove Pages acima de 500 linhas. O arquivo `tooling/dev/audit-components.py` é um inventário estático de tamanho e referências entre features; ele não implementa o bloqueio do teto de 500 linhas e não está conectado como etapa obrigatória do workflow.

Também foi observado que o evento `push` do workflow principal está configurado para `main`, `dev` e `dev-off`, não incluindo `v3`. O evento `pull_request` continua habilitado. Para a V3, a política de execução por push deverá ser decidida e documentada antes de depender do CI como proteção contínua.

## 7. Prioridade preliminar de refatoração

| Prioridade | Área | Motivo |
|---|---|---|
| P0 | EPUB Reader | Page com 1.004 linhas; alto risco funcional e estado complexo |
| P0 | Collection / Workspace | Page com 877 linhas; coordenação de múltiplos domínios e dependências |
| P1 | EPUB Library | Page com 731 linhas; importação, armazenamento e abertura misturados à apresentação |
| P1 | Guest Library / Collector | Page com 525 linhas e operações assíncronas/dados |
| P1 | Guest Library / Book Form | Page com 505 linhas; formulário e fluxos de dados precisam ser mapeados |
| P2 | Contributions | 490 linhas; evitar ultrapassar o teto |
| P2 | Reading | 413 linhas; revisar antes de crescer |
| P2 | Features sem widgets/controllers | Completar estrutura somente após identificar responsabilidades reais |

## 8. Plano da próxima etapa

1. Fazer leitura integral e mapeamento de responsabilidades das cinco Pages acima do limite.
2. Identificar, para cada uma, estado local, regras de negócio, operações assíncronas, acesso a dados, navegação e widgets extraíveis.
3. Mapear os testes existentes por comportamento, não apenas por nome de arquivo.
4. Propor a estrutura-alvo e a sequência de extração por feature.
5. Implementar o verificador de 500 linhas localmente e integrá-lo ao CI, com teste automatizado do próprio verificador.
6. Refatorar uma feature por vez, mantendo commits pequenos e executando regressões após cada etapa.

## 9. Limitações desta linha de base

Esta etapa foi uma auditoria estática da árvore e do conteúdo versionado no GitHub. Não foram executados nesta sessão `flutter test`, `flutter analyze`, builds, testes em navegador, emulador ou aparelho físico. Não foi validado comportamento em runtime, desempenho real, acessibilidade visual, banco hospedado ou migrations aplicadas. Os resultados de CI anteriores não substituem uma nova execução sobre a HEAD atual da V3.

**Conclusão:** a base V3 contém funcionalidades e uma suíte de testes considerável, mas ainda não está em conformidade com o padrão Feature-First recém-definido. O principal passivo imediato são as cinco Pages acima de 500 linhas e a ausência de fiscalização automatizada no CI. A refatoração deve começar pelo mapeamento detalhado de EPUB Reader e Workspace, sem alterações funcionais prematuras.
