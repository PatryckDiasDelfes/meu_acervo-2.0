# Administração e controle de acesso

## Papéis
- `user`: papel padrão de toda conta criada no Supabase Auth.
- `admin`: acesso ao painel global de Saúde do Catálogo.
- `is_owner`: privilégio adicional reservado à conta proprietária `delfesne@gmail.com`, única autorizada a conceder ou revogar o papel de administrador.
- O banco impede a remoção do papel administrativo da conta proprietária e impede que o sistema fique sem administradores.

## Fonte de verdade e segurança
`system.account_roles` é a fonte de verdade. O campo `app_metadata.meu_acervo_admin` é atualizado para controlar a apresentação da interface, mas não autoriza operações sensíveis.

O backend valida o papel no banco em cada requisição administrativa, usando o contexto autenticado `meu_acervo.account_id`. Nenhuma autorização depende de `user_metadata`, e nenhuma chave `service_role` é distribuída ao Flutter.

A tabela de papéis não é exposta pela Data API. As operações administrativas são funções SQL com `SECURITY DEFINER`, `search_path` vazio, verificação explícita do administrador corrente e execução concedida somente ao papel interno `meu_acervo_api`.

## Interface
Administradores veem métricas agregadas do catálogo e pendências globais. A gestão de papéis é exclusiva da conta proprietária. Os indicadores não incluem exemplares, histórico de leitura ou outros dados privados dos usuários. O modo offline e o acervo local não dependem do painel.

## Proveniência dos metadados
A busca ISBN agrega os provedores que retornaram registros válidos. As chamadas externas alimentam métricas agregadas de sucesso, ausência, falha e latência por provedor; consultas atendidas pelo cache não são contabilizadas. A origem é persistida por edição como `external` com a lista de fontes, `manual` quando não houve fonte externa utilizável e `unknown` para registros anteriores à migração. Usuários consultam essa informação na ficha/listagem de seus livros; o painel administrativo apresenta os totais agregados. A lista identifica fontes que retornaram dados para a edição, não atribui individualmente cada campo nem substitui uma trilha de correções por campo.

No stack Docker local isolado, a migração que depende da tabela `auth.users` é aplicada depois que o serviço GoTrue fica saudável. O script `tooling/dev/apply-post-auth-migrations.sh` executa essa etapa; o CI executa o mesmo procedimento. No Supabase CLI, a migração é aplicada normalmente pelo `supabase start`.

## Auditoria
Toda concessão ou revogação registra ator, conta-alvo, e-mail, papel aplicado e horário em `system.audit_logs`.

## Implantação
A migração será aplicada somente após revisão e merge aprovados. A criação da branch de código não altera o banco hospedado.
