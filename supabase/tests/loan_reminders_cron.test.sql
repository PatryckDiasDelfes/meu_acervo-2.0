begin;
create extension if not exists pgtap with schema extensions;
set local search_path = extensions, public;
select plan(6);

select is(count(*), 1::bigint, 'Há um único job de lembretes ativo neste banco')
from cron.job
where jobname = 'meu-acervo-loans-overdue' and active and database = current_database();

select is(schedule, '*/15 * * * *', 'O intervalo é de quinze minutos')
from cron.job where jobname = 'meu-acervo-loans-overdue';

select is(command, 'select notifications.enqueue_overdue_loan_events(24);',
          'O prazo padrão é de 24 horas')
from cron.job where jobname = 'meu-acervo-loans-overdue';

select ok(
  has_function_privilege('postgres',
    'notifications.enqueue_overdue_loan_events(integer)', 'EXECUTE'),
  'cron job owner retains permission to run the overdue worker'
);

select ok(
  not has_function_privilege('meu_acervo_api',
    'notifications.enqueue_overdue_loan_events(integer)', 'EXECUTE'),
  'request-scoped API role cannot invoke the global overdue worker'
);

select lives_ok('select notifications.enqueue_overdue_loan_events(24);',
                'O comando executa com o papel de migração no banco de teste');
select * from finish();
rollback;
