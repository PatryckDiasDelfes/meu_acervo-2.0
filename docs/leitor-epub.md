# Especificação de implementação — Leitor EPUB

**Projeto:** Meu Acervo 2.0  
**Escopo:** página de Leitura e seus componentes/serviços diretamente necessários  
**Cliente:** Flutter (Android e Web; preservar compatibilidade com as demais plataformas já configuradas)  
**Status:** instrução de produto e engenharia para implementação pelo Codex

---

## 0. Instrução principal ao Codex

Implemente uma experiência completa de biblioteca e leitura de arquivos **EPUB dentro da página de Leitura já existente no Meu Acervo**. Isto é uma funcionalidade de uma página do aplicativo, não um aplicativo independente, não um novo produto e não uma reformulação geral do Meu Acervo.

O objetivo principal é permitir que a pessoa importe um arquivo EPUB para o aplicativo, encontre-o em sua biblioteca digital, abra-o em um leitor imersivo, leia com conforto, retome exatamente de onde parou e acompanhe seu progresso e histórico.

Antes de alterar código:

1. Leia `AGENTS.md` e a Especificação Mestra.
2. Inspecione a implementação atual da página de leitura, rota, controllers, repositories, entidades, tema, componentes compartilhados, autenticação, API e persistência.
3. Identifique o que já existe e o que pode ser reutilizado. Não duplique funcionalidades.
4. Apresente um diagnóstico curto, arquivos que pretende alterar/criar, dependências propostas e plano por etapas.
5. Não faça mudanças em outras áreas do aplicativo sem necessidade direta. Não altere decisões de produto ou arquitetura já aprovadas.

Após a aprovação do plano, implemente a funcionalidade real. Não entregue somente protótipo, layout estático, dados mockados ou botões sem ação.

### Regras de preservação

- A página de Leitura atual já possui acompanhamento de obras/capítulos, marcação não linear, registro manual de páginas e Paginômetro. Preserve essas funcionalidades e seus contratos.
- O leitor EPUB complementa a experiência de leitura existente; não deve apagar, substituir ou quebrar o acompanhamento de leitura por capítulos.
- Reutilize a estrutura existente de Provider/ChangeNotifier, GoRouter, Clean Architecture, tema, componentes e tratamento de falhas.
- Não crie uma segunda navegação principal, novo shell, novo app ou frontend separado.
- Não implemente Next.js.
- Não coloque regra de negócio, leitura de arquivos ou acesso à API diretamente em widgets.
- Não altere migrações já aplicadas. Toda alteração de banco deve ser aditiva, versionada e compatível com os dados existentes.
- Não use credenciais privilegiadas no cliente.
- Não considere uma funcionalidade concluída sem testes reais e resultados registrados.

---

## 1. Resultado esperado e fluxo central

O fluxo principal deve ser simples:

1. A pessoa abre **Leitura** na navegação existente.
2. Encontra a biblioteca EPUB e o livro em leitura no topo, quando existir.
3. Toca em **Importar EPUB** e seleciona um arquivo `.epub`.
4. O aplicativo valida o arquivo, extrai metadados, capa e sumário, registra o livro e o disponibiliza na biblioteca.
5. A pessoa toca no livro ou em **Ler agora**.
6. O leitor abre em modo imersivo, com o conteúdo ocupando praticamente toda a tela.
7. Um toque na área de leitura revela os controles; outro toque na área apropriada ou ação de fechar os controles os oculta.
8. O progresso e a posição são salvos automaticamente.
9. Ao sair e retornar, a leitura reabre no ponto exato salvo.
10. A biblioteca, o card de leitura e o histórico refletem o progresso atualizado.

O fluxo deve funcionar com arquivos reais, inclusive livros grandes, EPUBs com imagens, sumário, capítulos e metadados incompletos.

---

## 2. Direção visual obrigatória

A interface deve seguir exatamente a direção visual definida para esta funcionalidade durante o planejamento do Meu Acervo. Não inventar outra identidade, não usar visual genérico de leitor de PDF e não transformar a biblioteca em um painel administrativo.

### 2.1 Paleta

Usar os tokens já existentes em `apps/client/lib/core/theme/app_colors.dart` e `app_theme.dart`. As cores de referência são:

| Uso | Cor |
|---|---|
| Verde principal | `#8FAD15` |
| Azul secundário | `#001489` |
| Fundo claro marfim/off-white | usar o token `AppColors.ivory` existente |
| Texto principal | token de texto/contraste do tema atual |
| Superfícies e cards | tokens de painel/controle do tema atual |
| Tema escuro | tokens escuros já definidos no tema |

Não espalhar códigos hexadecimais pela implementação. Se for necessário ajustar um token para corrigir contraste ou representar corretamente o marfim/off-white aprovado, centralize a alteração em `AppColors` e valide seu impacto nas outras telas. Não introduza uma paleta paralela.

