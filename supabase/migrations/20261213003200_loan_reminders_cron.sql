-- Supabase inclui pg_cron. Falhar explicitamente se a extensão estiver indisponível.
create extension if not exists pg_cron;

-- O nome é único por usuário. Reaplicar com o mesmo proprietário atualiza o job.
select cron.schedule(
  'meu-acervo-loans-overdue',
  '*/15 * * * *',
  'select notifications.enqueue_overdue_loan_events(24);'
);
