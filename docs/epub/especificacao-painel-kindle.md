# Especificação de implementação — Painel de leitura estilo Kindle

**Projeto:** Meu Acervo 2.0  
**Área:** Leitor EPUB  
**Branch:** `feature/epub-kindle-reader-settings`  
**Base:** `main` após PR #13  
**Status:** implementação iniciada; esta especificação é o contrato funcional e técnico da entrega.

## 1. Objetivo

Evoluir o leitor EPUB existente para uma experiência imersiva com painel inferior expansível e quatro abas: **Fonte**, **Layout**, **Temas** e **Mais**. As opções precisam alterar a renderização real do EPUB ou executar uma ação funcional. Não aceitar controles decorativos, estados que não sejam persistidos quando necessário ou promessas de suporte sem validação por plataforma.

Preservar a biblioteca EPUB, os bytes originais do arquivo, a posição CFI, o progresso, a retomada, a segurança e a compatibilidade existente. Não substituir a engine sem auditoria documentada de suas capacidades no Android e Web.

## 2. Referência de UX obrigatória

- Leitura imersiva: conteúdo ocupa a tela; barras superior/inferior ficam ocultas durante a leitura e reaparecem ao tocar.
- Painel inferior com alça de arraste, abas persistentes e rolagem interna quando necessário.
- Aparência visual inspirada nas referências Kindle fornecidas: painel escuro, seleção claramente identificável, controles compactos e feedback imediato.
- A interface deve adaptar-se a Android e Web; mouse, toque, teclado, leitores de tela e foco devem ser considerados.
- O painel não deve cobrir controles essenciais de navegação nem interceptar seleção/link dentro do livro.

## 3. Aba Fonte

Implementar:
- Lista horizontal ou grade compacta com amostra tipográfica e nome.
- Famílias de referência: Bookerly, Caecilia, Droid Serif, Georgia e Helvetica.
- Manter também as famílias já existentes no projeto, se tecnicamente válidas.
- Não apresentar uma fonte como disponível se ela não estiver empacotada, licenciada ou instalada de forma garantida. Definir fallback explícito.
- Controle de tamanho de fonte com limites acessíveis, valor atual e semântica.
- Controle de espaçamento tipográfico; separar entrelinha e espaçamento entre parágrafos quando a engine permitir.
- Prévia realista e aplicação imediata.
- Opção de respeitar CSS/fonte original do livro versus substituir tipografia, caso suportado sem quebrar conteúdo editorial.

## 4. Aba Layout

Implementar:
- Cor da página: Branco, Creme/Sépia, Verde-claro e Preto. Preto deve ser realmente preto quando selecionado como tema preto/AMOLED; garantir contraste de texto, links, seleção e pop-ups.
- Opção “Atualizar página usando o tema do sistema”, com observação clara de que só atua quando o sistema/plataforma expõe o tema.
- Fluxo: paginação e rolagem vertical contínua. Desabilitar controles incompatíveis com o fluxo atual.
- Margens: pequenas, médias e grandes, com prévia visual.
- Alinhamento: justificado e à esquerda.
- Trava de orientação: bloquear na orientação atual e retornar à orientação automática do sistema. Se Web não permitir controle confiável, ocultar/desabilitar com explicação.
- Alterações de layout devem preservar/restaurar o CFI ou localização estrutural mais próxima possível.

## 5. Aba Temas

Presets:
- **Compacto:** menor tamanho/entrelinha/espaços e margens compactas.
- **Padrão:** configuração equilibrada.
- **Grande:** tipografia maior e espaçamento confortável.
- **Baixa visão:** texto ampliado, contraste reforçado, alvos de toque maiores e espaçamento adequado.

Temas personalizados:
- Salvar configuração atual como novo tema com nome.
- Listar, aplicar, renomear/editar e excluir temas criados pelo usuário.
- Validar nome, impedir duplicatas ambíguas e confirmar exclusão.
- Persistir localmente; manter isolamento por conta/visitante conforme padrão de armazenamento do projeto.
- Aplicar preset deve alterar um conjunto consistente de preferências, sem sobrescrever preferências não relacionadas (por exemplo, brilho ou opções de acessibilidade).

