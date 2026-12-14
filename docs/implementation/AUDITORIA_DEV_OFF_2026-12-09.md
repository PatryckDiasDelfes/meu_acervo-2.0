# Auditoria técnica — branch dev-off

**Data:** 09/12/2026  
**Escopo:** inicialização sem backend, navegação offline, persistência local do acervo/EPUB, importação EPUB e pipeline de exportação Android.

## Resultado executivo

A branch mantém um caminho offline separado da inicialização autenticada. Quando as três configurações de backend não estão presentes, `main()` inicializa Hive e abre `SetupRequiredApp`, que utiliza `createOfflineRouter`. Esse roteador oferece Home, Acervo local e biblioteca EPUB sem construir `AcervoApi`, `SessionController` ou inicializar Supabase.

O EPUB é persistido no Hive em uma caixa com identificador local estável (`offline-epub-preview`). A sincronização de posição é opcional e só é construída quando existe uma sessão Supabase correspondente; falhas de conexão não devem impedir a abertura da cópia local.

## Melhorias aplicadas nesta auditoria

- Criado teste de regressão para abrir a biblioteca EPUB a partir da Home offline.
- Criado teste para garantir que rotas conectadas indisponíveis redirecionem à Home no modo offline.
- Pipeline `native.yml` agora executa formatação, análise estática e testes de EPUB/acervo/roteador offline antes de tentar gerar o APK.
- Mantida a exportação do código versionado com `git archive`, além do APK debug como artefatos do workflow.

## Pontos de atenção identificados

### 1. Validação executável ainda bloqueada — alta prioridade

As execuções recentes do workflow terminam com falha antes de iniciar qualquer step. O job retorna lista de etapas vazia, sem logs e sem artefatos. Portanto, ainda não há evidência de que o código passe por `flutter analyze`, testes ou build Android nesta branch. O problema observado é anterior à compilação; não há base para atribuí-lo a uma falha de código ou a uma causa específica do runner.

### 2. Leitor concentrado em um único arquivo — prioridade média

`epub_library_page.dart` contém aproximadamente 3.665 linhas e reúne biblioteca, importação, estado de leitura, controles, configurações, anotações, áudio e interface do leitor. Isso aumenta o custo de manutenção e o risco de regressões. Recomenda-se decomposição incremental, mantendo comportamento e testes a cada extração; não realizar uma reescrita ampla antes de recuperar a CI.

### 3. Escopo funcional do modo offline — limitação intencional

A versão offline disponibiliza Home, acervo visitante local e leitor EPUB. Social, perfil conectado, empréstimos remotos, premium, contribuições e sincronização entre dispositivos continuam dependentes de API, autenticação ou Supabase. O código desses módulos permanece no repositório, mas não deve ser apresentado como funcionalidade offline.

### 4. Importação de EPUB

A importação já aplica limite de 25 MiB ao arquivo, limite agregado de 100 MiB descompactado, limite de entradas, validação de caminhos, rejeição de links simbólicos e criptografia ZIP, além de validação do pacote e extração limitada da capa. A cobertura unitária existente verifica EPUB válido/inválido, metadados, duplicidade e limite de tamanho. Testes com arquivos reais e dispositivos Android continuam necessários.

## Matriz de validação

| Verificação | Estado |
|---|---|
| Revisão estática do fluxo offline | Concluída |
| Testes de navegação offline adicionados | Concluído no código |
| Formatação e análise estática via CI | Pendente |
| Testes Flutter via CI | Pendente |
| Build APK debug | Pendente |
| Instalação e leitura de EPUB real em Android | Pendente |
| Verificação de persistência após fechar/reabrir o app | Pendente em dispositivo |

## Próxima sequência recomendada

1. Recuperar a execução dos runners do GitHub Actions e obter resultado real da CI.
2. Instalar o APK debug em Android e validar importação, abertura, navegação, salvamento da posição e reabertura offline.
3. Extrair a biblioteca EPUB e o leitor para componentes/controllers menores, com testes preservando os fluxos existentes.
4. Depois, revisar compatibilidade Android/Web e documentar as diferenças comprovadas da engine EPUB.
