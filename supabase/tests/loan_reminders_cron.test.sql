begin;
create extension if not exists pgtap with schema extensions;
set local search_path = extensions, public;
select plan(4);

select is(count(*), 1::bigint, 'Há um único job de lembretes ativo neste banco')
from cron.job
where jobname = 'meu-acervo-loans-overdue' and active and database = current_database();

select is(schedule, '*/15 * * * *', 'O intervalo é de quinze minutos')
from cron.job where jobname = 'meu-acervo-loans-overdue';

select is(command, 'select notifications.enqueue_overdue_loan_events(24);',
          'O prazo padrão é de 24 horas')
from cron.job where jobname = 'meu-acervo-loans-overdue';

select lives_ok('select notifications.enqueue_overdue_loan_events(24);',
                'O comando executa com o papel de migração no banco de teste');
select * from finish();
rollback;
