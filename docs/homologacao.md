# Homologação do Meu Acervo 2.0

A branch homologacao reúne os PRs 23 a 29 e inclui a main no histórico. O PR 14 é um plano de produto. O PR 20 permanece separado porque o gerador grava escapes literais no arquivo .env. O PR 21 abre o leitor a visitantes e diverge da regra atual de acesso com conta.

## APK unificado

No GitHub Actions, execute APK Android na branch homologacao e escolha unificado. É a opção padrão e usa as variáveis públicas do repositório para conectar aos serviços atuais. A Home permite organizar o acervo local como visitante e entrar na conta na mesma instalação. Após entrar, use a ação de incorporar o acervo local para transferir os exemplares desejados. O acervo da conta mantém sua própria fila offline.

Antes de testar a sincronização completa com os serviços atuais, valide as migrações até 20261213003200 e a implantação da API correspondente. Para usar serviços isolados de teste, escolha autenticado.

## Teste no Android

O workflow APK Android oferece o modo visitante para cadastro manual, edição, estantes, importação de planilhas, organização offline e lixeira local. Para testar em modo visitante, use dados fictícios e confirme que os dados continuam disponíveis após fechar o app e abrir em modo avião.

Para o modo autenticado, configure no ambiente GitHub homologacao as variáveis HOMOLOGACAO_SUPABASE_URL, HOMOLOGACAO_SUPABASE_PUBLISHABLE_KEY, HOMOLOGACAO_API_BASE_URL e, se necessário, HOMOLOGACAO_AUTH_RECOVERY_REDIRECT. Use um projeto Supabase próprio para testes e uma API de homologação associada a ele.

## Validação com conta fictícia

1. Confira as migrações pendentes com um dry run e aplique em ordem até 20261213003200 no projeto de teste. Execute tooling/supabase/check-offline.sql. Verifique /health/ready na API de homologação e o histórico do Cron.
2. Cadastre duas contas. Teste login, recuperação e exclusão de uma conta descartável. Confira se uma conta não acessa exemplares da outra.
3. Cadastre um livro por ISBN e outro manualmente. Crie uma estante, organize os exemplares e valide arquivamento e restauração.
4. Ative modo avião, mova um exemplar, feche o app, volte à rede e confirme a alteração em outra instalação. Teste a rejeição de edição desatualizada.
5. Importe um EPUB fictício, marque uma posição, sincronize com um segundo aparelho e valide o paginômetro.
6. Faça um empréstimo, registre recebimento e devolução. Em um empréstimo fictício atrasado, confira duas rodadas do Cron e um único aviso ao destinatário.
7. Teste publicação, comentário, seguidor e visibilidade na comunidade com as contas fictícias.
