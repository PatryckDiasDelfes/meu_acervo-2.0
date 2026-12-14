# Acervo offline por conta

A página Acervo abre o armazenamento da conta autenticada em SQLite no Android e Hive nos demais destinos. A lista e as operações de cadastro de edição privada, exemplares, acervos, estantes, movimentos e histórico de inventário usam o estado local. O registro da operação e as alterações locais são gravados juntos. Não há tokens no registro. No Android, os conteúdos dos registros da conta ficam protegidos por AES-GCM. Não limpe os dados do aplicativo com envios pendentes.

Com a página montada, a fila é processada na abertura, após gravações, na retomada e pelo botão de sincronização. Falhas transitórias aguardam de 4 a 128 segundos. Cada confirmação preserva a ordem. A API retorna os IDs definitivos por ordem de exemplar. O servidor confirma lotes por operação e conta. Erros de validação ou permissão interrompem o envio e exigem revisão. Em um movimento recusado, o usuário pode tentar novamente ou cancelar o movimento. Operações dependentes podem exigir nova revisão.

A atualização baixa páginas de exemplares, estantes e resumo de inventário e substitui a lista depois de completar o download sem novas pendências. O histórico anterior fica disponível após consulta. A primeira carga de dados remotos, busca externa, empréstimos, capas remotas e autenticação precisam de rede. O modo visitante continua separado. A sincronização incremental identifica mudanças por acervo. Não há garantia de execução com o aplicativo fechado nem mesclagem automática dos campos editados simultaneamente.

## Validação antes da publicação

1. Conferir o projeto Supabase e comparar a lista de migrações com a branch. Executar tooling/supabase/check-offline.sql no SQL Editor. O diagnóstico não altera dados.
2. Na homologação, aplicar migrações pendentes em ordem até 20261212002900. Verificar o papel do backend, RLS e permissões. Para erro de conexão, conferir o log Database unavailable, o pooler e a CA em DATABASE_SSL_CA. Não desabilitar a verificação TLS.
3. Atualizar a API antes do APK. Conferir GET /health/ready. A versão anterior não retorna copyIds.
4. Em conta fictícia, abrir Acervo e aguardar a sincronização. Desligar a rede, cadastrar um título, duas cópias e uma estante. Mover uma cópia e registrar conservação. Encerrar e reabrir. Reconectar, sincronizar e conferir em outro aparelho. Testar também mudança de conta e tentativa de mover exemplar emprestado.

## Atualização para Android e sincronização em segundo plano

Após as mudanças de dezembro, o armazenamento da conta no Android usa Drift e SQLite. Os conteúdos dos registros são protegidos com AES-GCM e a chave fica em Flutter Secure Storage. Identificadores internos continuam visíveis no banco. A migração lê Hive, grava e verifica a fila e a quantidade de exemplares antes de remover o estado anterior. O modo visitante e os demais sistemas continuam no Hive. A consulta de versões usa uma impressão por acervo e evita baixar páginas dos acervos sem alterações. Não há mesclagem automática de campos em conflito.

O WorkManager solicita rede e sessão válida da mesma conta. A tarefa espera o acesso exclusivo ao armazenamento, envia a fila em janelas curtas e não faz login nem renova credenciais. O Android decide quando executar. O novo conteúdo do servidor é baixado com o app aberto. Se a sessão expirar ou o Android suspender a tarefa, abra o acervo e autentique-se novamente. Confira a fila em Acervo → menu → Sincronização. A cópia local é atualizada após baixar alterações. Exportar JSON gera um arquivo legível com os exemplares do último ponto de recuperação, limitado a 5 MB, sem capas, sem fila e sem histórico completo. A restauração do arquivo é pelo modo visitante.

Aplicar também 20261213003000_catalog_search.sql em homologação antes de atualizar a API. Confirme a disponibilidade de pg_trgm. A criação dos índices pode bloquear gravações durante a implantação. Executar tooling/supabase/check-offline.sql para conferir os índices e RLS.

## Colecionador

Acervo → menu → Colecionador. A conferência de inventário, a ordem manual, os filtros e os desejos são locais. Etiquetas e posição dos exemplares da conta participam da fila de sincronização. A conta agrupa seus acervos no painel. O visitante usa o acervo selecionado. Em Minha ordem, arraste pelo ícone à direita com a busca vazia. O modo livraria compara ISBN-10 e ISBN-13, sem buscar na internet.

Para importação no acervo do dispositivo, use CSV em UTF-8 com vírgula ou ponto e vírgula, ou a primeira planilha XLSX com cabeçalhos Título, Autor, ISBN e Estante. Título é obrigatório. Formate ISBN como texto. Revise a prévia antes de confirmar. Importações de planilhas criam novos exemplares. Arquivos JSON do Meu Acervo preservam IDs e não duplicam os já conhecidos. O backup anterior à importação pode recuperar registros ausentes. A lixeira mantém os exemplares removidos pelo visitante.

## Conferência em celular

- Testar migração com uma fila antiga, fechar e abrir, validar IDs e estantes.
- Com uma conta de teste, entrar em modo avião, salvar, encerrar normalmente e reconectar. Conferir no servidor antes de reabrir e verificar se a fila esvaziou. Repetir com sessão expirada e troca de conta.
- Em dois aparelhos, alterar a estante do mesmo exemplar, com o segundo offline. Ao enviar o lote desatualizado, conferir a recusa e a opção de cancelar o movimento.
- Validar câmera, OCR, negação de permissão, teclado e leitor de tela. Medir o tempo de abertura, busca e gravação em modo profile. Não extrapolar os testes simulados de 50 mil itens para aparelhos físicos.

## Lixeira da conta

A migração 20261213003100_copy_revisions.sql deve ser aplicada após 03000 antes da API desta branch. A lixeira mantém os exemplares e permite restaurá-los. Abrir os detalhes de um título, escolher o exemplar e confirmar o envio à lixeira. Para restaurar, abrir Acervo → menu → Lixeira. Itens emprestados não podem ser arquivados. O servidor guarda o histórico de versões de etiquetas, posição e estado de arquivamento por dispositivo, com RLS. O identificador do dispositivo é um UUID aleatório por conta local. Uma tentativa baseada em versão desatualizada é recusada. O usuário pode cancelar a alteração recusada e recarregar o estado do servidor. Não há exclusão definitiva por esse fluxo.
