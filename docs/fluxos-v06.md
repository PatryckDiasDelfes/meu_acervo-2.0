# Meu Acervo v0.6 — Refinamento local

## Decisões registradas

- A primeira distribuição terá Web e Android. O lançamento e a homologação
  externa ficam para depois do refinamento.
- O projeto Supabase existente é exclusivo do Meu Acervo e está vazio.
  As migrações pendentes continuam em `supabase/migrations/`.
- A aplicação de teste no Mercado Pago e as contas das lojas móveis
  ainda serão criadas. O Premium mantém o preço aprovado de R$ 19,90/mês.
- O contato indicado para moderação e suporte é `delfesne@gmail.com`.
  A concessão de permissões será feita quando o projeto estiver hospedado.
- Quando a exclusão de conta for implementada, as publicações preservadas
  devem ser anonimizadas. O objetivo é retirar o nome, a associação à
  conta e outros identificadores exibidos. Ainda é necessário implementar
  o fluxo de exclusão e definir a retenção de dados operacionais.

## Prazo e cancelamento de empréstimo

O proprietário pode escolher uma data de vencimento ao registrar um
empréstimo. A data vale até o fim daquele dia no fuso do dispositivo
em que foi definida. Empréstimos anteriores e os criados sem prazo
continuam na mesma situação, sem lembrete por vencimento.

O [Supabase Cron](cron-emprestimos.md) verifica a cada 15 minutos os empréstimos ainda em posse do destinatário. Após 24 horas de atraso, ele registra um lembrete interno por empréstimo e recupera pendências nas próximas execuções.

Antes do recebimento, apenas o proprietário pode solicitar
cancelamento. O destinatário confirma e então o exemplar é liberado.
Depois do recebimento, o encerramento segue o fluxo de devolução.

## Recompensas de teste

| Nível | Recompensa | Mudança visual |
|---|---|---|
| 2 | Patinha de bronze | Selo de patinha |
| 3 | Lenço azul | Lenço no retrato |
| 5 | Coroa dourada | Coroa no retrato |

O retrato usa a cor do maior marco alcançado. O usuário pode equipar
uma recompensa desbloqueada por vez e trocar ou retirar o acessório.
O equipamento fica salvo na conta. Os níveis podem ser ajustados pelas
variáveis descritas no [READ.ME.Banco](../READ.ME.Banco).