O verde é a cor de ação primária e progresso. O azul é uma cor secundária para navegação, links, detalhes e ações complementares. O marfim/off-white é a base visual da biblioteca. Evite usar verde e azul simultaneamente em todos os elementos; preserve hierarquia e respiro.

### 2.2 Tipografia

- **Space Grotesk:** títulos, nomes de seções, títulos de cards e destaques.
- **Inter:** textos corridos, metadados, botões, filtros, indicadores e controles.
- Reutilizar as fontes já configuradas no Flutter.
- Hierarquia clara: título da página, título da seção, título do livro, metadados e texto auxiliar.
- Não reduzir excessivamente o tamanho de texto para caber em cards.

### 2.3 Linguagem visual

- Estética editorial, literária, colecionável e geek, com personalidade própria.
- Cards com cantos arredondados, seguindo o raio e o padrão dos componentes atuais.
- Superfícies limpas, profundidade discreta e sombras muito moderadas.
- Capas dos livros são elementos visuais centrais; manter proporção original e não distorcer.
- Ícones consistentes com o conjunto já utilizado no projeto.
- Espaçamento generoso e alinhamento consistente.
- Estados vazios devem ser bonitos e convidativos, mas não ocupar espaço exagerado.
- Não usar gradientes chamativos, glassmorphism, excesso de bordas, excesso de chips ou decoração que concorra com as capas.
- Não copiar a interface de Kindle, Apple Books ou outro produto. A referência Kindle é somente para o comportamento imersivo do leitor.

### 2.4 Layout responsivo

**Android/mobile**
- Priorizar uma coluna e navegação confortável por toque.
- Grade de capas com 2 colunas como padrão.
- Áreas clicáveis com tamanho confortável.
- Ações secundárias em menus ou bottom sheets, sem poluir cada capa.
- Respeitar safe areas, teclado, orientação e ciclo de vida do app.

**Web/desktop**
- Não esticar a interface mobile.
- Usar largura disponível com limite de conteúdo e grade de 3 ou 4 colunas conforme espaço.
- Manter alinhamento editorial, hierarquia e leitura confortável.
- Suportar mouse, teclado, foco visível e atalhos documentados.
- O leitor deve ter largura de texto limitada, centralizada, e não linhas enormes ocupando o monitor inteiro.

**Tablet**
- Composição intermediária, com mais colunas e largura de leitura confortável.

---

## 3. Estrutura da página de Leitura

A página de biblioteca EPUB é uma página interna do app e deve respeitar o shell, a navegação e o padrão de cabeçalho já existentes. Não criar uma nova barra inferior.

Ordem sugerida dos blocos:

1. Cabeçalho da página.
2. Card **Continuar lendo**, se houver livro ativo.
3. Paginômetro/resumo de leitura digital.
4. Ação principal **Importar EPUB**.
5. Título e ferramentas da seção **Minha biblioteca**.
6. Pesquisa, filtros, ordenação e alternância grade/lista.
7. Biblioteca de arquivos importados.
8. Acesso ao histórico e às opções de gerenciamento.

O layout deve continuar claro e funcional em telas pequenas. Não colocar todos os controles em uma única linha que provoque overflow.

### 3.1 Cabeçalho

- Título: **Leitura**.
- Texto auxiliar curto, se necessário: biblioteca e progresso de leitura.
- Ação de importação visível e fácil de encontrar.
- Não repetir o cabeçalho global do aplicativo se o shell já o fornece.

### 3.2 Card de destaque — Continuar lendo

Quando existir um livro em andamento, mostrar um card de destaque acima da biblioteca:

- Capa em tamanho suficiente para reconhecimento.
- Título completo com no máximo as linhas necessárias; truncar com elegância quando inevitável.
- Autor, quando disponível.
- Status de leitura.
- Percentual concluído.
- Barra de progresso.
- Última leitura, em linguagem natural.
- Botão principal **Continuar lendo**.
- Ação secundária discreta para abrir detalhes/gerenciar.

O botão deve abrir o leitor no último localizador persistido, e não no início do livro.

Se houver vários livros em andamento:
- Definir um livro principal com base na última sessão ativa, sem apagar o progresso dos demais.
- Permitir encontrar os outros na biblioteca.
- Não trocar o livro principal aleatoriamente.

Se não houver leitura ativa:
- Mostrar um estado vazio compacto, com convite para importar o primeiro EPUB.
- A ação deve abrir o seletor de arquivo real.

### 3.3 Paginômetro digital

Exibir um resumo visual com:
- Percentual de conclusão do livro atual.
- Páginas equivalentes estimadas lidas.
- Total estimado de páginas equivalentes, quando calculável.
- Tempo efetivo de leitura.
- Barra de progresso.

**Importante:** EPUB é um formato refluível. O número de páginas muda conforme tamanho de fonte, largura, margens e dispositivo. Não afirmar que a contagem é equivalente a páginas físicas ou páginas impressas.

