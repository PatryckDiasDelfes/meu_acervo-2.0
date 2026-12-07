# Auditoria do roadmap · 7 de dezembro de 2026

Referências de comparação: [plano mestre](PLANO_EXECUCAO_CODEX.md),
[especificação mestra](../product/MEU_ACERVO_ESPECIFICACAO_MESTRA_v0.1.md),
[especificação EPUB](../leitor-epub.md), contratos de fluxo v0.3–v0.9 e
[guia do banco](../../READ.ME.Banco).

Revisões auditadas: `docs/codex-execution-roadmap` em `102f2c4`, `main` em
`07cf43e` e [PR #6](https://github.com/PatryckDiasDelfes/meu_acervo-2.0/pull/6)
em `4c24875`. Os PRs #1 a #4 foram incorporados. Os PRs #5 e #6 estão
abertos. O #6 inclui os commits do #5. Integrar as correções por um único
caminho. Esta branch parte do #6 para reaproveitar a base validada.

O roadmap prevê Flutter Web. A orientação atual do proprietário prioriza
Flutter Android e mantém a API hospedada. Build, publicação e aceite do
cliente Web ficam adiados. A Vercel serve a API.

## Checklist por fase

- **✓ Validado** significa que há teste ou verificação específica.
- **◐ Parcial** significa que existe implementação com lacuna ou aceite pendente.
- **✗ Ausente/divergente** identifica trabalho que ainda precisa ser implementado.
- **⏸ Adiado** indica escopo ou ambiente pendente de decisão/homologação.

| Fase | O que confere | O que falta, diverge ou precisa de validação |
| --- | --- | --- |
| 0. Baseline | ✓ Stack prevista, Android automatizado, NestJS/REST, Supabase Auth, SQL e CI. ✓ PR #6 aprovou as cinco checagens e gerou APK. | ✗ A `main` isolada ainda quebra em dependências do Flutter e na preparação SQL. A base com as correções está no PR #6. |
| 1. Acesso e visitante | ✓ Sessão, recuperação e recursos autenticados têm rotas e guarda no backend. O teste integrado protege dados de duas contas. | ✗ O redirect impede o uso sem conta. Faltam persistência local, CRUD e organização offline, exportação de visitante, acesso por recurso e incorporação com prévia. [ADR de visitante](../decisions/ADR-005-acervo-visitante.md). |
| 2. Catálogo e acervo | ✓ Obra/edição/exemplar separados, busca por título/editora/ISBN, categorias, cadastro manual, quantidades, moderação, estantes e capas privadas. Testes cobrem cadastro e isolamento. | ✗ Busca por autor precisa de autoria estruturada no catálogo. ◐ Faltam hierarquia física mais rica e cobertura de concorrência. ISBN obrigatório tem exceções em aberto. Preservar o cadastro que aceita edições sem ISBN até a regra ser aprovada. |
| 3. EPUB | ◐ Na `main` há lista local, atalho na Home, navegação básica e gravação de CFI. O PR #6 acrescenta validação de estrutura, limite de importação e isolamento por conta. | ◐ Engine ainda precisa de ensaio em Android. Faltam metadados/capa, busca, filtros, ordenação selecionável, grade/lista, sumário, leitura imersiva, temas, lifecycle e sessões idempotentes. Acesso por Leitura e duplicidade entram neste PR. |
| 4. Leitura e Paginômetro | ✓ Progresso por capítulos e volume, releituras, regras de XP, metas e registro manual. A integração verifica capítulos distantes e fluxos Premium. | ◐ Validar mudança de dia/fuso, falhas offline e conciliar registro EPUB com o Paginômetro sem converter percentual em páginas. |
| 5. Empréstimos | ✓ Cadastro, destinatário, recebimento/devolução, cancelamento e prazos existem. Integração cobre atores e estados e SQL cobre transações. | ◐ Histórico/disputas/comprovantes têm base no banco, com fluxos de produto incompletos. Validar entrega de lembretes e transições concorrentes no ambiente de teste. |
| 6. Social, Home e perfil | ✓ Home com saudação, Paginômetro e feed. Bloqueio, comentários e moderação têm implementação e cobertura de integração. | ◐ Perfil próprio já existe. Faltam destaques escolhidos manualmente (até quatro), perfil público com permissões e validação de visibilidade. ⏸ Mensagens privadas continuam adiadas. |
| 7. Mascotes e XP | ✓ Atribuição, persistência, XP e acessórios têm base e casos de teste. | ◐ Verificar catálogo elegível, desativação sem impacto em mascotes atribuídos, sincronização e resistência a repetição de eventos. |
| 8. Conta e portabilidade | ✓ CSV/JSON por acervo, prévia/mesclagem v1, JSON/ZIP da conta e confirmação de exclusão. PR #6 amplia os dados exportados e separa a limpeza de capas do commit do banco. | ◐ Homologar exportação grande e Storage hospedado, definir operação da fila e política de retenção/anonimização. O SQL atual apaga publicações próprias. A regra para preservar publicações anonimizadas depende da política de produto. |
| 9. Premium | ✓ Há billing, webhook, verificação do provedor, concessão auditada e consulta de conta pelo administrador. Integração local exercita aprovação e estorno com provedor simulado. | ◐ Homologar Mercado Pago e o ciclo de cobrança completo no ambiente de teste. Definir matriz final de benefícios e regras para checkout no Android antes de lançamento. |
| 10. Design e acessibilidade | ◐ Tema, tipografia, navegação com cinco destinos e layouts responsivos existem. | ◐ Auditar Android em tela pequena, fontes ampliadas, contraste, TalkBack, rotação e estados de erro. O leitor ainda tem barra permanente. |
| 11. Backend e banco | ✓ JWT, controles por operação, RLS, migrações e OpenAPI. CI valida tipos, contrato, auditoria npm, banco e isolamento. | ◐ Revisar cobertura de concorrência por domínio e esquema hospedado. O PR #6 adiciona `20261207002300`; aplicar antes de ativar a API dependente. |
| 12. Infraestrutura e lançamento | ✓ Compose local, CI e workflow de APK. A API hospedada respondeu `/health` durante a auditoria. | ◐ Verificar autenticação, catálogo, escrita e Storage no ambiente hospedado. Ainda faltam plano verificável de backup/restauração, monitoramento e teste em Android real. ⏸ Cliente Web segue adiado. |

## Evidência e limites

- [CI do PR #6](https://github.com/PatryckDiasDelfes/meu_acervo-2.0/actions/runs/47823615033)
  aprovou API, Flutter, Supabase, fluxo catálogo–acervo e segredos.
- [Build Android do PR #6](https://github.com/PatryckDiasDelfes/meu_acervo-2.0/actions/runs/47823612688)
  aprovou a compilação. Instalação, sessão e renderização de EPUB continuam no
  roteiro de aparelho.
- A guarda global está em [main.dart](../../apps/client/lib/main.dart). Os
  contratos da API e a cobertura de dois usuários estão em
  [OpenAPI](../api/openapi.json) e [library.test.mjs](../../apps/api/test/library.test.mjs).
- A portabilidade atual valida edições conhecidas e guarda identificadores de
  origem em [portability.service.ts](../../apps/api/src/portability/portability.service.ts).
  O vínculo de edições criadas offline precisa de um fluxo específico.
- O retorno de `/health` confirma que o processo da API responde. O acesso
  autenticado ao Postgres e ao Storage hospedados não foi verificado neste ciclo.

## Plano técnico da engine EPUB

Manter `flutter_epub_viewer` como candidata Android. Validar com EPUB 2 e 3 de
teste, com sumário, imagens, fontes, links internos e um arquivo próximo do
limite da importação. Em Android físico ou emulador, registrar instalação,
importação, virada de página, posição após fechar e reabrir, rotação, modo
avião e falha de arquivo. Compilação e testes de importação medem aspectos
diferentes da renderização Android.

Depois dessa validação, implementar metadados/capas e biblioteca, controles
imersivos e retomada. Reavaliar a engine se sumário, CFI ou offline falharem.
Medir tempo e sessões só depois de distinguir progresso digital de páginas
reais. Quando o escopo Web voltar, repetir o ensaio em navegador real como
porta de aceitação própria, sem inferir a partir do Android.

## Execução em entregas pequenas

1. Incorporar a base validada dos reparos com a migração aplicada antes da API.
2. Fechar este incremento EPUB. Acesso a partir de Leitura e duplicidade de
   arquivo na conta, mantendo progresso e identificadores anteriores.
3. Implementar Acervo visitante local e autorização por recurso conforme ADR,
   com testes de reinício e troca de conta. Entregar a incorporação em PR
   separado, com prévia e teste de repetição.
4. Homologar a engine Android e evoluir biblioteca, leitura imersiva e
   progresso. Depois integrar sessões sem inventar páginas.
5. Refinar catálogo e organização, leitura e empréstimos, depois perfil,
   Social, gamificação e portabilidade.
6. Homologar Premium, privacidade, operação e Android antes do lançamento.

Decisões pendentes: exceções de ISBN e modelagem de autoria, política final
de retenção e publicações preservadas, escopo de benefícios Premium e
checkout Android. Elas bloqueiam apenas as partes que dependem dessas regras.
