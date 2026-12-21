# Padrão Arquitetural Feature-First — Meu Acervo 2.0 (V3)

**Status:** padrão arquitetural adotado para a V3  
**Escopo:** aplicativo Flutter (Mobile e Web)  
**Objetivo:** manter cada funcionalidade coesa, testável, compreensível e evolutiva, reduzindo acoplamento, duplicação e concentração de responsabilidades em arquivos extensos.

---

## 1. Princípios fundamentais

A V3 adotará organização **Feature-First**: o código será agrupado prioritariamente por funcionalidade, e não por tipo técnico global.

Cada feature deverá concentrar sua apresentação, seus componentes específicos e a coordenação de seu comportamento. Dependências de persistência e acesso a dados ficarão isoladas da interface.

A regra central é:

- **Page apresenta e compõe.**
- **Widget encapsula uma parte da interface.**
- **Controller coordena estado, ações e lógica da feature.**
- **Data acessa e persiste dados, quando necessário.**

A separação deve ser real. Apenas dividir um arquivo grande em vários arquivos menores, mantendo responsabilidades misturadas e alto acoplamento, não caracteriza uma refatoração adequada.

## 2. Estrutura obrigatória das features

Toda feature deverá possuir, no mínimo, as pastas `pages/`, `widgets/` e `controllers/`.

Exemplo:

```text
features/
└── home/
    ├── pages/
    │   └── home_page.dart
    ├── widgets/
    │   ├── home_header.dart
    │   ├── home_form_field.dart
    │   ├── home_select_button.dart
    │   └── home_sheet_button.dart
    └── controllers/
        └── home_controller.dart
```

Quando a feature precisar consultar, transformar ou persistir dados, poderá acrescentar:

```text
    └── data/
        ├── models/
        ├── repositories/
        └── datasources/
```

A pasta `data/` é condicional: não deve ser criada apenas para preencher uma estrutura. Não serão criados arquivos vazios ou abstrações sem necessidade concreta.

O mesmo padrão mínimo se aplica a funcionalidades como `home`, `library`, `login`, `profile`, `settings`, `epub`, `reading`, `search` e demais features existentes ou futuras.

## 3. Responsabilidades por camada

### 3.1 Pages

As Pages são a composição visual das telas. Devem declarar a estrutura da interface, organizar os widgets, definir a hierarquia visual e conectar os eventos da interface ao Controller.

Uma Page pode conter configuração visual local e composição simples, mas não deve concentrar:

- regras de negócio;
- validações extensas de formulários;
- autenticação ou autorização;
- consultas diretas ao banco de dados;
- serialização e persistência;
- processamento pesado ou operações assíncronas complexas;
- lógica extensa de estado e orquestração.

A Page deve ser legível o suficiente para que uma pessoa entenda rapidamente a estrutura visual da tela.

### 3.2 Widgets

Widgets encapsulam partes identificáveis da interface, por exemplo:

- botões e seletores;
- campos de formulário;
- bottom sheets e dialogs;
- cards, cabeçalhos e barras de navegação;
- estados vazios, carregamento e erro;
- componentes específicos de uma tela ou feature.

Cada widget deve ter propósito claro, API simples e parâmetros explícitos. Widgets específicos permanecem dentro da feature. Componentes genuinamente compartilhados podem ficar em uma camada comum, evitando duplicação.

Não se deve transformar todo elemento visual trivial em um arquivo independente. A extração deve melhorar legibilidade, reutilização, teste ou isolamento de responsabilidade.

### 3.3 Controllers

Controllers coordenam o comportamento da feature e mantêm a lógica fora da Page. Conforme a necessidade, podem ser responsáveis por:

- estado da tela e transições de estado;
- validação de campos e regras de entrada;
- ações disparadas pelo usuário;
- coordenação de operações assíncronas;
- tratamento e apresentação de erros em estados apropriados;
- chamadas a serviços e repositories;
- regras de negócio pertencentes à feature.

Controllers não devem construir árvores de widgets, definir estilos ou assumir responsabilidades de acesso direto a detalhes de infraestrutura quando isso puder ser isolado em repositories/datasources.

