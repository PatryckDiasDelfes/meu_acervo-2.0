# Motor de leitura da versão 1.0.2

O app abre o documento via EpubSource.fromData em epub_reader_controller.dart. O flutter_epub_viewer usa epub.js. O armazenamento em arquivo evita reter todos os livros no Hive, mas o livro aberto ainda passa inteiro pela memória. Trocar o renderizador sozinho não elimina essa cópia. O tempo de importação, a abertura, a paginação e a fala precisam ser medidos separadamente.

## Alternativas

- [Foliate-js](https://github.com/johnfactotum/foliate-js) é o primeiro candidato para um protótipo compartilhado. Suporta CFI, seleção e navegação com módulos JavaScript. Exige empacotar os módulos offline e implementar uma ponte Flutter para WebView no Android e iframe na Web. Continua sujeito aos limites de memória do navegador. Conferir licenças das dependências distribuídas.
- [Readium Kotlin](https://github.com/readium/kotlin-toolkit) oferece navegadores EPUB 2 e 3, destaques e fala no Android. A integração exige uma ponte nativa, outro caminho na Web e conversão entre os localizadores do Readium e as posições antigas. Avaliar se a prioridade passar a ser uma experiência específica do Android.

## Critério para trocar

1. Isolar o visualizador e os tipos do pacote atrás de uma interface de abertura, localização, seleção, busca, estilo, fala e navegação. Manter o motor atual selecionável por configuração de teste.
2. Bloquear scripts do livro e acessos remotos, limitar a ponte à origem do visualizador e testar offline. Preservar o SHA-256, o CFI original, o trecho selecionado e seu contexto. Separar os mapas de páginas por motor e versão. Nunca sobrescrever a posição sincronizada ao tentar resolver uma âncora desconhecida.
3. Usar os mesmos EPUBs de teste em ambas as versões, incluindo layout fixo, imagens grandes, capítulos longos, notas e acentos. Comparar o texto retomado e os destaques após trocar fonte, orientação, aparelho e motor. Validar TTS pt-BR, pausa, seleção, busca e retorno após encerrar o processo.
4. Em Android físico com Flutter profile e no navegador, comparar 30 aberturas frias e quentes por cenário, p50/p95 até texto visível, quadros lentos, pico de memória e retenção após dez ciclos. Só promover se houver ganho medido, sem perda de posições, anotações ou recursos. Nenhum dos candidatos foi medido nesta revisão.

## Recuperação

Exportar arquivo EPUB salva o original. Restaurar EPUB original exige o registro local existente e arquivo com SHA-256 idêntico. Essa operação conserva as anotações do registro. Uma cópia do EPUB isolada não contém notas nem substitui backup da biblioteca. Antes de publicar, executar tooling/supabase/check-1.0.2.sql no ambiente de destino e conferir as duas linhas e todas as colunas booleanas.

## Protótipo no PR 38

Na biblioteca, use o menu do exemplar e escolha **Ler com Foliate (experimental)**. Tocar na capa abre o leitor completo. O botão **Leitor completo** volta à posição desse leitor. Foliate grava uma posição local independente sob foliateCfi e foliateHash. Na primeira abertura tenta o CFI clássico somente se o hash da posição coincidir. A compatibilidade entre os dois formatos de CFI depende da edição e ainda precisa de homologação.

ReadingSession separa os dados do livro dos adaptadores ClassicReader e FoliateReader. O protótipo oferece paginação e tamanho de fonte. Notas, destaques, TTS, sincronização e as demais ferramentas permanecem no leitor completo. Para Android, a transferência ao WebView usa blocos de 128 KiB. A Web usa iframe e mensagens com origem e janela verificadas. O contêiner executa código local confiável, e os frames internos dos capítulos ficam sem permissão de script. Os arquivos ainda passam inteiros pela memória.

A partir de apps/client, rode bash tooling/foliate/build.sh para regenerar o bundle do commit fixado do Foliate-js com esbuild. O script restringe os formatos a EPUB e retira a permissão de scripts das páginas. As licenças de Foliate e zip.js acompanham o bundle. Rode python tooling/foliate/smoke.py em Linux com Python Playwright e Chromium em /usr/bin/chromium. O teste usa um EPUB sintético, bloqueia um script do capítulo, avança e reabre no mesmo CFI. Não cobre o WebView Android nem o ciclo de vida do aplicativo.

## Segunda etapa do Foliate

O menu experimental oferece busca (até 80 resultados), sumário, tema, escala, voz da página atual em português e destaques com notas editáveis. Os controles de voz ficam na faixa horizontal superior. Notas e aparência são locais, vinculadas ao arquivo. O texto enviado à voz do sistema é limitado a 3.500 caracteres por acionamento.

A posição usa a tabela e a função existentes, com chave SHA-256 de foliate:v1: seguida do hash do livro para manter o histórico clássico separado. O leitor aguarda até 1,5 segundo pela reconciliação ao abrir com conta. Sem rede, usa o registro local e tenta novamente na próxima abertura. A primeira paginação não deve substituir uma posição remota. Testar em dois aparelhos autenticados com o mesmo arquivo e conferir o trecho após leitura offline, reconexão e reabertura. A suíte usa uma implementação simulada do serviço.

O teste no Chromium verifica também a mensagem de voz, a pesquisa, a seleção de parágrafo inteiro e a geometria do destaque restaurado. A reprodução audível, o comportamento em WebView Android e os tempos em aparelho físico ainda exigem homologação. O leitor clássico continua disponível com seus recursos de exportação, perfis e anotações independentes.
