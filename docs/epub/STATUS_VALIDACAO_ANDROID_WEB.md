# Matriz de validação do leitor EPUB — Android e Web

**Revisão:** 15/12/2026  
**Branch de referência:** `fix/v1.0.1-estabilidade-performance`  
**Engine:** `flutter_epub_viewer 2.2.1`  
**Escopo de entrega:** Android e Web. Esta matriz não declara conformidade integral com EPUB 2/3.

## Evidências presentes no código

- O documento é carregado como um único conjunto de bytes (`Uint8List`) e entregue à engine por `EpubSource.fromData`; a página não divide o EPUB em capítulos nem recria arquivos independentes.
- CFI e mapa de localizações são vinculados ao SHA-256 dos bytes do arquivo. Se o arquivo mudar, a posição e o mapa antigos não são reutilizados.
- Preferências de leitura são persistidas por livro; há padrões de conta e perfis nomeados.
- A página mantém controladores separados para sessão, aparência, áudio, anotações e sincronização de posição.
- O leitor persiste a posição local antes de tentar sincronização remota; falha de rede não deve impedir a leitura.
- A engine recebe callbacks de sumário, seleção, notas de rodapé, localização, geração de posições e erro de abertura.
- Os controles nativos de brilho e teclas de volume são limitados ao Android. A Web não deve exibir esses controles como se fossem nativos.

## Matriz de capacidades e limitações conhecidas

| Área | Estado no código | Limite / evidência necessária |
| --- | --- | --- |
| EPUB carregado como documento único | Implementado | Testar arquivos reais pequenos e grandes, inclusive ZIP64/arquivos incomuns. |
| Retomada por CFI | Implementado | Testar fechamento forçado, substituição do arquivo e retomada em Android e Web. |
| Cache de localizações | Implementado | Progresso só é confiável após `onLocationLoaded`; validar livros longos. |
| Paginação | Implementada por capítulo no fluxo paginado | O rodapé apresenta `chapterPage`/`chapterTotalPages` quando a engine fornece esses dados. Não existe total de páginas do livro inteiro; usar progresso global (%) ou tempo estimado para o livro. Testar navegação rápida em aparelho físico. |
| Rolagem contínua | Disponível na engine | A documentação da engine registra problema conhecido de navegação por capítulo no fluxo rolado; não considerar resolvido sem teste/mitigação. |
| Sumário e navegação por capítulo | Implementado | Validar sumários aninhados e fluxo rolado. |
| Temas e tipografia | Implementados no código | Validar CSS editorial, fontes incorporadas, estilos do editor e preservação do CFI após reflow. |
| Destaques e anotações | Implementados no código | Validar persistência, restauração e navegação ao trecho em ambos os alvos. |
| Notas de rodapé | Callback integrado | Validar âncoras de retorno e notas com HTML complexo. |
| Busca | Integrada à engine | Consultas em livros muito longos podem exceder timeout; validar e exibir falha recuperável. |
| TTS | Integrado via `flutter_tts` | Vozes, pausa/retomada e sincronização variam por sistema operacional e navegador; não prometer sincronização palavra a palavra sem teste. |
| Consulta de palavra | Abre Dicio no navegador | É consulta online externa, não dicionário offline. O texto só é enviado após ação explícita. |
| Tradução | Abre Google Tradutor | Requer navegador/rede; não é tradução offline. |
| Brilho e teclas de volume | Ponte Android nativa | Não disponível na Web; verificar restauração ao sair, pausar ou destruir Activity. |
| Fixed-layout, MathML e conformidade integral EPUB 2/3 | Não certificados | Exigem corpus dedicado e validação visual; não anunciar suporte total. |
| Números de página impressos | Não garantidos | A engine informa que o campo pode ser nulo na maioria dos livros. |

## Particularidade da Web

A engine desenha o livro em um iframe sobre a cena Flutter. A documentação do pacote alerta que overlays Flutter (por exemplo, drawers, diálogos e rotas sobre o viewer) podem não receber toques enquanto o iframe estiver sobre eles. A interface deve priorizar controles no AppBar/rodapé ou painéis externos comprovadamente interativos. A seleção customizada também tem comportamento diferente na Web.

## Particularidade da rolagem

A documentação de `flutter_epub_viewer 2.2.1` registra que a navegação por capítulo pode posicionar incorretamente o leitor no fluxo rolado. Não contornar isso com temporizadores ou múltiplos saltos cegos: validar com EPUBs que tenham capítulos curtos, longos e hierarquia aninhada, e só então implementar uma correção verificável.

## Corpus mínimo de aceite manual

1. EPUB 2 reflowable simples.
2. EPUB 3 reflowable com navegação hierárquica.
3. Romance com CSS editorial, capitulares, citações, tabelas e imagens.
4. EPUB com fontes incorporadas e caracteres acentuados.
5. EPUB com notas de rodapé/endnotes e links internos.
6. EPUB grande (muitos capítulos e imagens).
7. EPUB fixed-layout ou ilustrado, apenas para registrar o comportamento real.
8. EPUB inválido/corrompido para validar mensagem de erro e retorno à biblioteca.

Para cada arquivo, registrar hash/nome do fixture, plataforma, versão do app, resultado de abertura, tempo até primeira página, tempo até progresso disponível, navegação, retomada, memória observada e falhas. Não usar arquivos protegidos por DRM ou material sem autorização.

## Critério de conclusão

A fase só pode ser declarada concluída quando o corpus for testado em Android físico e navegador Web real, com resultados registrados. A CI confirma análise, testes unitários e compilação; não prova a experiência do WebView, TTS, seleção, rolagem ou consumo de memória em aparelho.
