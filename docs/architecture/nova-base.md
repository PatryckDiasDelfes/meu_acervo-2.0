# Homologação Android

A primeira entrega do Meu Acervo 2.0 é o aplicativo Flutter para Android,
com a interface do PR #6. O Supabase hospedado fornece autenticação e
PostgreSQL. O aplicativo consulta a API NestJS hospedada.

## Gerar o APK

1. Configure as migrações e a API de homologação conforme o
   [guia do banco](../../READ.ME.Banco). Use dados fictícios nessa etapa.
2. No GitHub, em **Settings → Secrets and variables → Actions → Variables**,
   cadastre `SUPABASE_URL`, `SUPABASE_PUBLISHABLE_KEY` e `API_BASE_URL`.
   Os endereços devem ser HTTPS e a chave pública começa com `sb_publishable_`.
3. Em **Actions → APK Android**, selecione **Run workflow**. Ao concluir,
   baixe **meu-acervo-android-homologacao** em **Artifacts**, extraia o
   `app-debug.apk` e instale no celular.
4. Entre com uma conta fictícia, busque uma edição, adicione um exemplar
   e registre páginas. Feche e reabra o aplicativo para conferir os dados.

Credenciais do PostgreSQL e chaves privadas ficam nas configurações da API.

A biblioteca EPUB usa armazenamento local separado por conta. Livros
importados na versão que compartilhava uma biblioteca no aparelho precisam
ser importados novamente pelo arquivo original. A atualização preserva os
dados antigos no aparelho porque o formato anterior não registrava o dono
de cada arquivo e posição de leitura.
