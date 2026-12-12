# Acervo offline por conta

A página Acervo abre o armazenamento Hive da conta autenticada. A lista e as operações de cadastro de edição privada, exemplares, acervos, estantes, movimentos e histórico de inventário usam o estado local. A gravação no mesmo registro inclui a fila de envio. Não há tokens no registro. O armazenamento fica no espaço do aplicativo sem criptografia adicional. Não limpe os dados do aplicativo com envios pendentes.

Com a página montada, a fila é processada na abertura, após gravações, na retomada e pelo botão de sincronização. Falhas transitórias aguardam de 4 a 128 segundos. Cada confirmação preserva a ordem. A API retorna os IDs definitivos por ordem de exemplar. O servidor confirma lotes por operação e conta. Erros de validação ou permissão interrompem o envio e exigem revisão. Em um movimento recusado, o usuário pode tentar novamente ou cancelar o movimento. Operações dependentes podem exigir nova revisão.

A atualização baixa páginas de exemplares, estantes e resumo de inventário e substitui a lista depois de completar o download sem novas pendências. O histórico anterior fica disponível após consulta. A primeira carga de dados remotos, busca externa, empréstimos, capas remotas e autenticação precisam de rede. O modo visitante continua separado. Não há execução garantida com o aplicativo fechado, sincronização incremental ou mesclagem de campos editados simultaneamente.

## Validação antes da publicação

1. Conferir o projeto Supabase e comparar a lista de migrações com a branch. Executar tooling/supabase/check-offline.sql no SQL Editor. O diagnóstico não altera dados.
2. Na homologação, aplicar migrações pendentes em ordem até 20261212002900. Verificar o papel do backend, RLS e permissões. Para erro de conexão, conferir o log Database unavailable, o pooler e a CA em DATABASE_SSL_CA. Não desabilitar a verificação TLS.
3. Atualizar a API antes do APK. Conferir GET /health/ready. A versão anterior não retorna copyIds.
4. Em conta fictícia, abrir Acervo e aguardar a sincronização. Desligar a rede, cadastrar um título, duas cópias e uma estante. Mover uma cópia e registrar conservação. Encerrar e reabrir. Reconectar, sincronizar e conferir em outro aparelho. Testar também mudança de conta e tentativa de mover exemplar emprestado.