O indicador de progresso oficial deve vir de uma posição estrutural estável do EPUB (por exemplo, CFI ou mecanismo equivalente fornecido pela engine), normalizada para percentual. Páginas equivalentes são estimativas auxiliares e devem ser rotuladas como estimadas. Nunca usar o número da página visual atual como única fonte de progresso persistente.

Integrar com o Paginômetro já existente sem duplicar totais ou somar a mesma sessão duas vezes. Manter clara a distinção entre:
- progresso digital por posição EPUB;
- páginas equivalentes estimadas;
- páginas físicas/manuais já registradas no sistema atual.

---

## 4. Biblioteca EPUB

### 4.1 Cartão de livro na grade

Cada item deve mostrar:
- Capa extraída do próprio EPUB.
- Título.
- Autor, se disponível.
- Indicador discreto de progresso ou status.
- Acesso à leitura ao tocar no card.

A capa deve manter a proporção original. Se não existir imagem de capa, utilizar placeholder editorial próprio do Meu Acervo, com ícone/elemento literário e cores da identidade visual. Não buscar ou inventar outra capa silenciosamente.

Ações de gerenciamento devem ficar em menu contextual, evitando poluir cada card.

### 4.2 Modo lista

Cada linha deve conter:
- Miniatura da capa.
- Título e autor.
- Status.
- Progresso percentual.
- Última leitura ou data de importação, conforme contexto.
- Menu de ações.

### 4.3 Alternância de visualização

- Alternar entre grade e lista.
- Persistir a preferência localmente.
- Preservar pesquisa, filtro e ordenação ao alternar.
- Não recarregar ou perder o estado desnecessariamente.

### 4.4 Status

Usar estados consistentes:
- **Não iniciado**
- **Lendo**
- **Concluído**
- **Abandonado**

O status deve derivar do estado de leitura ou de uma ação explícita, não de inferências frágeis. A pessoa pode alterar o status manualmente, respeitando as regras de progresso.

### 4.5 Pesquisa, filtros e ordenação

Pesquisa dinâmica por título e autor, com debounce adequado. Não executar uma chamada de rede por tecla sem necessidade.

Filtros:
- Todos
- Não iniciados
- Lendo
- Concluídos
- Abandonados

Ordenação:
- Última leitura
- Data de importação
- Título
- Autor
- Maior progresso
- Menor progresso

Requisitos:
- Pesquisa, filtros e ordenação devem funcionar em grade e lista.
- Exibir estado sem resultados com opção de limpar filtros.
- Persistir preferências úteis.
- Não alterar progresso ao filtrar/ordenar.
- Tratar títulos/autores ausentes sem quebrar a ordenação.

---

## 5. Importação de EPUB

### 5.1 Seletor e validação

O botão **Importar EPUB** deve abrir o seletor de arquivos compatível com cada plataforma.

- Aceitar somente arquivos EPUB.
- Não confiar somente na extensão.
- Validar assinatura/estrutura ZIP e presença dos arquivos estruturais obrigatórios do EPUB, incluindo `mimetype` e `META-INF/container.xml`.
- Validar a estrutura OPF indicada pelo container.
- Tratar arquivo vazio, corrompido, inválido, protegido/criptografado quando não suportado, muito grande ou incompleto.
- Definir limites técnicos de tamanho de forma explícita e justificável, sem impor limite arbitrário silencioso.
- Não extrair arquivos indiscriminadamente para diretórios públicos.
- Prevenir path traversal, nomes maliciosos e arquivos ZIP bomb.
- Nunca executar scripts ou conteúdo ativo do EPUB.
- Sanitizar HTML e recursos antes de renderizar, de acordo com as capacidades da engine escolhida.

### 5.2 Extração de metadados

Extrair, quando disponíveis:
- Título.
- Autor(es).
- Editora.
- Idioma.
- ISBN/identificadores.
- Descrição.
- Data de publicação.
- Direitos/créditos, quando presentes.
- Identificador único do pacote.
- Sumário/estrutura de navegação.
- Imagem de capa.

A ausência de metadados não deve impedir a importação. Usar nome do arquivo como fallback de título e permitir correção manual dos metadados essenciais, sem sobrescrever informações válidas do arquivo sem consentimento.

### 5.3 Capa

- Resolver a capa conforme o padrão EPUB 2/EPUB 3.
- Armazenar uma cópia derivada para miniaturas, quando necessário.
- Preservar o arquivo original.
- Gerar thumbnail adequada para grade/lista.
- Tratar capas ausentes, inválidas ou com formato não suportado.
- Evitar decodificar a imagem em resolução máxima repetidamente na lista.

### 5.4 Duplicidade

Calcular hash criptográfico do arquivo (por exemplo SHA-256) para identificar duplicidade binária.

- Mesmo hash: informar que o arquivo já está importado e oferecer abrir o existente.
- Mesmo título/autor com hash diferente: não bloquear automaticamente; podem ser edições ou arquivos corrigidos diferentes.
- Permitir decisão do usuário quando houver provável duplicidade.
- Não sobrescrever o arquivo existente silenciosamente.

### 5.5 Experiência de importação