## 6. Aba Mais

Implementar somente com comportamento real:
- **Leitor assistivo:** TTS com play/pausa, parar, velocidade e seleção de voz quando disponível. Sincronizar destaque com palavra/frase apenas se a API de TTS oferecer eventos confiáveis. Declarar diferenças Android/Web.
- **Régua de leitura:** sobreposição configurável (cor/opacidade/altura), ativar/desativar, não bloquear seleção, links ou rolagem.
- **Progresso:** escolher localização/progresso no livro, tempo restante estimado ou ocultar. Estimativa deve ser rotulada como estimativa e baseada em ritmo de leitura configurável ou medido.
- **Relógio visível:** horário local, respeitando ciclo de vida e sem timers redundantes.
- **Botões de volume:** virar página quando a plataforma permitir captura segura dos eventos; não interceptar volume do sistema em contextos não suportados.
- **Animação de virada:** habilitar apenas se a engine oferecer transição real. Desabilitar quando rolagem contínua estiver ativa e explicar o motivo.
- **Menu de anotações:** mostrar/ocultar menu contextual ao selecionar texto; não simular anotações se persistência e navegação ao trecho não estiverem implementadas.

## 7. Controles do leitor

Barra superior:
- Voltar.
- Sumário hierárquico.
- Busca no conteúdo.
- Anotações/marcadores.
- Acesso ao painel de personalização.
- Compartilhamento, somente se houver ação funcional e segura.
- Mais opções.

Área de leitura:
- Renderização do conteúdo EPUB sem modificar o arquivo original.
- Links, imagens, SVG, tabelas, listas, fórmulas e recursos internos conforme suporte real da engine.
- Seleção de texto e ações contextuais.
- Marcadores e navegação por CFI/localizador.
- Navegação por capítulo e retorno ao ponto anterior quando aplicável.

Rodapé:
- Crédito/identificação do livro quando disponível.
- Localização atual e progresso percentual confiável.
- Barra de progresso navegável se a engine expuser localizadores consistentes.
- Não chamar índice visual de “página real” quando o EPUB for reflowable.

Brilho:
- Controle de brilho e modo automático apenas se a plataforma oferecer API real e permissões adequadas.
- Se não houver API, não mostrar slider falso. Pode-se oferecer brilho do conteúdo apenas se isso for claramente distinguido do brilho físico da tela.
- Persistir preferência quando tecnicamente suportada.

## 8. Modelo de preferências

Criar um modelo tipado e versionado, separado do widget, com serialização e migração segura. Deve incluir no mínimo:
- fontFamily, fontSize, lineHeight, paragraphSpacing;
- pageColor/theme, useSystemTheme;
- scrollMode, pageAnimation;
- marginPreset ou horizontal/vertical margins;
- textAlignment;
- orientationLock;
- readingPreset e customThemes;
- readingRuler settings;
- progressDisplay;
- showClock;
- volumePageTurning;
- annotationSelectionMenu;
- brightness mode/value apenas quando suportado;
- TTS voice/rate quando aplicável.

Definir claramente quais preferências são globais, por perfil ou por livro. Preservar compatibilidade com a chave legada `epub_reader_settings_<bookId>` da PR #13 e migrar sem perda. Preferências visuais não devem modificar os bytes do EPUB.

## 9. Arquitetura e regras técnicas

- Auditar `flutter_epub_viewer` versão declarada no `pubspec.yaml`, sua API e limitações reais em Android/Web antes de implementar controles dependentes da engine.
- Extrair estado e regras para controller/notifier e modelo de domínio; widgets ficam responsáveis pela apresentação.
- Criar adaptador para a engine para evitar chamadas do plugin espalhadas pela UI.
- Usar debounce/throttle em persistência de sliders e progresso.
- Tratar ciclo de vida, descarte do controller, erros de carregamento e falhas de persistência.
- EPUB é conteúdo não confiável: manter scripts desabilitados, não abrir recursos externos automaticamente e não permitir acesso arbitrário a arquivos.
- Não remover ou reescrever CSS interno indiscriminadamente. Preferências do usuário devem ser aplicadas com regras de precedência controladas.
- Se uma capacidade não existir na engine ou em uma plataforma, registrar evidência e apresentar fallback honesto. Não exibir controle inoperante.

