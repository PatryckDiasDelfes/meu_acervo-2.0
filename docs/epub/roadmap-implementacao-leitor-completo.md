# Plano de implementação — Leitor EPUB completo

**Projeto:** Meu Acervo 2.0  
**Área:** Leitura / biblioteca digital / leitor EPUB  
**Branch:** `feature/epub-reader-complete-experience`  
**Dependência:** PR #13 — `feature/p1-conclusao-leitor-epub-sync`  
**Status:** roadmap em execução; implementação principal consolidada na PR #16 (Draft), ainda sujeita a validação automatizada e testes manuais Android/Web.

## 1. Objetivo

Evoluir o leitor EPUB existente para uma experiência de leitura completa, confiável e acessível, preservando a biblioteca digital, o progresso, a retomada e a arquitetura já adotados pelo Meu Acervo.

Este plano complementa `docs/leitor-epub.md`; não substitui suas regras de produto, identidade visual, segurança, armazenamento, integração com o catálogo ou governança. Antes de codificar, ler também `AGENTS.md`, a especificação mestra e o código atual.

O trabalho deve resultar em funcionalidades reais. Não aceitar botões sem ação, dados simulados, promessas de suporte não testadas ou controles cuja engine não consiga executar.

## 2. Estado inicial conhecido e dependências

A implementação já existente inclui biblioteca EPUB, importação local, abertura do arquivo, navegação paginada, posição CFI/progresso, retomada, organização em grade/lista, filtros e integração com a área Leitura. A PR #13 adiciona em sua branch painel de personalização com temas claro/sépia/escuro/verde, famílias tipográficas, tamanho, entrelinha, espaçamento de parágrafo, margem lateral, alinhamento, persistência local por livro e alternância dos controles por toque.

**Estado atualizado em 09/12/2026:** a PR #13 foi integrada à `main`. A PR #15 foi encerrada sem merge; seu escopo foi incorporado à PR #16, que concentra a experiência completa do leitor (personalização, navegação, anotações, TTS, controles Android, estatísticas e perfis). A PR #16 permanece aberta em Draft, baseada em `main`. A CI consultada não chegou a executar etapas nos runners, portanto não há aprovação automatizada atual. Testes com EPUBs reais em Android e Web continuam pendentes.

Antes de iniciar cada fase, auditar o código e atualizar a matriz abaixo com evidências de arquivos, testes e comportamento. Se uma funcionalidade já estiver pronta, validar e marcar como existente em vez de reimplementá-la.

## 2.1. Estado consolidado na PR #16

A PR #16 é a implementação de referência deste roadmap. O código atual já contempla biblioteca/importação local, preferências tipadas e versionadas, presets, temas personalizados, perfis nomeados, sumário, busca, marcadores, destaques, anotações, TTS, progresso, controles Android e painel de estatísticas. A presença de uma funcionalidade no código não equivale a suporte integral da engine nem a aceite multiplataforma.

- **Implementado no código:** funcionalidades descritas na seção de implementação da PR #16; consultar arquivos e testes da branch `feature/epub-kindle-reader-settings`.
- **Em melhoria estrutural:** extração gradual de responsabilidades da página `epub_library_page.dart` para serviços/modelos/widgets menores, sem reescrita ampla que aumente risco de regressão.
- **Validação pendente:** CI aprovada no HEAD atual, testes de integração com EPUBs reais e validação manual em Android e Web.
- **Não presumir concluído:** fixed-layout, conformidade integral EPUB 2/3, MathML e capacidades não comprovadas por corpus real.

## 3. Princípios técnicos obrigatórios

1. **Auditar antes de alterar:** identificar engine, versão, API disponível, limitações por plataforma, controllers, repositories, persistência, testes e contratos atuais.
2. **Não trocar de engine por impulso:** primeiro provar as capacidades de `flutter_epub_viewer` no Android e Web. Se não atender requisitos críticos, apresentar comparação técnica e plano de migração antes de substituir.
3. **Abstrair a engine:** manter o domínio desacoplado da biblioteca concreta por uma interface/adaptador do leitor. Não espalhar chamadas do plugin por widgets e regras de negócio.
4. **Preservar o original:** preferências visuais não devem modificar bytes do EPUB. A aplicação de CSS deve ser reversível e respeitar o modo “manter estilo original”.
5. **Posição estável:** preferir CFI/localizador estrutural da engine. Não usar índice de página visual como fonte única do progresso.
6. **Segurança:** conteúdo EPUB é não confiável. Scripts continuam desabilitados; validar pacote, sanitizar conteúdo conforme a engine, impedir acesso arbitrário a arquivos e não abrir recursos externos automaticamente.
7. **Mobile e Web são alvos separados:** declarar suporte somente após testes reais em ambos. Não assumir que WebView/plugin nativo possui equivalência no navegador.
8. **Persistência local primeiro:** mudanças de posição, marcações e preferências devem sobreviver a falha de rede. Sincronização remota deve ser idempotente e respeitar contratos e regras de autenticação já existentes.
9. **Sem regressões:** não quebrar importação, biblioteca, CFI, retomada, Paginômetro, acervo visitante, isolamento por conta ou navegação existente.
10. **Sem funcionalidades falsas:** se um recurso for impossível na engine/plataforma atual, registrar limitação e propor alternativa; não exibir controle inoperante.