Mostrar progresso de importação por etapas, quando possível:
1. Selecionando.
2. Validando.
3. Lendo metadados.
4. Extraindo capa e sumário.
5. Salvando arquivo e registro.
6. Concluído.

A interface deve permitir cancelar antes da confirmação final e limpar arquivos temporários em caso de cancelamento/falha.

Após sucesso, mostrar confirmação com capa, título e ações **Ler agora** e **Ver na biblioteca**.

### 5.6 Erros

Mensagens úteis e específicas para:
- Arquivo não é EPUB.
- Arquivo corrompido.
- Estrutura EPUB não suportada.
- Arquivo protegido/DRM não suportado.
- Arquivo muito grande.
- Falha ao extrair metadados/capa.
- Duplicidade.
- Falha de armazenamento.
- Falha de permissão.
- Importação interrompida.

Não mostrar stack trace ao usuário. Registrar detalhes técnicos em logs seguros, sem conteúdo sensível.

---

## 6. Leitor imersivo — experiência principal

Esta é a decisão visual e comportamental mais importante: o leitor deve abrir diretamente em **modo imersivo, em tela quase inteira, semelhante ao comportamento de leitura do Kindle**.

### 6.1 Tela de leitura

- O conteúdo do livro é o protagonista.
- Ocultar AppBar, bottom navigation, menus e controles enquanto a pessoa lê.
- Usar a área útil da tela inteira, respeitando safe areas e recortes do dispositivo.
- Não exibir cards, banners, métricas ou elementos da biblioteca dentro do texto.
- Não manter a identidade verde/azul como fundo do texto; a identidade do app aparece nos controles, não atrapalha a leitura.
- O conteúdo deve ser centralizado e ter largura confortável.
- Renderizar corretamente capítulos, títulos, parágrafos, citações, listas, tabelas simples, imagens, links internos, notas e quebras de seção suportadas pelo EPUB.

### 6.2 Revelar e ocultar controles

- Um toque na área de leitura alterna a visibilidade dos controles.
- Quando ocultos, os controles não devem ocupar espaço nem deslocar o texto.
- Quando visíveis, apresentar uma camada superior e inferior discreta, com fundo/transparência suficiente para legibilidade.
- Deve existir uma ação clara para ocultar controles novamente.
- Toques em links, imagens, seleção de texto e elementos interativos não podem ser confundidos indiscriminadamente com toque para abrir/fechar controles.
- No desktop, oferecer comportamento equivalente por clique e atalhos de teclado.

### 6.3 Barra superior

Quando visível:
- Voltar/fechar leitor.
- Título do livro (compacto).
- Acesso ao sumário.
- Acesso a marcadores/anotações, quando implementados.
- Menu de opções de leitura.

Não mostrar todos os metadados do livro na barra.

### 6.4 Barra inferior

Quando visível:
- Progresso/slider de navegação.
- Percentual concluído.
- Capítulo atual ou título da seção.
- Indicador de posição.
- Acesso rápido ao sumário, se o espaço permitir.

O slider deve permitir navegação controlada sem gravar dezenas de sessões ou posições intermediárias incorretas. Persistir a nova posição após a navegação.

### 6.5 Navegação

- Avançar e retroceder por página/seção conforme a engine.
- Navegar entre capítulos.
- Abrir sumário e saltar para um capítulo.
- Suportar links internos e referências de navegação do EPUB.
- Preservar histórico de navegação quando a engine permitir.
- Tratar capítulos vazios e âncoras inválidas sem travar.
- Voltar ao livro sem perder a posição.

No Android, respeitar o botão/gesto de voltar: primeiro fechar diálogos/painéis abertos, depois sair do leitor e retornar à página de biblioteca. Não fechar o aplicativo inesperadamente.

### 6.6 Sumário e capítulos

O painel de sumário deve:
- Listar a hierarquia de capítulos/seções fornecida pelo EPUB.
- Preservar níveis de indentação.
- Destacar o capítulo atual.
- Permitir tocar em um item para navegar.
- Fechar o painel após a seleção.
- Exibir estado vazio quando o EPUB não fornecer sumário.

Não inventar capítulos a partir de títulos visuais se a estrutura de navegação não estiver disponível.

### 6.7 Temas de leitura

Oferecer três temas independentes do tema geral do aplicativo:

**Claro**
- Fundo off-white/marfim.
- Texto escuro de alto contraste.
- Aparência de página editorial limpa.

**Escuro**
- Fundo escuro confortável, sem preto absoluto obrigatório.
- Texto claro, sem branco excessivamente brilhante.
- Contraste adequado.

**Sépia**
- Fundo amarelado suave.
- Texto marrom escuro.
- Aparência de papel de livro.

A mudança de tema deve atualizar o conteúdo sem reiniciar o livro nem perder posição.

### 6.8 Personalização

