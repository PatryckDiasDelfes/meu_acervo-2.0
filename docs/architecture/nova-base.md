# Nova base do Meu Acervo

A interface do PR #6 serve de base e mantém Flutter, NestJS e Supabase.
A primeira entrega cobre login, busca no catálogo e cadastro de exemplar, com
verificação Web e APK de homologação. O Documento Mestre continua orientando as
decisões de produto.

## Diagnóstico e correções

- A auditoria da API apontou uma vulnerabilidade crítica em uma dependência
  transitiva de desenvolvimento. O lockfile foi atualizado e o CI mantém a auditoria.
- O pgTAP interrompia os testes antes de executar as transações por falta de
  permissão para assumir o papel da API. O CI concede essa associação somente
  no banco local descartável, antes de executar a suíte.
- Duas integrações Web da Vercel reportaram falhas no PR #6. O build Web agora
  recebe configuração fictícia no CI para compilar o aplicativo completo e usa
  o mesmo script da Vercel. O log da Vercel continua necessário para confirmar
  a causa de cada falha remota.
- No endereço Web relatado, a chamada preflight do catálogo falhou com HTTP
  404 e sem o cabeçalho de origem autorizada. Isso impede a leitura no navegador.
  A busca já distingue catálogo vazio de erro e permite repetir a consulta.
- O workflow Android compilava o APK sem enviá-lo aos Artifacts e sem passar
  os parâmetros do aplicativo. O workflow agora publica o APK de homologação.

## Homologação hospedada

1. Use um projeto Supabase de teste com dados fictícios. Aplique as migrações
   seguindo o [guia do banco](../../READ.ME.Banco). Separe os ambientes de
   homologação e produção.
2. Configure dois projetos Vercel conectados ao novo repositório. Use
   `apps/api` para a API NestJS e `apps/client` para o Web Flutter. No projeto
   Web, permita arquivos fora do diretório raiz para ler a versão de Flutter.
   O arquivo `apps/client/vercel.json` define o comando e a saída.
3. Configure `DATABASE_URL`, `SUPABASE_URL` e `CLIENT_ORIGINS` no projeto
   da API. Em `CLIENT_ORIGINS`, inclua o endereço HTTPS estável do Web, sem
   barra final. No Web, configure `SUPABASE_URL`,
   `SUPABASE_PUBLISHABLE_KEY` e `API_BASE_URL` para o ambiente correspondente.
   Habilite as variáveis também em Preview se for usar prévias.
4. Verifique os endereços reais antes de testar com uma conta fictícia.

   ```sh
   node tooling/check-deploy.mjs https://api.example.test https://web.example.test
   ```

5. Crie as três variáveis públicas do cliente em **GitHub → Settings →
   Secrets and variables → Actions → Variables**. Execute **Builds
   nativos** e baixe **meu-acervo-android-homologacao** em **Artifacts**.
6. No navegador e no APK, entre com uma conta de teste, busque uma edição
   conhecida e adicione um exemplar. Confira se ele continua visível após
   sair e entrar na conta. Valide também uma consulta sem resultados.

Credenciais do banco e chaves de servidor ficam nas configurações privadas
da API. A chave pública do Supabase e as URLs são incorporadas ao cliente.
Troque a senha do login do banco que foi compartilhada e configure a nova
conexão na API antes de publicar.
