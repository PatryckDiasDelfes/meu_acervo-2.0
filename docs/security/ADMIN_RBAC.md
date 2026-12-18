# Administração e controle de acesso

## Papéis
- `user`: papel padrão de toda conta criada no Supabase Auth.
- `admin`: acesso ao painel global de Saúde do Catálogo e à gestão de papéis.
- A conta proprietária `delfesne@gmail.com` é promovida pela migração inicial.
- Somente uma conta com papel `admin` pode promover ou rebaixar outras contas.
- O banco impede a remoção do último administrador.

## Fonte de verdade e segurança
`system.account_roles` é a fonte de verdade. O campo `app_metadata.meu_acervo_admin` é atualizado para controlar a apresentação da interface, mas não autoriza operações sensíveis.

O backend valida o papel no banco em cada requisição administrativa, usando o contexto autenticado `meu_acervo.account_id`. Nenhuma autorização depende de `user_metadata`, e nenhuma chave `service_role` é distribuída ao Flutter.

A tabela de papéis não é exposta pela Data API. As operações administrativas são funções SQL com `SECURITY DEFINER`, `search_path` vazio, verificação explícita do administrador corrente e execução concedida somente ao papel interno `meu_acervo_api`.

## Interface
- Administradores veem métricas agregadas do catálogo, pendências globais e lista de contas para conceder/revogar o papel.
- Indicadores globais não incluem exemplares, histórico de leitura ou outros dados privados dos usuários.
- O modo offline e o acervo local não dependem da disponibilidade do painel administrativo.

## Auditoria
Toda concessão ou revogação registra ator, conta-alvo, e-mail, papel aplicado e horário em `system.audit_logs`.

## Implantação
A migração deve ser aplicada somente no ambiente de homologação/produção após revisão e merge aprovados. A criação da branch de código não altera o banco hospedado.