Permitir configurar:
- Família tipográfica (opções realmente suportadas pela engine).
- Tamanho da fonte.
- Espaçamento entre linhas.
- Espaçamento entre parágrafos.
- Margens.
- Largura máxima do texto.
- Alinhamento (esquerda e justificado, quando suportado).
- Brilho, somente se houver suporte confiável na plataforma e sem alterar o brilho do sistema de forma inesperada.

Usar controles simples e feedback imediato. Oferecer restauração do padrão. Salvar preferências por usuário/dispositivo conforme arquitetura existente.

Não forçar estilos de fonte ou cores do Meu Acervo sobre o corpo do EPUB se isso quebrar a formatação editorial. A pessoa deve poder escolher preservar o estilo original quando a engine suportar essa opção.

### 6.9 Seleção, marcadores e anotações

Preparar a arquitetura para:
- Criar marcador no ponto atual.
- Listar e remover marcadores.
- Selecionar trecho.
- Criar anotação associada a trecho/localizador.

Não simular funcionalidade. Se a engine escolhida não suportar seleção/anotação de forma consistente em Mobile e Web, documentar a limitação e não apresentar controle falso. Marcadores básicos devem ser priorizados se forem suportados.

### 6.10 Estados do leitor

Implementar:
- Abrindo livro.
- Carregando capítulo.
- Leitura normal.
- Salvando progresso.
- Erro ao abrir arquivo.
- Arquivo ausente ou corrompido.
- Recurso EPUB não suportado.
- Falha ao recuperar posição.
- Falha ao persistir posição.

Em caso de erro, preservar o último progresso válido e oferecer tentar novamente ou voltar à biblioteca.

---

## 7. Progresso e retomada

### 7.1 Fonte de verdade

Usar localizador estrutural persistente do EPUB (CFI ou equivalente estável da engine), associado ao identificador do livro e ao recurso/arquivo atual.

Armazenar, quando disponível:
- Localizador de posição.
- Identificador/href do capítulo ou recurso.
- Percentual normalizado.
- Data/hora da última atualização.
- Versão/hash do arquivo ao qual a posição pertence.

Não depender apenas de:
- índice de página visual;
- percentual calculado por número de páginas da tela;
- índice de capítulo sem posição interna;
- posição de scroll transitória.

### 7.2 Salvamento automático

- Salvar após mudança significativa de posição, com debounce/throttle.
- Salvar ao trocar de capítulo.
- Salvar ao sair do leitor.
- Salvar ao pausar/suspender o app.
- Salvar antes de encerrar uma sessão, quando possível.
- Não bloquear a navegação aguardando rede.
- Persistir localmente primeiro e sincronizar depois, conforme arquitetura disponível.
- Não gravar a cada pixel/scroll event.

### 7.3 Retomada

Ao abrir:
1. Resolver o arquivo correto.
2. Inicializar a engine.
3. Validar se a posição salva pertence à mesma versão/hash do EPUB.
4. Restaurar a posição.
5. Se não for possível, abrir no início com aviso discreto e preservar os dados anteriores para diagnóstico/recuperação.

A retomada deve ser testada após:
- Fechar e reabrir o leitor.
- Sair do app e abrir novamente.
- Reiniciar o dispositivo.
- Perder conexão.
- Atualizar o arquivo, caso o fluxo permita substituição.

### 7.4 Conclusão

Definir um limiar de conclusão baseado no percentual estrutural, mas permitir marcar manualmente como concluído. Ao concluir:
- Atualizar status.
- Registrar data de conclusão.
- Atualizar card, biblioteca e histórico.
- Não apagar posição nem sessões anteriores.
- Permitir reabrir/reler sem destruir a conclusão histórica.

---

## 8. Histórico e sessões de leitura

Registrar sessões reais de leitura, sem duplicação.

Cada sessão deve conter, conforme possível:
- ID único.
- Usuário.
- Livro/arquivo.
- Início e fim.
- Duração efetiva.
- Localizador inicial e final.
- Percentual inicial e final.
- Páginas equivalentes estimadas percorridas.
- Plataforma/dispositivo apenas se já houver padrão e justificativa de privacidade.

### 8.1 Contagem de tempo efetivo

- Iniciar sessão quando o livro estiver aberto e houver atividade de leitura.
- Pausar ao enviar o app para segundo plano, bloquear a tela, perder foco ou ficar inativo além de um intervalo configurado.
- Retomar contagem quando a pessoa voltar e interagir.
- Não contabilizar o tempo em segundo plano.
- Não contar tempo parado indefinidamente com o livro aberto.
- Evitar sessões duplicadas por múltiplos callbacks de lifecycle.
- Consolidar sessão curta ou interrompida com idempotência.

O intervalo de inatividade deve ser configurável por constante documentada e coberto por testes; não espalhar números mágicos.

### 8.2 Tela/área de histórico

Disponibilizar acesso ao histórico a partir da página de Leitura, sem criar uma seção principal nova.

Mostrar:
- Tempo total de leitura.
- Quantidade de sessões.
- Evolução diária e semanal.
- Última sessão.
- Progresso por livro.
- Lista cronológica de sessões, quando aplicável.

