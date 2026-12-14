# Ambiente local — Flutter, API e Supabase Auth

Este procedimento prepara o ambiente de desenvolvimento local no Windows
(PowerShell). O banco e o Auth locais usam dados fictícios; não conecte a
API de desenvolvimento ao banco de produção.

## Pré-requisitos

- Git.
- Node.js **24.22.3** (versão registrada em `.nvmrc`).
- Docker Desktop iniciado, com suporte a Docker Compose v2.
- Flutter/Dart compatíveis com a restrição de `apps/client/pubspec.yaml`
  (SDK Dart `^3.14.0`).

O Compose local executa PostgreSQL 17, Supabase Auth (GoTrue), Mailpit e um
gateway Nginx. A API NestJS conecta diretamente ao PostgreSQL usando o
login restrito `meu_acervo_backend`. O Flutter usa o endpoint Auth local e
consome a API NestJS. Não é necessário configurar uma chave `service_role`
no aplicativo.

## 1. Preparar e iniciar os serviços

Na raiz do repositório, execute:

```powershell
node --version
docker compose version
node tooling/dev/create-env.mjs
docker compose -f tooling/dev/compose.yaml up -d
```

O gerador cria `tooling/dev/.env` uma única vez, com senhas aleatórias
para PostgreSQL, Auth, API e um segredo JWT local e uma chave anon JWT assinada para autenticar no GoTrue local. O arquivo é ignorado pelo
Git. Não o envie em commits, prints ou mensagens. Se ele já existir, o
gerador não sobrescreve as credenciais.

Aguarde os serviços e confirme o Auth:

```powershell
curl.exe --fail --retry 30 --retry-all-errors --retry-delay 2 http://127.0.0.1:55421/auth/v1/health
```

O banco aplica os SQLs montados em `docker-entrypoint-initdb.d` apenas na
primeira criação do volume. Se o volume já existir, não o apague para
"forçar" as migrations: use o procedimento de atualização descrito em
[API e banco](../../READ.ME.Banco), que preserva os dados.

Painéis locais:
- Supabase Auth (via gateway): `http://127.0.0.1:55421/auth/v1`
- Mailpit: `http://127.0.0.1:55424`
- PostgreSQL: `127.0.0.1:55432`

## 2. Instalar e iniciar a API

Em outro terminal PowerShell, na raiz:

```powershell
npm --prefix apps/api ci
npm --prefix apps/api run build
node --env-file=tooling/dev/.env apps/api/dist/main.js
```

A API fica em `http://127.0.0.1:3000`. Em um terceiro terminal, valide
as duas verificações:

```powershell
curl.exe --fail http://127.0.0.1:3000/health
curl.exe --fail http://127.0.0.1:3000/health/ready
```

`/health` verifica o processo HTTP. `/health/ready` verifica o acesso ao
PostgreSQL, o papel `meu_acervo_api` e os grants exigidos pela aplicação.
Não considere a API pronta se a segunda rota não retornar `{"status":"ok"}`.

## 3. Executar Flutter

O ambiente local disponibiliza os valores públicos necessários em
`tooling/dev/.env`. Leia-os no PowerShell e passe-os como `--dart-define`.
Conecte um único Android por USB, ative a depuração USB e autorize o
computador. Com o Android SDK Platform-Tools no PATH, execute na raiz
do repositório. O encaminhamento por USB permite manter os serviços locais
restritos ao próprio computador.

```powershell
$envFile = Get-Content tooling/dev/.env
$envMap = @{}
foreach ($line in $envFile) {
  if ($line -match '^([^#=]+)=(.*)$') { $envMap[$matches[1]] = $matches[2] }
}
adb reverse tcp:55421 tcp:55421
adb reverse tcp:3000 tcp:3000
Set-Location apps/client
flutter run -d (adb get-serialno) --dart-define="SUPABASE_URL=$($envMap.SUPABASE_URL)" --dart-define="SUPABASE_PUBLISHABLE_KEY=$($envMap.SUPABASE_PUBLISHABLE_KEY)" --dart-define="API_BASE_URL=http://127.0.0.1:3000"
Set-Location ../..
```

Como alternativa ao USB, para testar pela rede local, substitua `127.0.0.1` pelo IP LAN do computador
tanto em `SUPABASE_URL` quanto em `API_BASE_URL`. O telefone e o computador
precisam estar na mesma rede, e o firewall deve permitir as portas 55421 e
3000. O serviço Compose está vinculado a loopback por padrão; para teste em
dispositivo físico, altere conscientemente os mapeamentos para a interface
LAN e restrinja o acesso pelo firewall. Não exponha esses serviços à internet.

## 4. Testes de integração

Com os serviços locais ativos, execute:

```powershell
npm --prefix apps/api run lint
npm --prefix apps/api run typecheck
$envFile = Get-Content tooling/dev/.env
foreach ($line in $envFile) {
  if ($line -match '^([^#=]+)=(.*)$') { Set-Item -Path "Env:$($matches[1])" -Value $matches[2] }
}
$env:TEST_LIVE_AUTH = '1'
npm --prefix apps/api test
```

Use contas de teste criadas no Auth local. O ambiente local ativa confirmação
automática de e-mail apenas para desenvolvimento. Os e-mails de recuperação
podem ser inspecionados no Mailpit.

## 5. Configurar o Supabase hospedado posteriormente

A configuração remota é uma etapa separada. Antes de aplicar qualquer
migration, confirme o Project Ref, faça backup, confira o histórico remoto
e revise a prévia:

```powershell
supabase login
supabase link --project-ref SEU_PROJECT_REF
supabase migration list --linked
supabase db push --linked --dry-run
```

Só aplique `supabase db push --linked` depois de confirmar que o projeto
é o correto, que não há divergências não reconciliadas e que a prévia contém
exclusivamente as migrations esperadas. Nunca use `db reset` no projeto
hospedado. Consulte [API e banco](../../READ.ME.Banco) para provisionar o
login dedicado da API, configurar TLS, Storage privado e as variáveis de
deploy.

## Variáveis e segredos

| Variável | Destino | Observação |
|---|---|---|
| `SUPABASE_URL` | Flutter e API | URL do Auth do mesmo ambiente. |
| `SUPABASE_PUBLISHABLE_KEY` | Flutter | No Compose local, chave anon JWT assinada pelo segredo local; no Supabase hospedado, chave publishable do projeto. Nunca use `service_role`. |
| `API_BASE_URL` | Flutter | URL base da API NestJS. |
| `SUPABASE_JWT_SECRET` | API/Auth local | Segredo HS256 local; nunca vai ao Flutter. |
| `DATABASE_URL` | API | URI PostgreSQL do login restrito `meu_acervo_backend`. |
| `DATABASE_SSL_CA` | API hospedada | CA PEM do PostgreSQL quando exigida pelo provedor. |
| `SUPABASE_STORAGE_SERVICE_ROLE_KEY` | API hospedada | Somente servidor, se Storage privado for habilitado. |

Não coloque credenciais de banco, JWT secret, service-role ou tokens de
provedores em `--dart-define`, no APK ou no repositório.