## 4. Matriz de escopo

### 4.1 Renderização e fidelidade

- [ ] Validar EPUB 2 e EPUB 3 com corpus de arquivos reais e fixtures controladas.
- [ ] Validar XHTML/HTML, CSS incorporado e externo, fontes incorporadas, imagens raster, SVG, links internos e recursos relativos.
- [ ] Validar capitulares, tabelas, listas, citações, notas, quebras de seção e conteúdo com estilos editoriais complexos.
- [ ] Avaliar MathML/fórmulas; documentar suporte real e fallback legível quando não houver renderização.
- [ ] Implementar/validar layout reflowable para texto corrido.
- [ ] Avaliar fixed-layout EPUB, preservando viewport, proporção e posicionamento; não reformatar HQs/livros ilustrados como romance.
- [ ] Respeitar direção de leitura e metadados de idioma quando suportados.
- [ ] Não declarar conformidade total com EPUB 2/3 sem matriz de testes e evidências.

### 4.2 Tipografia e diagramação

- [ ] Finalizar e validar a personalização da PR #13.
- [ ] Separar “usar fonte do livro” de “substituir fonte do livro”.
- [ ] Adicionar famílias sans-serif e monospace, além das serifadas existentes.
- [ ] Investigar uma fonte amigável à dislexia; incluir apenas se houver licença adequada, arquivo empacotado e suporte real.
- [ ] Controles de tamanho, entrelinha, espaço entre parágrafos, margens horizontais e verticais e largura máxima de leitura.
- [ ] Alinhamento à esquerda/justificado.
- [ ] Hifenização automática por idioma somente se houver suporte confiável da engine/navegador; fallback deve ser sem hifenização artificial.
- [ ] Modo 1 ou 2 colunas em telas adequadas, respeitando fixed-layout, orientação e largura mínima legível.
- [ ] Restaurar padrões e persistir preferências por livro (ou por perfil, se já houver decisão arquitetural), sem perder posição.
- [ ] Recalcular layout e preservar a posição aproximada/CFI após cada mudança.

### 4.3 Temas, brilho e temperatura

- [ ] Tema claro.
- [ ] Tema sépia.
- [ ] Tema escuro.
- [ ] Tema AMOLED com fundo realmente `#000000`.
- [ ] Revisar contraste de texto, links, seleção, pop-ups e controles em todos os temas.
- [ ] Controle de brilho do conteúdo/tela somente quando a plataforma oferecer API confiável e permissões/efeitos forem compreensíveis.
- [ ] Gesto vertical na borda para brilho, com indicação visual e opção de desativar; não conflitar com gestos do sistema, seleção ou navegação.
- [ ] Temperatura de cor/filtro quente com estratégia compatível por plataforma. Não prometer filtro de luz azul via CSS se isso não alterar efetivamente a emissão/temperatura da tela.
- [ ] Presets diurno/noturno opcionais, sem substituir controles manuais.

### 4.4 Paginação, navegação e progresso

- [ ] Manter paginação e navegação anterior/próxima já existentes.
- [ ] Implementar rolagem vertical contínua se suportada pela engine; manter modo paginado.
- [ ] Preferência de animação de virada (sem animação / transição disponível), sem simular virada de folha se a engine não fornecer isso.
- [ ] Controles imersivos ocultáveis, sem interceptar links, imagens, seleção ou interações de conteúdo.
- [ ] Cabeçalho/rodapé discretos e ocultáveis.
- [ ] Mostrar progresso percentual confiável.
- [ ] Mostrar capítulo/seção atual e páginas/posições restantes somente quando houver métrica consistente; rotular estimativas.
- [ ] Estimar tempo restante por capítulo com base em texto/ritmo configurável e apresentar como estimativa, nunca como dado exato.
- [ ] Slider/controle de progresso com navegação e persistência sem gravações excessivas.
- [ ] Sumário navegável hierárquico e destaque do capítulo atual.
- [ ] Zoom de imagens em visualizador dedicado (pan/zoom), preservando posição ao fechar.
- [ ] Notas de rodapé/endnotes em pop-up ou bottom sheet, com retorno ao ponto de origem e suporte a links de retorno quando o EPUB oferecer âncoras válidas.