Filtros por período podem ser adicionados se não complicarem a primeira entrega.

Não usar gráficos decorativos sem dados reais. Estados vazios e falhas de carregamento devem ser tratados.

### 8.3 Integração com o Paginômetro existente

- Reutilizar o serviço/repository atual de leitura e o widget `PageMeter` quando apropriado.
- Não duplicar contagem manual de páginas.
- Não somar a mesma sessão duas vezes.
- Distinguir páginas equivalentes estimadas de páginas físicas/manualizadas.
- Se a regra atual do Paginômetro não comportar a estimativa EPUB sem distorcer dados, manter indicadores separados até uma decisão de produto.
- Preservar recursos Premium existentes e suas verificações.

---

## 9. Integração com o catálogo do Meu Acervo

Respeitar a separação já definida entre **Obra → Edição → Exemplar**.

- Um EPUB pode ser associado a uma obra já cadastrada.
- Um arquivo EPUB representa uma cópia/arquivo digital associado a uma edição, quando a correspondência for conhecida.
- Não criar automaticamente uma nova obra global para todo arquivo importado.
- Não confundir arquivo digital com exemplar físico.
- O progresso digital deve ser individual e não sobrescrever o progresso manual de capítulos ou de outro formato.
- A mesma obra pode ter edição física e edição digital.
- Se houver correspondência inequívoca por ISBN/identificador, sugerir vínculo.
- Se houver mais de uma correspondência ou metadados conflitantes, pedir confirmação.
- Se não houver correspondência, permitir manter o EPUB na biblioteca digital local sem cadastro global.
- Permitir editar o vínculo posteriormente.
- Não publicar metadados extraídos no catálogo global sem fluxo de moderação/aprovação já definido.

Exemplo: uma edição física de uma obra pode estar registrada no acervo e o EPUB pode ser vinculado à mesma obra/edição digital. A existência do arquivo digital não deve criar ou remover o exemplar físico.

---

## 10. Arquivos, armazenamento e offline

### 10.1 Separação de dados

Não armazenar bytes do EPUB diretamente em colunas PostgreSQL.

Separar:
- Arquivo original EPUB.
- Metadados extraídos.
- Capa/thumbnail derivada.
- Posição e progresso.
- Preferências do leitor.
- Sessões/histórico.

O banco guarda identificadores, metadados, referências, hash, estado e progresso. O binário fica em armazenamento de arquivos apropriado.

### 10.2 Estratégia de armazenamento

Inspecionar a infraestrutura existente antes de escolher a implementação. Respeitar o uso de Supabase Storage para arquivos remotos, autenticação e políticas privadas já adotadas.

A experiência deve priorizar:
- Arquivo local para leitura offline.
- Persistência local confiável.
- Sincronização remota quando autenticado e suportado.
- Arquivo privado, sem URL pública permanente.
- Upload/download retomável ou com tratamento de falha para arquivos grandes.
- Integridade verificada por hash.

Não assumir que a API atual aceita upload de EPUB. Verificar os contratos e implementar endpoint/fluxo apenas se necessário, com validação de autorização e tamanho.

### 10.3 Regras Premium existentes

Respeitar a política de armazenamento/sincronização definida no produto. Não inventar novas cotas, retenções ou cobrança. Se o estado atual do repositório não contiver a regra necessária, documentar como pendência e não bloquear a leitura local por ausência de plano pago.

### 10.4 Offline e sincronização

- Importação e leitura local devem funcionar sem conexão após o arquivo estar disponível no dispositivo.
- Progresso deve ser salvo localmente primeiro.
- Sincronização deve ser idempotente.
- Resolver conflitos sem sobrescrever silenciosamente a posição mais recente.
- Preservar sessões locais em caso de falha de rede.
- Exibir estado de sincronização quando isso for relevante.
- Não exigir login para uma operação local se a regra geral de acesso do produto permitir uso sem conta; respeitar a política de autenticação atual para sincronização e recursos protegidos.

---

## 11. Arquitetura interna sugerida

Adaptar os nomes e pastas ao padrão real do projeto; não criar camadas só para seguir uma lista. A implementação deve separar apresentação, domínio e dados.

Possíveis responsabilidades:

- `EpubLibraryController`: estado da biblioteca, filtros, ordenação e livro em destaque.
- `EpubImportController`: fluxo de seleção, validação e importação.
- `EpubImportService`: validação do pacote, hash e orquestração.
- `EpubMetadataService`: leitura de OPF, metadados, sumário e capa.
- `EpubReaderController`: ciclo de vida da engine, navegação e controles imersivos.
- `EpubProgressService`: localizador, percentual, retomada e persistência.
- `ReadingSessionController/Service`: sessões, tempo efetivo e histórico.
- `ReaderPreferencesController/Repository`: tema, tipografia e preferências.
- `EpubRepository`: contrato de domínio para livros e arquivos digitais.
- `EpubLocalDataSource`: armazenamento local.
- `EpubRemoteDataSource`: sincronização/API/Storage, conforme contratos reais.