## 10. Plano incremental de implementação

### Etapa A — Auditoria e fundação
- Inspecionar implementação atual da PR #13, API da engine e testes.
- Criar matriz de capacidades Android/Web para fluxo, temas, fontes, CFI, capítulos, busca, TTS, brilho, orientação e eventos de volume.
- Criar modelo tipado/versionado de preferências, migração da chave legada e testes unitários.
- Extrair controller/adaptador sem regressão.

### Etapa B — Painel e aparência
- Construir painel expansível com as quatro abas.
- Implementar Fonte, Layout, presets e temas personalizados.
- Aplicar preferências à renderização real.
- Testar persistência, migração, restauração e preservação do CFI.

### Etapa C — Ferramentas de leitura
- Implementar progresso configurável, relógio e régua.
- Integrar TTS com limites por plataforma.
- Implementar menu contextual de anotações/seleção com ações reais.
- Sumário, busca e marcadores devem usar APIs reais da engine e localizadores persistentes.
- Implementar controles de volume, orientação, brilho e animação apenas após prova de capacidade por plataforma.

### Etapa D — Qualidade
- Testes unitários do modelo, presets, migração e persistência.
- Widget tests de cada aba, controles desabilitados, acessibilidade e responsividade.
- Testes de integração com EPUBs reais EPUB 2 e EPUB 3.
- Validar CSS interno, imagens, SVG, tabelas, links, capítulos, notas e fórmulas quando houver corpus.
- Executar format, analyze, tests, build APK debug e build Web.
- Registrar testes manuais Android e Web; não declarar testado se não executado.

## 11. Critérios de aceite

- [ ] Painel com quatro abas e navegação estável.
- [ ] Todas as opções de Fonte e Layout alteram o conteúdo EPUB de verdade.
- [ ] Presets Compacto, Padrão, Grande e Baixa visão aplicam conjuntos coerentes.
- [ ] Temas personalizados podem ser salvos, aplicados, editados e excluídos.
- [ ] Preferências persistem e migram os dados anteriores.
- [ ] Alterar configurações não perde posição/progresso.
- [ ] Rolagem e paginação funcionam conforme capacidades comprovadas.
- [ ] TTS, régua, progresso, relógio e menu de seleção executam suas funções.
- [ ] Orientação, volume, animação e brilho não aparecem como disponíveis sem suporte real.
- [ ] Android e Web têm matriz de suporte e testes independentes.
- [ ] Nenhuma regressão na importação, biblioteca, retomada ou segurança.
- [ ] Format, analyze, testes e builds têm resultados registrados.
- [ ] Limitações conhecidas estão documentadas.

## 12. Relatório por entrega

Ao concluir cada etapa, registrar: arquivos alterados, decisões técnicas, comportamento implementado, cobertura de testes, comandos executados e resultado, matriz Android/Web, limitações e pendências. Não marcar o escopo completo como concluído ao entregar somente o painel visual.


## 13. Auditoria inicial da engine — `flutter_epub_viewer 2.2.1`

Consulta realizada em 07/12/2026 na documentação pública do pacote e no changelog da versão declarada no `pubspec.yaml`. Esta é uma auditoria documental inicial; ainda não substitui teste em dispositivo Android e navegador real.

### Capacidades documentadas

