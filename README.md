# Meu Acervo

Aplicativo para organizar livros, mangás e quadrinhos. Nesta versão você
pode criar uma conta, criar e selecionar acervos, buscar edições no
catálogo, adicionar exemplares por quantidade e filtrar seu acervo por
categoria. Cada exemplar recebe uma identidade própria e fica associado
à conta que o registrou.

- [Cliente Flutter para Android e iOS](apps/client/README.md)
- [Referências visuais](docs/design/)
- [APK e configuração de homologação](docs/architecture/nova-base.md)
- [Inicialização local da API e Supabase](docs/architecture/ambiente-local.md)
- [Especificação Mestra](docs/product/MEU_ACERVO_ESPECIFICACAO_MESTRA_v0.1.md)
- [API e banco de dados](READ.ME.Banco)
- [Contrato e critérios do fluxo Catálogo → Acervo](docs/catalogo-acervo.md)
- [Leitura, organização, empréstimos e portabilidade](docs/fluxos-v03.md)
- [Catálogo privado, Social e intervalos Premium](docs/fluxos-v04.md)
- [Capas, correções, Social, XP e Mercado Pago](docs/fluxos-v05.md)
- [Refinamento local, prazos e recompensas](docs/fluxos-v06.md)
- [Conta, privacidade e Paginômetro](docs/conta-e-paginometro.md)
- [Refinamentos v0.8](docs/refinamento-v08.md)
- [Exportação e consulta Premium v0.9](docs/refinamento-v09.md)

O aplicativo inclui leitura não linear, Paginômetro, estantes,
empréstimos entre contas, mascote e importação e exportação por acervo.
A versão 0.4 acrescenta cadastro manual com moderação, Social privado
por padrão e automação de leitura por intervalo para contas habilitadas.
A v0.5 inclui capas privadas, correções moderadas, interações sociais,
níveis por XP e a integração Web de assinatura com o Mercado Pago.

## Testar no Android

Gere o APK no GitHub Actions usando o workflow **APK Android** e baixe o
artefato **meu-acervo-android-homologacao** ao final. O
[guia de homologação](docs/architecture/nova-base.md) descreve as variáveis
públicas do aplicativo e o teste com uma conta fictícia.

O Flutter usa Supabase Auth e a API hospedada para catálogo, acervo e
leitura. O [guia do banco](READ.ME.Banco) descreve a API, as migrações e os
testes locais de integração.

## Acervo sem conta

Ao abrir sem sessão, o app mostra a **Home**. Toque em **Abrir meu acervo** para
organizar seus livros no dispositivo. Leitura e recursos sociais exigem
entrar em uma conta. No acervo local, cadastre cada
exemplar com título e, se quiser, autor e estante. Toque no exemplar para
editar ou use o botão de remoção. O botão de download salva um JSON local
com os IDs dos exemplares. O arquivo deste modo usa o formato
`meu-acervo-visitante` e é independente do contrato de importação do
catálogo.

O acervo de visitante pertence à instalação do aplicativo. O login abre o
acervo da conta e o logout permite voltar ao acervo local. A incorporação
transfere os exemplares selecionados. As duas listas continuam independentes.

Para criar outros acervos locais, use o botão de pasta e selecione o acervo
na lista. Na conta, abra **Acervo → Incorporar acervo local**, selecione a
origem e o destino e vincule cada exemplar a uma edição do catálogo ou
cadastre uma edição privada. Confira a prévia antes de confirmar. Use a
mesma edição e o mesmo destino ao repetir uma operação. O contrato de
incorporação preserva a identidade da origem. O autor e a estante informados
no modo visitante continuam no dispositivo.