Não é obrigatório criar uma classe para cada nome acima. É obrigatório manter responsabilidades coesas, testáveis e sem regra de negócio nos widgets.

### 11.1 Estrutura de pastas possível

Ajustar ao padrão encontrado em `features/reading`, que já contém `data`, `domain` e `presentation`.

Exemplo orientativo:

```text
features/reading/
  data/
    datasources/
    models/
    repositories/
    services/
  domain/
    entities/
    repositories/
    usecases/
  presentation/
    controllers/
    pages/
    widgets/
```

O leitor EPUB pertence ao domínio de leitura existente. Não criar uma feature paralela sem justificativa.

### 11.2 Estado e ciclo de vida

- Reutilizar Provider/ChangeNotifier conforme padrão atual.
- Evitar setState para estado de domínio complexo.
- Descartar controllers, streams, subscriptions e recursos da engine corretamente.
- Tratar lifecycle do Flutter.
- Evitar operações concorrentes que corrompam progresso.
- Usar IDs estáveis e operações idempotentes.
- Expor estados explícitos: initial, loading, ready, importing, saving, syncing, error, empty.

---

## 12. Escolha da engine/biblioteca EPUB

Não escolher uma dependência apenas porque funciona no Android.

Antes de adicionar pacote:
1. Verificar manutenção, licença, versão, issues e compatibilidade com a versão Dart/Flutter do projeto.
2. Confirmar suporte real a Android e Web.
3. Testar abertura de EPUB 2 e EPUB 3.
4. Verificar CFI/localizador estável e retomada.
5. Verificar sumário, imagens, fontes, CSS, links internos, tabelas, notas e capítulos.
6. Verificar temas, fontes, tamanho, margens e reflow.
7. Verificar seleção/anotações se forem requisito da biblioteca.
8. Verificar performance em arquivos grandes.
9. Verificar segurança e sanitização de conteúdo.
10. Documentar limitações específicas por plataforma.

Não presumir que um plugin nativo Android funcione no Web. Não apresentar um leitor Web baseado em WebView como solução multiplataforma sem provar o comportamento em cada plataforma.

Se nenhuma biblioteca atender todos os requisitos:
- Apresentar comparação objetiva das opções.
- Separar o que é possível em Mobile e Web.
- Propor uma abstração de engine para evitar acoplamento.
- Não esconder limitações.
- Não implementar controles que não tenham comportamento real.
- Solicitar decisão do proprietário se a escolha alterar significativamente escopo, segurança ou experiência.

---

## 13. Gerenciamento dos livros

No menu de ações de cada livro, disponibilizar conforme implementação:
- Abrir/continuar leitura.
- Ver informações do arquivo.
- Editar metadados locais.
- Vincular/desvincular obra ou edição do catálogo.
- Marcar como concluído.
- Marcar como não iniciado.
- Marcar como abandonado.
- Reiniciar progresso, com confirmação.
- Remover da biblioteca.
- Excluir arquivo, com confirmação explícita.

Distinguir claramente:
- **Remover da biblioteca:** remove a associação/registro da biblioteca, sem necessariamente apagar o binário se houver vínculo ou outra referência.
- **Excluir arquivo:** apaga o arquivo armazenado e só pode ocorrer após confirmação e verificação de que não há outra referência necessária.

Reiniciar progresso não deve apagar o histórico de sessões sem uma ação específica e confirmação. Preferir arquivamento/registro de evento a exclusão irreversível.

---

## 14. Acessibilidade, usabilidade e qualidade

- Contraste adequado em todos os temas.
- Escala de texto sem overflow.
- Foco e navegação por teclado na Web.
- Sem depender exclusivamente de cor para indicar status.
- Rótulos acessíveis para ícones e botões.
- Alvos de toque confortáveis.
- Respeitar configurações de movimento reduzido quando aplicável.
- Tratar teclado virtual e seleção de arquivos no Web.
- Mensagens de erro acionáveis e em português brasileiro.
- Não interromper leitura com notificações ou banners desnecessários.
- Preservar posição ao abrir configurações, sumário ou painel de marcadores.

---

## 15. Testes obrigatórios

Criar testes unitários, de widget e de integração adequados. Não basta compilar.

### 15.1 Importação

- EPUB válido com metadados e capa.
- EPUB válido sem capa.
- EPUB com metadados incompletos.
- EPUB inválido/arquivo que não é EPUB.
- ZIP corrompido.
- OPF ausente/inválido.
- Duplicidade por hash.
- Arquivos com mesmo título e hash diferente.
- Cancelamento durante importação.
- Falha de armazenamento e limpeza de temporários.
- Arquivo grande e extração segura.

### 15.2 Biblioteca

- Estado vazio.
- Grade e lista.
- Persistência do modo de visualização.
- Pesquisa por título e autor.
- Filtros e ordenação.
- Nenhum resultado.
- Capa ausente.
- Metadados longos ou ausentes.
- Ações de gerenciamento e confirmações.