| Recurso | Evidência/API | Decisão |
|---|---|---|
| Android e Web | Plataformas listadas pelo pacote; Web usa iframe e interop JS, Android usa WebView | Manter a engine atual nesta etapa |
| Fonte, tamanho e tema | `setFontSize`, `updateTheme`, `EpubTheme.custom`, `customCss` | Suportável; validar CSS em EPUBs reais |
| Rolagem/paginação | `EpubFlow.paginated`, `EpubFlow.scrolled`, `setFlow` | Implementar seletor, com ressalva para navegação em fluxo contínuo |
| Sumário | `onChaptersLoaded`, `getChapters`, `display(cfi:)` | Implementável com lista hierárquica |
| Busca | `search(query:)` e resultados com localizadores | Implementável; tratar timeout e livros grandes |
| Progresso/retomada | `onRelocated`, CFI, `progress`, `onLocationLoaded`, cache de locations | Persistir CFI e locations; progresso só é confiável após geração das locations |
| Seleção e anotações | callbacks de seleção, `addHighlight`, `addUnderline`, remoção e clique em anotação | Implementar após definir persistência local e formato dos intervalos |
| Notas de rodapé | `onFootnoteTapped` | Implementável com painel/modal próprio |
| Scripts do EPUB | `allowScriptedContent: false` | Manter scripts desativados |
| Texto para acessibilidade | `extractText`, `extractCurrentPageText` | Pode alimentar uma integração TTS externa, sujeita a avaliação de voz/eventos |

### Limitações e controles que não devem ser simulados

- A engine não fornece total de páginas do livro inteiro. Usar percentual/localizações e, quando disponível, página do capítulo; nunca apresentar isso como paginação impressa.
- A documentação registra uma limitação de navegação por capítulo em fluxo contínuo. A opção de rolagem deve ser testada e a navegação deve manter fallback honesto.
- A engine não documenta API de brilho físico da tela, bloqueio de orientação ou captura de teclas/botões de volume. Esses controles não serão exibidos como funcionais sem integração nativa específica e validação por plataforma.
- TTS, sincronização de destaque por palavra, relógio e régua são recursos da aplicação, não recursos prontos da engine. Cada um exige implementação própria e testes de ciclo de vida/acessibilidade.
- A animação de virada não possui contrato público de personalização suficiente para prometer uma animação customizada. Manter indisponível até prova prática.
- A documentação registra que buscas podem expirar em livros muito grandes; tratar `TimeoutException` e oferecer mensagem de recuperação.

### Referências técnicas consultadas

- Documentação/API: https://pub.dev/documentation/flutter_epub_viewer/latest/
- Página do pacote e matriz de plataformas: https://pub.dev/packages/flutter_epub_viewer
- Changelog 2.2.1 / 2.2.0: https://pub.dev/packages/flutter_epub_viewer/changelog

### Estado após esta auditoria

- [x] Identificada a engine e a versão declarada.
- [x] Confirmadas APIs documentadas de tema, fluxo, sumário, busca, progresso, seleção e anotações.
- [x] Registradas limitações que impedem controles falsos.
- [ ] Testar Android e Web com EPUB 2/3 reais.
- [ ] Validar comportamento real de CSS, seleção, CFI e rolagem contínua.
- [ ] Concluir migração da configuração legada e testes Flutter no ambiente de execução.


## 14. Estado real da implementação — atualização 07/12/2026

### Implementado nesta branch

- [x] Modelo tipado/versionado de preferências e compatibilidade de leitura do JSON legado.
- [x] Painel de quatro abas: Fonte, Layout, Temas e Mais.
- [x] Famílias tipográficas, tamanho (14–40 px), entrelinha e espaçamento de parágrafo.
- [x] Temas claro, sépia, verde e escuro; opção de acompanhar tema do sistema.
- [x] Opção para respeitar a formatação original do EPUB.
- [x] Fluxo paginado/rolagem contínua usando `EpubController.setFlow`.
- [x] Margens, alinhamento e bloqueio de orientação atual no Android (Web não oferece esse controle nesta implementação).
- [x] Presets Compacto, Padrão, Grande e Baixa visão.
- [x] Salvar, aplicar, renomear e excluir temas personalizados.
- [x] Régua visual no Android; desabilitada no Web por limitações de sobreposição do iframe.
- [x] Exibição/ocultação do progresso percentual, relógio e navegação anterior/próxima.
- [x] Sumário, busca textual com tratamento de timeout e marcadores persistidos localmente.
- [x] Seleção de texto com ações de destaque/sublinhado e persistência local; anotações são reaplicadas ao abrir o livro.
- [x] Gerenciador de anotações com retorno ao CFI, exclusão do destaque/sublinhado e edição de nota textual persistida junto ao trecho.
- [x] Posição CFI e progresso continuam salvos no registro local do livro.
- [x] Controles superior/inferior ocultam durante leitura e retornam ao tocar na área central.
- [x] Scripts embutidos no EPUB continuam desativados.

