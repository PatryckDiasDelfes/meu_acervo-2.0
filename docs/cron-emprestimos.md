# Lembretes de empréstimos pelo Supabase Cron

Proposta aprovada para implementação. Ativação em produção pendente.

O banco verifica a cada 15 minutos os empréstimos em estado `borrowed` com pelo menos 24 horas de atraso. A função existente processa até 500 por execução, ignora linhas bloqueadas e evita duplicatas pela chave única de empréstimo e tipo de evento. Pendências elegíveis continuam disponíveis na próxima rodada. O aviso aparece na lista de notificações do destinatário. O job não envia push ou e-mail.

## Implantação

1. Em homologação, confira o projeto vinculado e faça um dry run das migrações. Use o mesmo proprietário nas execuções. Confira no painel Cron se já existe outro agendamento para essa função. O nome do job é único por proprietário.
2. Aplique a migração `20261213003200_loan_reminders_cron.sql` com as anteriores na ordem. Ela precisa da extensão pg_cron e de permissão para agendar. Se a instalação falhar, mantenha a versão anterior da API.
3. Confira o job e aguarde a primeira execução bem-sucedida antes de atualizar a API. Com um empréstimo fictício em atraso, confirme após duas rodadas que o destinatário recebeu só um aviso. Teste também uma devolução antes do prazo. Não altere empréstimos reais para testar.
4. Após validação e autorização, repita em produção. A API nova dispensa temporizadores e deixa de ler `LOAN_REMINDER_DELAY_HOURS`. Se o ambiente usava outro prazo, preserve-o no argumento inteiro da função (1 a 8760 horas) com uma nova migração antes da ativação. Não altere migrações aplicadas.

## Verificação

Execute no SQL Editor como proprietário do job ou consulte o histórico no painel Cron.

```sql
select j.jobid, j.active, j.schedule, j.username, j.database,
       r.start_time, r.end_time, r.status, r.return_message
from cron.job j
left join cron.job_run_details r on r.jobid = j.jobid
where j.jobname = 'meu-acervo-loans-overdue'
order by r.start_time desc limit 10;
```

Se aparecer falha ou passarem duas janelas sem registro, confira o estado do job, o registro de execuções do pg_cron e os privilégios do proprietário. Uma resposta OK em /health/ready não verifica esse histórico.

## Reversão

Reative o processamento anterior antes de remover o job. Execute como proprietário em uma migração de reversão aprovada.

```sql
select cron.unschedule('meu-acervo-loans-overdue');
```

A extensão e os eventos existentes são preservados.

## Outros processos

O Compose de desenvolvimento com PostgreSQL simples não instala o Cron. Para testar manualmente, execute `select notifications.enqueue_overdue_loan_events(24);` no banco descartável ou use o Supabase local para testar a agenda. A revisão da API encontrou apenas o temporizador de lembretes. A limpeza de capas pendentes continua pelo comando separado `npm run cleanup:covers`, que precisa de acesso ao armazenamento e não é executado por este job.
