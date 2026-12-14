# Meu Acervo — pacote dev-off (modo offline)

Esta branch mantém o código-fonte completo do repositório e prepara uma variante de execução local sem exigir API própria nem projeto Supabase configurado.

## Inicialização offline

O aplicativo entra automaticamente no modo offline quando as configurações de backend não estão definidas. Nesse caminho:

- Hive é inicializado para persistência local.
- Supabase não é inicializado nem recebe conexão.
- O cliente HTTP da API não é criado.
- Não é exigida autenticação.
- A navegação offline disponível inclui Home, Acervo local e Leitor EPUB.
- Arquivos EPUB e dados locais permanecem no dispositivo, conforme os recursos implementados no app.

Não configure `API_BASE_URL`, `SUPABASE_URL` ou `SUPABASE_PUBLISHABLE_KEY` para executar esse modo.

## Limites atuais do modo offline

Esta é uma versão de desenvolvimento para uso local. Recursos que dependem de servidor ou de sessão autenticada — por exemplo, sincronização entre dispositivos, social, empréstimos vinculados à conta, premium e operações remotas do catálogo — não ficam disponíveis no modo offline. O código dessas funcionalidades continua incluído no projeto, mas não significa que todos esses módulos tenham armazenamento local equivalente.

## Compilação Android

A workflow **APK Android - dev-off e exportação** gera:

- APK debug para instalação e teste no Android.
- ZIP do projeto completo nesta branch, sem a pasta interna `.git`.

Os dois arquivos são publicados como artefatos do GitHub Actions.