### Ainda não implementado (não apresentar como funcional)

- [x] TTS da página atual com extração pelo `EpubController`, fala segmentada para respeitar limites dos motores, controles iniciar/parar, callback de progresso por palavra e velocidade configurável persistida (25%–100% da escala normalizada do motor; a velocidade efetiva varia por plataforma/voz). A palavra atual é exibida em um indicador sincronizado fora do conteúdo. **Pendente:** aplicar o destaque da palavra diretamente no DOM/CFI do EPUB; a engine não expõe mapeamento público confiável de offsets de fala para CFI. Não declarar como destaque in-content concluído.
- [x] Estimativa de tempo restante baseada no ritmo observado durante a sessão atual, exibida como estimativa e liberada somente após progresso mensurável e janela mínima de 30 segundos. A estimativa é recalibrada se o leitor voltar no texto; não representa previsão baseada no histórico completo do usuário.
- [x] Botões físicos de volume no Android com opção persistida para ativar/desativar a virada de página. Volume + avança; Volume − retorna. Quando ativado, as teclas são consumidas e deixam de alterar o volume de mídia. Disponível somente no fluxo paginado; Web/iOS mantêm comportamento de volume padrão.
- [x] Opção Android para ativar/desativar `useSnapAnimationAndroid` da engine. É uma animação nativa de encaixe, não efeito de página curvada; a documentação alerta que o callback `onRelocated` pode falhar com essa opção ativa, portanto vem desativada por padrão e permanece experimental.
- [x] Controle de brilho da janela do aplicativo no Android, com slider e restauração do brilho anterior ao sair do leitor. Não altera o brilho global do sistema nem oferece brilho automático; iOS/Web ainda não têm controle nesta implementação.
- [x] Compartilhamento do trecho selecionado pela folha nativa do Android; iOS/Web usam fallback de cópia para a área de transferência. **Pendente:** deep links para localização do trecho, compartilhamento com referência/ISBN e gestão avançada de notas.
- [ ] Testes de integração com EPUBs reais em Android e Web, incluindo TTS, teclas de volume, brilho e animação experimental.

### Validação necessária antes de sair de Draft

- [ ] CI Flutter: `flutter pub get --enforce-lockfile`, `flutter analyze`, formatação e testes (a última execução encontrou timeouts em `pumpAndSettle` devido à animação indeterminada de progresso; os testes foram ajustados para avançar o relógio de forma determinística e aguardam nova execução).
- [ ] Build Android debug.
- [ ] Build Web.
- [ ] Testar EPUB 2 e EPUB 3 com fontes embutidas, imagens, SVG, tabelas, links, notas de rodapé, CSS do editor e livros RTL.
- [ ] Testar retomada CFI, busca, sumário, destaques, rolagem, TTS, volume, brilho e mudança de tema em Android e Web.
- [ ] Confirmar acessibilidade e lifecycle de orientação/régua.


## 15. Organização de anotações e vozes TTS — atualização 08/12/2026

- [x] O painel de anotações agora permite pesquisar pelo texto selecionado e pela nota associada.
- [x] Filtros por Todas, Destaques e Sublinhados.
- [x] Ordenação por mais recentes, mais antigas e ordem alfabética. Novas anotações recebem timestamp; anotações antigas sem data permanecem compatíveis e são ordenadas abaixo das datadas quando a ordenação é cronológica.
- [x] Seleção de voz TTS a partir das vozes que o mecanismo do próprio dispositivo disponibiliza. Nome e locale da voz escolhida são persistidos por livro e reaplicados ao iniciar a leitura em voz alta.
- [x] Testes de modelo para persistência de voz e widget tests para busca/filtros.
- [ ] Deep links para abrir um livro diretamente em um CFI: requer resolver a disponibilidade do arquivo EPUB local no dispositivo de destino e definir um contrato de compartilhamento seguro. Não há link funcional nesta entrega.
- [ ] Destaque de palavra falada dentro do DOM do EPUB: continua bloqueado pela ausência de mapeamento confiável de offsets TTS para CFI na API pública da engine.