### 4.5 Ferramentas de apoio

- [ ] Seleção de texto consistente em Android e Web.
- [ ] Ação contextual para copiar, pesquisar, dicionário, tradução, destacar e anotar, conforme suporte.
- [ ] Dicionário offline com fonte/licença e pacote de dados definidos; não depender de rede para anunciar consulta offline.
- [ ] Tradução online claramente identificada como dependente de conexão; não enviar texto privado sem ação explícita do usuário.
- [ ] Destaques com múltiplas cores, edição e exclusão.
- [ ] Anotações/comentários vinculados a trecho por CFI/localizador e texto selecionado, com tolerância a mudança de layout.
- [ ] Tela/lista de destaques e notas por livro, com navegação de volta ao trecho.
- [ ] Busca no conteúdo completo, resultados com contexto, contagem e navegação entre ocorrências.
- [ ] Normalização de acentos e opção de diferenciar maiúsculas/minúsculas, se viável.
- [ ] TTS: selecionar voz disponível, velocidade, pausar/retomar, avançar/retroceder e acompanhar posição.
- [ ] Destaque de frase/palavra sincronizado somente quando a engine TTS fornecer sincronização confiável; documentar diferença entre Android e Web.
- [ ] Recursos devem funcionar sem autenticação quando forem locais, conforme regras de visitante; sincronização exige a política de conta existente.

## 5. Modelo de dados e persistência

Antes de criar tabelas ou migrações, verificar se já existem estruturas equivalentes. Reutilizar os contratos atuais e preferir alterações aditivas.

Conceitos a persistir, conforme aplicável:
- Preferências de leitura: tema, fonte, tamanho, espaçamentos, margens, alinhamento, colunas, fluxo, animação e preservação do CSS original.
- Marcadores: ID, livro/arquivo, localizador, rótulo opcional, data.
- Destaques: ID, livro/arquivo, localizador inicial/final, trecho de referência, cor, data.
- Anotações: ID, destaque/localizador relacionado, conteúdo, datas.
- Progresso: CFI/localizador, recurso/href, percentual normalizado, hash/versão do arquivo, atualizado em.
- Busca: índice local derivado e descartável, sem necessidade de sincronização por padrão.
- TTS: posição/estado apenas se necessário para retomada; não armazenar áudio sem decisão explícita.

Requisitos:
- Isolamento por conta e modo visitante.
- Migrações versionadas e compatíveis; nunca editar migração já aplicada.
- Sincronização idempotente e resolução de conflitos documentada.
- Remover arquivo não deve apagar marcações sem confirmação e política clara.
- Mudança de arquivo/hash deve detectar localizadores possivelmente inválidos e preservar backup do progresso anterior.

## 6. UX e organização do painel

Organizar as ferramentas sem sobrecarregar a página de leitura. Proposta:
- Painel “Aparência”: tema, brilho quando disponível, temperatura, fonte, tamanho, entrelinha, parágrafo, margens, alinhamento e colunas.
- Painel “Leitura”: paginação/rolagem, animação, cabeçalho/rodapé, progresso e tempo estimado.
- Painel “Livro”: sumário, busca, marcadores, notas e destaques.
- Menu contextual de seleção: copiar, dicionário, traduzir, destacar, anotar e pesquisar.
- Visualizador de imagem em tela cheia.
- Pop-up de nota sem abandonar a página atual.

A interface deve seguir tokens e componentes existentes do Meu Acervo. Painéis devem ser acessíveis, responsivos e operáveis por toque, mouse e teclado. Preferências devem atualizar o conteúdo imediatamente quando possível e oferecer “Restaurar padrões”.

## 7. Plano de execução por fases

### Fase 0 — Auditoria técnica e prova de capacidade
- [ ] Ler documentação e código atual.
- [ ] Mapear API da engine e versão instalada.
- [ ] Criar matriz Android/Web para cada capacidade crítica.
- [ ] Preparar corpus de EPUBs de teste: EPUB 2, EPUB 3, romance, CSS complexo, imagens/SVG, notas, tabelas, MathML e fixed-layout.
- [ ] Identificar dependências, licenças, riscos e limitações.
- [ ] Apresentar decisão técnica antes de trocar engine ou adicionar dependência de alto impacto.

