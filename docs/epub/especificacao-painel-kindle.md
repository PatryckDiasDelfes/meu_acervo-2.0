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