### 15.3 Leitor

- Abrir livro válido.
- Renderizar capítulos e imagens.
- Sumário e navegação.
- Mostrar/ocultar controles por toque.
- Temas claro, escuro e sépia.
- Ajustes de fonte e espaçamento.
- Navegação para frente/atrás.
- Voltar ao app.
- Erro de arquivo.
- Arquivo ausente.
- Layout em diferentes larguras.
- Teclado e mouse no Web.

### 15.4 Progresso e histórico

- Salvar e restaurar localizador.
- Retomar após fechar e reabrir.
- Retomar offline.
- Progresso não regredir por gravação fora de ordem.
- Sessão encerrada ao ir para background.
- Inatividade não contabilizada.
- Sessões sem duplicação.
- Tempo efetivo correto.
- Conclusão e reabertura.
- Integração sem duplicar páginas no Paginômetro.

### 15.5 Plataformas

Executar e registrar separadamente:
- `flutter analyze`
- `flutter test`
- Build/teste Android.
- Build/teste Web.

Não declarar Web funcional apenas porque compila. Testar importação, leitura, progresso e navegação no navegador real.

---

## 16. Critérios de aceite

A entrega só pode ser considerada concluída quando:

- [ ] A página está integrada à navegação existente.
- [ ] As funcionalidades anteriores de leitura e Paginômetro continuam funcionando.
- [ ] Importa EPUB real com validação estrutural.
- [ ] Extrai metadados, sumário e capa quando disponíveis.
- [ ] Trata duplicidade e falhas.
- [ ] A biblioteca oferece grade e lista.
- [ ] Pesquisa, filtros e ordenação funcionam.
- [ ] O card Continuar lendo abre na última posição salva.
- [ ] O leitor abre imersivo, sem barras durante a leitura.
- [ ] Um toque revela os controles e é possível ocultá-los novamente.
- [ ] Sumário e navegação entre capítulos funcionam.
- [ ] Temas claro, escuro e sépia funcionam.
- [ ] Personalização de leitura persiste.
- [ ] Progresso estrutural e estimativas estão claramente diferenciados.
- [ ] Posição é salva automaticamente e restaurada.
- [ ] Histórico registra tempo efetivo sem duplicação.
- [ ] Arquivo e progresso persistem após reiniciar o app.
- [ ] Leitura local/offline funciona conforme a plataforma.
- [ ] Integração com catálogo respeita Obra → Edição → Exemplar.
- [ ] Mobile e Web foram testados de verdade.
- [ ] Não existem botões decorativos ou dados fictícios na entrega.
- [ ] Documentação e testes foram atualizados.

---

## 17. Sequência de implementação recomendada

Dividir em entregas pequenas, mantendo o app compilável:

**Etapa 1 — Diagnóstico e decisão técnica**
- Mapear tela, rota, estado, contratos, persistência e tema atuais.
- Avaliar engine EPUB multiplataforma.
- Apresentar plano, dependências e limitações.

**Etapa 2 — Domínio e importação**
- Entidades, repository, armazenamento, validação, hash e extração de metadados/capa.
- Testes de importação.

**Etapa 3 — Biblioteca**
- Card de destaque, grade/lista, pesquisa, filtros, ordenação e gerenciamento.
- Estados vazios/erro/carregamento.

**Etapa 4 — Leitor imersivo**
- Engine, tela imersiva, controles, sumário, navegação e temas.
- Testes Mobile e Web.

**Etapa 5 — Progresso e histórico**
- Localizador persistente, retomada, sessões e integração com Paginômetro.
- Testes de lifecycle, offline e idempotência.

**Etapa 6 — Integração, refinamento e documentação**
- Vínculo com catálogo, acessibilidade, responsividade, segurança e testes finais.
- Atualizar documentação técnica.

Não criar uma implementação visual provisória que depois precise ser descartada. Cada etapa deve se apoiar em contratos e decisões verificadas.

---

## 18. Relatório obrigatório de entrega do Codex

Ao terminar, apresentar:

1. Resumo do que foi implementado.
2. Arquivos criados e modificados.
3. Dependências adicionadas e justificativa.
4. Engine EPUB escolhida e comparação resumida das alternativas relevantes.
5. Como o arquivo é armazenado localmente e remotamente.
6. Como a posição é persistida e restaurada.
7. Como sessões e tempo efetivo são calculados.
8. Como a solução integra com a leitura e Paginômetro existentes.
9. Testes executados, comandos e resultados reais.
10. Limitações conhecidas por plataforma.
11. Pendências que exigem decisão humana.

Não afirmar que algo funciona se não foi executado/testado. Não ocultar testes falhos. Não marcar critérios de aceite como concluídos sem evidência.

**Resultado final esperado:** uma página de Leitura integrada ao Meu Acervo, visualmente coerente com a identidade aprovada, com biblioteca EPUB funcional e um leitor imersivo de qualidade, estável, retomável e testado em Mobile e Web.
