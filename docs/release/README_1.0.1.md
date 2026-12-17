# Preparação de lançamento — Meu Acervo 1.0.1

**Data da revisão:** 15/12/2026  
**Branch:** `fix/v1.0.1-estabilidade-performance`  
**PR:** [#37](https://github.com/PatryckDiasDelfes/meu_acervo-2.0/pull/37)  
**Plataformas desta entrega:** Android e Web.

## Alterações preparatórias incluídas

- Versão do cliente alinhada para `1.0.1+11` (`versionName=1.0.1`, `versionCode=11`).
- CI compila APK Debug, Android App Bundle Release e Flutter Web Release.
- O APK Debug de homologação é publicado como artefato do workflow por 14 dias, com o nome `meu-acervo-1.0.1-debug-apk`, somente depois de testes e builds aprovados; usar apenas para instalação de teste, não como pacote de distribuição.
- A compilação Release da CI é intencionalmente **sem assinatura**.
- A configuração Gradle não usa mais a chave pública de debug para assinar artefatos Release.
- A assinatura Release só é ativada quando os quatro valores abaixo estão presentes no ambiente de build:
  - `ANDROID_KEYSTORE_PATH`
  - `ANDROID_KEYSTORE_PASSWORD`
  - `ANDROID_KEY_ALIAS`
  - `ANDROID_KEY_PASSWORD`
- Se parte das variáveis estiver configurada e outra parte faltar, o build falha explicitamente. O keystore não deve ser commitado no repositório.

## Checklist de pré-publicação

### Código e CI

- [ ] CI verde no commit que será publicado.
- [ ] Build Android App Bundle Release concluído.
- [ ] Build Web Release concluído e publicado em ambiente de homologação.
- [ ] Dependências revisadas; auditoria de dependências da API aprovada.
- [ ] OpenAPI regenerado e consistente com a API.
- [ ] Migrações revisadas em ordem e testadas em banco descartável.
- [ ] Segredos verificados no histórico do Git.

### Banco e API hospedados

- [x] Aplicar no Supabase hospedado as migrations `20261215174248_imported_copy_payloads.sql` e `20261215174253_social_featured_works.sql` (versões registradas pelo Supabase).
- [x] Verificar existência das tabelas, chaves estrangeiras, RLS habilitado, políticas e grants para `meu_acervo_api`.
- [x] Validar isolamento entre duas contas no fluxo autenticado da API e nos testes pgTAP usando `meu_acervo_api` em banco descartável do CI.
- [x] Confirmar `GET /health/ready` no ambiente integrado local e validar no banco hospedado todos os privilégios exigidos pelo readiness check (`ready = true`).
- [x] Executar smoke tests autenticados para catálogo, acervo, sincronização, exportação, incorporação de acervo visitante e livros em destaque.
- [ ] Implantar a versão da API compatível com as migrations, após aprovação final do PR e preparação de produção.

**Estado desta revisão:** as duas migrations foram aplicadas no projeto Supabase `meu_acervo` da organização `meu_acervo_v2`, nas versões `20261215174248` e `20261215174253`. A estrutura, as políticas RLS e os grants foram conferidos no banco hospedado. No CI descartável, pgTAP confirmou as políticas das duas tabelas; a suíte autenticada com duas contas confirmou isolamento, importação de payloads e livros em destaque. O Docker de integração foi alinhado aos nomes de migration e o fluxo integrado passou. O readiness local passou e os privilégios exigidos foram confirmados no banco hospedado. Execução CI de referência: `49609322628` (HEAD `2f31f57`). O deploy continua bloqueado até revisão/merge autorizado e preparação de produção.

### Android físico

- [ ] Instalar em aparelho sem versão anterior e validar primeiro acesso.
- [ ] Atualizar uma instalação existente sem perder banco local, arquivos EPUB, capas, preferências e sessão.
- [ ] Testar modo offline, retorno da rede, retomada de sincronização e recuperação de backup.
- [ ] Testar leitor EPUB, câmera/ISBN, seleção de arquivos, notificações e links de recuperação.
- [ ] Medir memória, fluidez, aquecimento e bateria em uso prolongado.
- [ ] Repetir em um segundo aparelho com versão diferente do Android.
- [ ] Gerar e verificar AAB assinado com o keystore de produção fora do repositório.

### Web real

- [ ] Validar carregamento, login/recuperação e rotas após atualização.
- [ ] Validar acervo, busca, catálogo, capas, social, empréstimos e responsividade.
- [ ] Validar EPUB com iframe, seleção, sumário, notas, paginação e rolagem.
- [ ] Confirmar hospedagem com HTTPS, base path correto e política de cache adequada.

### Operação e privacidade

- [ ] Confirmar URLs e chaves públicas de produção; nenhuma chave administrativa no cliente.
- [ ] Confirmar política de backup e procedimento de restauração do banco.
- [ ] Confirmar monitoramento de erros da API e alertas operacionais.
- [ ] Validar exclusão, bloqueio, privacidade e isolamento de dados entre contas.
- [ ] Preparar notas de versão e procedimento de rollback compatível com migrations aditivas.

## Estado conhecido no início desta preparação

- PR #37 continua aberta em Draft; não foi mesclada.
- A execução `49583191349` passou em API, Flutter tests, integração de catálogo/acervo, Supabase e secrets, mas falhou no AAB Release por classes de scripts ML Kit ausentes no R8. A dependência nativa dos quatro pacotes de scripts foi adicionada; a nova execução ainda precisa confirmar a correção.
- Build Release assinado ainda depende do keystore e dos segredos de produção.
- A aplicação da migration hospedada, os testes em dois aparelhos físicos e a homologação Web real continuam pendentes.
- Não considerar o produto pronto para publicação apenas porque a CI está verde.