**Saída obrigatória:** relatório de auditoria, matriz de capacidades e plano de arquivos afetados.

### Fase 1 — Consolidar experiência básica
- [ ] Finalizar PR #13 e corrigir os problemas de análise/testes.
- [ ] Completar temas claro, sépia, escuro e AMOLED.
- [ ] Completar controles tipográficos, margens e largura.
- [ ] Adicionar preservar/substituir estilo original.
- [ ] Melhorar gestos e controles imersivos.
- [ ] Testar persistência de preferências e preservação do CFI.

**Critério de saída:** personalização funcional e estável em Android e Web, ou limitações explicitamente registradas.

### Fase 2 — Renderização e navegação avançada
- [ ] Validar EPUB 2/3 e conteúdo HTML/CSS/SVG/imagens.
- [ ] Corrigir fidelidade sem destruir CSS editorial.
- [ ] Reflowable e avaliação/implementação fixed-layout.
- [ ] Rolagem contínua e modo paginado.
- [ ] Sumário, navegação por capítulo e progresso.
- [ ] Pop-up de notas e zoom de imagens.
- [ ] Duas colunas e hifenização apenas onde suportadas.

**Critério de saída:** corpus de compatibilidade aprovado e limitações por plataforma documentadas.

### Fase 3 — Ferramentas de estudo
- [ ] Seleção de texto.
- [ ] Destaques coloridos.
- [ ] Anotações associadas a localizadores.
- [ ] Busca interna.
- [ ] Dicionário offline.
- [ ] Tradução online sob ação explícita.

**Critério de saída:** dados persistem, reabrem no trecho correto e não são perdidos ao alterar tema/fonte ou reiniciar o app.

### Fase 4 — Acessibilidade e TTS
- [ ] Integrar TTS compatível com plataformas suportadas.
- [ ] Controles de voz e velocidade.
- [ ] Sincronização de frase/palavra quando disponível.
- [ ] Fonte amigável à dislexia com licença verificada.
- [ ] Revisão de acessibilidade, foco, contraste e navegação por teclado.

**Critério de saída:** testes de voz/acessibilidade documentados por plataforma.

### Fase 5 — Qualidade, desempenho e entrega
- [ ] Testes de regressão completos.
- [ ] Testes com EPUBs grandes e conteúdo complexo.
- [ ] Testes de lifecycle, offline, retomada e preferências.
- [ ] Perfil de memória/performance e descarte da engine.
- [ ] Validar Android físico/emulador e navegador Web real.
- [ ] Atualizar documentação, matriz de suporte e relatório final.

## 8. Estratégia de testes obrigatória

### Unitários
- Serialização/migração das preferências.
- Cálculo de progresso e estimativas.
- Resolução de localizadores.
- Persistência de marcadores, destaques e anotações.
- Indexação e busca.
- Gestão de conflitos/versões de arquivo.

### Widget
- Painel de aparência e restauração.
- Alternância de tema e fluxo.
- Pop-up de notas.
- Sumário e navegação.
- Menu de seleção.
- Estados vazios, erro e carregamento.
- Layout mobile/tablet/desktop.

### Integração e plataforma
- Abrir arquivos EPUB reais.
- Alterar fonte/tema sem perder posição.
- Navegar, fechar e retomar.
- Rolagem e paginação.
- Links, imagens, notas e sumário.
- Busca e navegação de resultados.
- Seleção/destaque/anotação.
- TTS nos alvos suportados.
- Android e Web testados separadamente.

Comandos mínimos no diretório `apps/client`:
- `dart format --output=none --set-exit-if-changed lib test`
- `flutter analyze`
- `flutter test --reporter expanded`
- `flutter build apk --debug`
- `flutter build web`

Executar também os testes de navegador/integração disponíveis no projeto. Se um comando não puder ser executado no ambiente, registrar explicitamente como não executado; não inferir sucesso a partir de CI antigo ou de compilação isolada.

## 9. Critérios de aceite globais

- [ ] PR #13 integrada ou dependência técnica resolvida e documentada.
- [ ] Preferências completas persistem e são aplicadas ao conteúdo real.
- [ ] Tema AMOLED é preto puro e legível.
- [ ] Usuário pode preservar o estilo original do livro.
- [ ] EPUB 2 e EPUB 3 testados com corpus identificado.
- [ ] Suporte reflowable validado.
- [ ] Fixed-layout suportado ou limitação explícita com alternativa.
- [ ] Paginação e rolagem contínua funcionam onde suportadas.
- [ ] Sumário, notas e imagens são navegáveis.
- [ ] Progresso e retomada preservam o localizador.
- [ ] Busca, destaques e anotações são persistentes e navegáveis.
- [ ] Dicionário offline e tradução têm comportamento e dependências transparentes.
- [ ] TTS funciona nos alvos declarados, com limitações de sincronização documentadas.
- [ ] Nenhuma funcionalidade aparece como disponível se não executar.
- [ ] Não há regressões na biblioteca, Paginômetro, visitante, autenticação ou isolamento.
- [ ] Formatação, análise, testes e builds executados com resultados anexados.
- [ ] Testes manuais em Android e Web registrados com arquivos utilizados.

