# Login com Google — configuração de ambiente

O cliente Flutter inicia OAuth com Google por meio do Supabase Auth. O aplicativo não recebe nem armazena o segredo OAuth do Google; a troca de código e a validação da identidade ficam sob responsabilidade do Supabase.

## Configuração necessária no Supabase

1. No Google Cloud Console, crie um OAuth Client ID do tipo Web e configure a tela de consentimento.
2. Em **Authorized redirect URIs** do cliente Google, informe o callback do Supabase:
   `https://<PROJECT_REF>.supabase.co/auth/v1/callback`.
3. No Supabase Dashboard, abra **Authentication → Providers → Google**, habilite o provedor e informe o Client ID e o Client Secret obtidos no Google Cloud.
4. Em **Authentication → URL Configuration → Redirect URLs**, permita:
   - `app.meuacervo://auth/callback` para Android;
   - a origem HTTPS exata de cada ambiente Web publicado (por exemplo, `https://app.exemplo.com/**`, ajustando a regra ao domínio real).
5. Não use curingas amplos em produção. Cadastre somente origens controladas pelo projeto.

## Cliente

- Android usa `app.meuacervo://auth/callback`, registrado no `AndroidManifest.xml`.
- Web usa a origem atual (`Uri.base.origin`); ela precisa constar na allow-list do Supabase.
- `AUTH_GOOGLE_REDIRECT` permite sobrescrever o deep link Android em builds de homologação, se necessário.
- O fluxo é iniciado por `SessionController.signInWithGoogle()`. A sessão final continua sendo observada pelo listener de autenticação já usado pelo roteador.

Exemplo de build Android com URI alternativa:

```powershell
flutter build apk --release --dart-define=AUTH_GOOGLE_REDIRECT=app.meuacervo://auth/callback
```

## Critérios de homologação

- Testar OAuth Android em instalação limpa e em instalação atualizada.
- Testar login e cancelamento do consentimento.
- Confirmar retorno ao aplicativo, sessão persistida e redirecionamento para a rota solicitada.
- Confirmar que o usuário visitante continua com o acervo local intacto após autenticar.
- Testar logout e login com outra conta; nenhum dado local deve ser associado à conta errada.
- Testar a origem Web publicada e o retorno de OAuth em janela normal e privada.

## Estado desta entrega

A tela, o método Supabase OAuth e o deep link Android estão implementados. O provedor Google no painel Supabase/Google Cloud e as URLs de produção não são configurados pelo código versionado e precisam ser cadastrados no ambiente. Até a homologação acima, o botão deve ser considerado preparado, não certificado em produção.