## 16. Robustez de preferências — atualização 08/12/2026

- [x] Decodificação tolerante a tipos inesperados em preferências persistidas: valores numéricos, booleanos e strings inválidos usam defaults seguros em vez de provocar falha de carregamento.
- [x] Registros de temas personalizados com campos básicos inválidos são recuperados com valores padrão.
- [x] O modelo permite limpar explicitamente a voz TTS selecionada (clearTtsVoice) sem confundir a operação com ausência de atualização.
- [x] Testes unitários adicionados para preferências com tipos incorretos, temas personalizados malformados e limpeza da voz TTS.
- [ ] Executar os novos testes e a suíte completa no runner Flutter. As tentativas recentes do GitHub Actions encerraram todos os jobs antes de iniciar qualquer etapa (runner_id 0, zero steps); portanto, ainda não há resultado de execução para esta atualização.

## 17. Auditoria e correções de conclusão — 08/12/2026

### Correções entregues nesta revisão
- [x] Removida uma duplicação de implementação da página do leitor que deixava duas declarações de `EpubReaderPage` no mesmo arquivo.
- [x] Callback `onFootnoteTapped` conectado à engine; Android/iOS mostram painel de nota e Web usa aviso textual não bloqueante, pois overlays Flutter sobre o iframe podem não receber interação.
- [x] Ações de seleção na Web migradas para a AppBar (destaque colorido, sublinhado e cópia), fora da camada do iframe; seleção é limpa pelo callback de deselection.
- [x] Régua agora aplica cor, opacidade e altura persistidas, com controles de configuração para as quatro cores suportadas.
- [x] Temas personalizados impedem nomes duplicados (ignorando diferenças de caixa/espaços) e pedem confirmação antes de excluir.
- [x] Controles de volume, brilho, régua e animação nativa são exibidos/ativados somente no Android; iOS e Web não recebem controles que dependem do MethodChannel Android.
- [x] Brilho do app possui estado explícito `screenBrightnessEnabled`: a escolha é reaplicada ao reabrir o leitor e restaurada ao fechar ou redefinir as configurações.
- [x] Localizações geradas pela engine são armazenadas por livro e passadas em `initialLocations` na próxima abertura, reduzindo a espera para o progresso ficar disponível.
- [x] TTS da página atual agora permite pausar, continuar do cursor reportado pelo motor e parar; a retomada Android respeita o mecanismo de offset do plugin, enquanto iOS/Web usam o offset informado pelo callback.
- [x] Estado de reprodução permanece ativo entre blocos de fala; a conclusão de um bloco intermediário não oculta os controles de pausa/retomada.
- [x] Teste de modelo para persistência do estado de brilho adicionado.

### Limitações técnicas que permanecem
- **TTS no conteúdo:** a palavra falada é exibida no indicador externo. O plugin TTS informa offsets no texto extraído, mas a engine não expõe um mapeamento estável desses offsets para CFI/DOM; não aplicar uma marcação dentro do EPUB por aproximação, pois destacaria ocorrências incorretas.
- **Deep links CFI:** o arquivo EPUB é local e não é transferido com o link. Um deep link só pode abrir o trecho se o livro correspondente já existir no dispositivo de destino. Ainda falta definir um domínio/URI de aplicação e o fluxo de resolução/ausência do arquivo; não anunciar link universal funcional.
- **Teclas de volume:** captura física implementada apenas no Android. iOS não oferece API pública equivalente para interceptar teclas de volume; no Web, teclas multimídia variam por navegador/dispositivo e não são uma fonte confiável de paginação.
- **Brilho físico:** controle de brilho implementado apenas para a janela Android. iOS/Web não oferecem, nesta arquitetura, API pública de brilho global/da janela que permita o mesmo comportamento.
- **Fixed-layout e corpus EPUB:** não declarar compatibilidade completa sem validar EPUB 2/3 reflowable e fixed-layout, CSS, SVG, imagens, tabelas, RTL e footnotes em dispositivos/navegadores reais.
- **Rolagem contínua:** disponível pela engine, mas a navegação por capítulo possui limitação conhecida. O painel informa a ressalva; manter validação real antes de prometer navegação precisa neste modo.