## 10. Regras para o Codex e relatório de entrega

Trabalhar em incrementos pequenos, mantendo o projeto compilável. Não implementar todas as fases em um único diff gigantesco. Ao iniciar, apresentar diagnóstico e plano de arquivos; ao concluir cada fase, listar arquivos alterados, decisões técnicas, testes executados e pendências.

O relatório final deve incluir:
1. Funcionalidades efetivamente entregues.
2. Arquivos criados/modificados.
3. Engine e dependências, versões e licenças.
4. Matriz de suporte Android/Web.
5. Evidências dos EPUBs usados nos testes.
6. Comandos executados e resultados reais.
7. Limitações conhecidas.
8. Migrações e impacto em dados, se houver.
9. Pendências que exigem decisão humana.

**Não marcar este plano inteiro como concluído por implementar apenas a personalização.** Cada fase tem seus próprios critérios de saída.

## 11. Auditoria inicial da engine — 08/12/2026

**Engine identificada:** `flutter_epub_viewer 2.2.1`, baseada em epub.js. A documentação pública da versão consultada declara suporte a Android e Web, com renderização em WebView/iframe. A tabela abaixo separa capacidade da engine de implementação já comprovada no Meu Acervo.

| Capacidade | Evidência da engine | Estado no Meu Acervo |
|---|---|---|
| EPUB em bytes locais | `EpubSource.fromData` | Implementado na biblioteca |
| Paginação | `EpubFlow.paginated` | Implementado |
| Rolagem contínua | `EpubFlow.scrolled` | Disponível na API, não ativar antes de resolver/validar navegação de capítulos |
| Sumário | `onChaptersLoaded`, `EpubChapter.href` e `display` | Implementado na PR #16 |
| Busca | `search` com resultados e CFI | Implementado na PR #16 |
| Progresso | `EpubLocation.progress`, CFI e páginas por capítulo | Persistência do CFI/progresso e indicador por capítulo implementados na PR #16 |
| Destaques | `addHighlight` / `removeHighlight` | Persistência local por CFI e restauração adicionadas na PR #16 |
| Sublinhado | `addUnderline` / `removeUnderline` | API disponível; integração de produto pendente |
| Seleção de texto | `onTextSelected`, `onSelection` | Seleção conectada ao fluxo de destaque na PR #16 |
| Notas de rodapé | Callback `onFootnoteTapped` | API documentada; interface do Meu Acervo pendente |
| Fixed-layout | Não há garantia explícita na documentação consultada | Não declarar suporte até prova com corpus real |
| Contagem total de páginas | A engine não fornece total global confiável | Usar progresso percentual e páginas do capítulo; não inventar total global |
| TTS, dicionário e tradução | Não fazem parte das APIs da engine | Exigem implementação/integração separada |

### Limitações técnicas conhecidas

- Na Web, o conteúdo EPUB é renderizado em iframe acima da cena Flutter; controles Flutter sobrepostos podem não receber toques. Manter ações no AppBar/painéis Flutter e não desmontar a engine ao abrir os painéis.
- A documentação da engine registra que, no modo de rolagem contínua, a navegação para capítulos pode pousar além da posição solicitada. A implementação mantém o modo paginado até que essa limitação seja testada e resolvida.
- O progresso percentual só é confiável depois que a engine termina de gerar as localizações. Não apresentar progresso inicial como definitivo.
- A engine não oferece uma contagem total global de páginas; `chapterPage` e `chapterTotalPages` são páginas do capítulo atual.
- A documentação consultada não comprova suporte completo a fixed-layout, MathML ou conformidade integral com EPUB 2/3. Esses itens dependem do corpus de testes e não devem ser anunciados como garantidos.

### Evidências e limites desta auditoria

A auditoria identifica APIs documentadas, mas não substitui testes com EPUBs reais. Permanecem obrigatórios testes Android e Web com EPUB 2, EPUB 3, CSS complexo, imagens/SVG, notas, tabelas e fixed-layout. A validação de integração deve verificar links, seleção, CFI, temas, destaques, retomada e comportamento de lifecycle.
