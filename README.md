# Meu Acervo

Aplicativo para organizar livros, mangás e quadrinhos. Nesta versão você
pode criar uma conta, criar e selecionar acervos, buscar edições no
catálogo, adicionar exemplares por quantidade e filtrar seu acervo por
categoria. Cada exemplar recebe uma identidade própria e fica associado
à conta que o registrou.

- [Diagnóstico, deploy e APK de homologação](docs/architecture/nova-base.md)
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

## Rodar no navegador

Instale Git, Docker com Compose, Node.js e Flutter. As versões de
referência estão em `.nvmrc` e `.flutter-version`.

### 1. Banco de dados e API

Siga as etapas de desenvolvimento local e inicialização da API em
[READ.ME.Banco](READ.ME.Banco).

### 2. Aplicativo Flutter, em outro terminal

```sh
cd apps/client
flutter pub get --enforce-lockfile
flutter run -d web-server --no-web-resources-cdn --web-hostname 127.0.0.1 --web-port 8080 \
  --dart-define=SUPABASE_URL=http://127.0.0.1:55421 \
  --dart-define=SUPABASE_PUBLISHABLE_KEY=local-dev \
  --dart-define=API_BASE_URL=http://127.0.0.1:3000
```

Abra `http://127.0.0.1:8080`. Crie uma conta e um acervo. Busque
`Horizonte` no catálogo e adicione dois exemplares de uma das edições.
O filtro **Mangás** exibe os dois como exemplares separados.

Em **Leitura**, busque `Horizonte` para marcar os capítulos 2 e 80
sem preencher os intermediários. Clique em um exemplar do Acervo
para criar uma estante, mover o exemplar ou emprestá-lo pelo código
de outra conta. No menu ficam **Empréstimos** e **Mascote**.
Com um acervo selecionado, use **Importar e exportar** para salvar
CSV/JSON ou visualizar uma mesclagem antes de confirmar.

## Verificações do Flutter

```sh
cd apps/client
dart format --output=none --set-exit-if-changed lib test
flutter analyze
flutter test
```

O build iOS requer macOS e Xcode. O build Android requer o SDK Android.
As verificações da API e do banco estão em [READ.ME.Banco](READ.ME.Banco).