A tecnologia de gerenciamento de estado já adotada no projeto deve ser respeitada. A refatoração não deve introduzir outro padrão ou dependência sem justificativa técnica e avaliação de impacto.

### 3.4 Data

Quando houver necessidade de acesso a dados, a feature poderá possuir:

- **models:** representação e conversão dos dados;
- **repositories:** contratos e coordenação de operações de dados;
- **datasources:** implementação de acesso a banco, Supabase, armazenamento local, arquivos ou APIs.

A interface não deve acessar diretamente banco de dados, armazenamento ou endpoints. O Controller deve depender de contratos adequados, e não de detalhes de infraestrutura espalhados pela tela.

A arquitetura deve preservar a estratégia offline-first do produto: o acervo local continua sendo a referência operacional definida pelo projeto, e sincronização/conta não pode provocar sobrescrita silenciosa de dados locais.

## 4. Limite obrigatório de linhas para Pages

**Nenhum arquivo de Page poderá ultrapassar 500 linhas.**

Esse é um teto absoluto, não uma meta de tamanho.

Diretriz de trabalho:

- **Até 300 linhas:** faixa preferencial, quando compatível com a complexidade.
- **De 301 a 399 linhas:** revisar oportunidades de extração e simplificação.
- **A partir de 400 linhas:** sinal obrigatório para avaliar e planejar divisão antes de ampliar o arquivo.
- **Acima de 500 linhas:** violação arquitetural; a validação automatizada deverá reprovar a alteração.

A contagem deve considerar linhas físicas do arquivo, incluindo linhas em branco e comentários. Isso evita manipular a métrica por formatação ou compressão do código.

Não é permitido cumprir o limite por meio de código ilegível, múltiplas instruções na mesma linha, remoção de comentários úteis ou extrações artificiais. A prioridade é clareza e coesão.

Widgets e Controllers também devem ser mantidos enxutos. Não há um limite numérico universal para eles neste documento; arquivos extensos ou com múltiplas responsabilidades devem ser divididos com critério.

## 5. Componentes compartilhados

Componentes usados por várias features podem residir na camada compartilhada do projeto, respeitando a organização já existente.

Critérios para compartilhar:

1. O componente possui comportamento e aparência suficientemente estáveis.
2. Há uso real em mais de uma feature ou uma necessidade transversal clara.
3. A API não depende de detalhes exclusivos de uma tela.
4. A extração reduz duplicação sem criar acoplamento excessivo.

Um componente não deve ser movido para a camada global apenas porque parece potencialmente reutilizável. Componentes específicos permanecem próximos de quem os utiliza.

Tema, tokens visuais, tipografia, espaçamentos e componentes de design system devem manter uma fonte de verdade, preservando a identidade visual aprovada do Meu Acervo.

## 6. Convenções de nomenclatura

- Pastas de features em `snake_case`.
- Pages com sufixo `_page.dart`.
- Widgets com nomes descritivos relacionados à feature ou ao propósito.
- Controllers com sufixo `_controller.dart`.
- Repositories com sufixo `_repository.dart`.
- Datasources com sufixo `_datasource.dart`.
- Models com nomes de domínio claros e consistentes.

Exemplos: `home_page.dart`, `home_controller.dart`, `home_sheet_button.dart`, `library_repository.dart`.

## 7. Testabilidade e qualidade

Cada mudança estrutural deverá preservar o comportamento existente e incluir testes proporcionais ao risco.

- **Widgets:** renderização, interação, acessibilidade relevante, estados e callbacks.
- **Controllers:** validações, transições de estado, sucesso, falhas e cenários de borda.
- **Repositories/datasources:** mapeamento, persistência, erros e contratos.
- **Pages:** composição, navegação e integração entre os componentes.
- **Integração:** fluxos críticos completos, especialmente autenticação, biblioteca local, sincronização e leitura EPUB.

Antes e depois de cada refatoração, executar, quando aplicável:

1. formatação Dart;
2. análise estática;
3. testes unitários e de widgets relacionados;
4. testes de integração e regressão pertinentes;
5. builds suportados para os alvos afetados.