### Validação
- [x] Inspeção estática da branch: uma declaração de `EpubReaderPage`, callbacks de footnote/deselection, persistência de localizações e gates por plataforma presentes.
- [x] Teste unitário de serialização do estado de brilho adicionado.
- [ ] `dart format`, `flutter analyze`, testes EPUB, suíte Flutter e builds Android/Web no runner.
- [ ] Testes de integração com EPUBs reais em Android e navegador Web.

As tentativas recentes do GitHub Actions nesta PR encerraram os jobs com `runner_id: 0` e zero etapas; isso indica que os runners não chegaram a executar os comandos. Não considerar as validações Flutter aprovadas até haver execução real.

## 18. Painel de estatísticas locais — atualização 08/12/2026

### Implementado
- [x] A biblioteca EPUB oferece acesso ao painel **Estatísticas**.
- [x] Total de livros importados, concluídos, em andamento e não iniciados.
- [x] Progresso médio da biblioteca, calculado a partir dos percentuais persistidos por livro.
- [x] Total de destaques/sublinhados e marcadores salvos.
- [x] Estado vazio para biblioteca sem livros.
- [x] Indicador de progresso com rótulo semântico para leitores de tela.
- [x] Modelo de domínio isolado da interface e testes unitários para registros malformados, status e agregações.
- [x] Widget tests para o painel e seu estado vazio.

### Limites deliberados
- O painel não inventa tempo de leitura, páginas lidas ou velocidade média. A implementação atual não mantém um histórico confiável de sessões ativas e a engine não fornece uma contagem global de páginas impressas para EPUB reflowable.
- O progresso médio inclui todos os livros importados, inclusive os ainda não iniciados. É uma média da biblioteca, não uma métrica de ritmo individual.
- Os dados são locais e não são enviados para serviços externos.

### Validação pendente
- [ ] Executar `dart format` nos arquivos novos/alterados.
- [ ] Executar `flutter analyze`.
- [ ] Executar os testes `epub_library_statistics_test.dart` e `epub_library_statistics_page_test.dart` no runner Flutter.
- [ ] Executar a suíte EPUB e os builds Android/Web.
- [ ] Validar a navegação do painel em Android e Web.


## 19. Atualização reativa das estatísticas — 09/12/2026

- [x] O painel observa as alterações da Box Hive com `library.watch()` e recalcula os indicadores quando livros, progresso, anotações ou marcadores são gravados/removidos.
- [x] Estado vazio e métricas passam a refletir alterações feitas enquanto o painel está aberto, sem exigir que o usuário saia e entre novamente.
- [x] Widget test adicionado para cobrir a transição de biblioteca vazia para biblioteca com livro importado.
- [ ] Executar format, analyze e testes Flutter no runner. A consulta ao Actions para o SHA mais recente não retornou execuções associadas; não há validação automatizada aprovada.

## Sincronização de posição, consulta e exportação

Entre aparelhos, entre na mesma conta e importe o mesmo arquivo EPUB.
O aplicativo identifica o arquivo pelo SHA-256 e sincroniza a posição
(CFI e progresso) ao abrir o livro e depois de mudar de trecho. Se o
aparelho estiver sem conexão, o leitor usa a posição local e tenta
sincronizá-la na próxima abertura. Em caso de conflito, prevalece a
posição com a data e hora mais recente. O EPUB e suas anotações ficam
no dispositivo.

Para habilitar a sincronização no Supabase, aplique a migração
`20261209002400_epub_reading_positions.sql` no ambiente de teste.
A tabela usa RLS para isolar as contas, e os registros são removidos
quando a conta é excluída.

Ao selecionar texto no leitor, abra **Ações do trecho selecionado**.
**Consultar no Dicio** abre a busca de uma palavra em português.
**Traduzir no Google Tradutor** abre o trecho com destino em português.
O texto é enviado ao serviço indicado ao selecionar a ação.

Em **Ferramentas do livro → Exportar notas e destaques (.md)**, o
aplicativo gera um arquivo Markdown com o título, os destaques,
os sublinhados e as notas do livro.