Testes automatizados bem-sucedidos não substituem a validação visual e funcional em dispositivos ou navegadores reais. Relatórios devem distinguir claramente o que foi executado, o que passou, o que falhou e o que não pôde ser testado.

## 8. Fiscalização automatizada no CI

A regra de 500 linhas para Pages deverá ser fiscalizada automaticamente no pipeline do GitHub Actions.

O verificador deverá:

- identificar arquivos de Page conforme a convenção de pastas/nomenclatura adotada;
- contar linhas físicas de forma consistente;
- falhar quando uma Page ultrapassar 500 linhas;
- apresentar o caminho do arquivo e a contagem encontrada;
- permitir execução local com o mesmo critério do CI.

O aviso a partir de 400 linhas poderá ser emitido como alerta, sem reprovar automaticamente o pipeline. A implementação deverá evitar classificar incorretamente widgets, testes ou outros arquivos como Pages.

A regra deve ser introduzida junto com documentação de uso e teste do próprio verificador. Não se deve declarar a fiscalização ativa antes de sua implementação e validação no CI.

## 9. Estratégia de migração para a V3

A adoção será progressiva e controlada:

1. Mapear todas as features, Pages, Widgets, Controllers, dependências e testes existentes.
2. Registrar tamanho dos arquivos, duplicações, acoplamentos e riscos.
3. Definir a estrutura-alvo de cada feature sem apagar ou substituir funcionalidades existentes.
4. Priorizar arquivos extensos, lógica misturada à interface e componentes duplicados.
5. Refatorar uma feature por vez, em mudanças pequenas e revisáveis.
6. Executar testes e análise após cada etapa.
7. Comparar comportamento e aparência com a versão anterior.
8. Atualizar documentação e registrar pendências conhecidas.
9. Integrar mudanças somente após revisão e aprovação.

Não realizar uma migração massiva e não alterar simultaneamente arquitetura, regras de negócio e identidade visual sem necessidade. Preservar o comportamento funcional, a experiência offline-first e as decisões visuais já aprovadas.

## 10. Critérios de aceite arquitetural

Uma feature será considerada adequada ao padrão quando:

- possuir `pages/`, `widgets/` e `controllers/`;
- cada camada respeitar suas responsabilidades;
- a Page tiver no máximo 500 linhas;
- componentes reutilizáveis estiverem extraídos com critério;
- persistência e acesso externo estiverem isolados quando aplicável;
- não houver duplicação injustificada de regras;
- os testes pertinentes estiverem presentes e passando;
- a análise estática não apresentar regressões introduzidas;
- a experiência visual e funcional tiver sido preservada e validada;
- não houver arquivos ou abstrações vazias criados apenas para cumprir estrutura.

## 11. Regra de manutenção

Este documento é a referência arquitetural para novas features e refatorações da V3. Qualquer exceção deverá ser justificada no contexto da mudança, documentada e aprovada em revisão.

A arquitetura deve servir à clareza do código e à evolução do produto — nunca o contrário.

---

**Resumo da convenção:** Feature-First; Pages para apresentação; Widgets para composição reutilizável; Controllers para estado e lógica; Data para persistência quando necessária; teto absoluto de 500 linhas por Page, fiscalizado pelo CI.

### Execução da fiscalização na V3

Execute `python3 tooling/dev/check_architecture.py` na raiz. O CI usa o
mesmo comando e executa os testes do verificador com
`python3 -m unittest discover -s tooling/dev -p test_check_architecture.py`.

O verificador conta linhas físicas de arquivos com classes Page derivadas
dos tipos de Widget reconhecidos. Fachadas de exportação ficam fora da
contagem. A partir de 400 linhas, o relatório pede revisão. As cinco
exceções transitórias em `tooling/dev/page_size_baseline.json` registram os
limites atuais. O CI bloqueia novos excessos e o crescimento acima desses
limites. Remova a entrada assim que o arquivo voltar a 500 linhas ou menos.
Use `--strict` para conferir o teto absoluto.

Os avisos de diretórios, nomenclatura de Pages e imports sinalizam pontos
para revisão. A análise é estática e heurística. A revisão da mudança
continua responsável por avaliar o comportamento e os limites entre camadas.
