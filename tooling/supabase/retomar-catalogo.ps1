param(
    [Parameter(Mandatory = $true)]
    [ValidatePattern('^[a-z0-9]{20}$')]
    [string]$ProjectRef
)

$ErrorActionPreference = 'Stop'
$root = (Resolve-Path (Join-Path $PSScriptRoot '..\..')).Path
Push-Location $root
try {
    $refFile = '.\supabase\.temp\project-ref'
    if (-not (Test-Path $refFile) -or (Get-Content $refFile -Raw).Trim() -cne $ProjectRef) {
        throw 'A referencia informada precisa coincidir com o projeto vinculado por supabase link.'
    }

    $version = (Get-Content .\.supabase-version -Raw).Trim()
    $file = (Resolve-Path '.\supabase\migrations\20261127000100_catalog_and_collection.sql').Path
    $original = [System.IO.File]::ReadAllBytes($file)
    $sql = [System.IO.File]::ReadAllText($file)
    $statement = 'create role meu_acervo_api nologin nobypassrls;'
    if (-not $sql.StartsWith($statement, [System.StringComparison]::Ordinal)) {
        throw 'A instrucao original da migracao nao foi encontrada. Nenhum arquivo foi alterado.'
    }

    $guard = @'
do $$
declare
  existing pg_catalog.pg_roles%rowtype;
begin
  select * into existing from pg_catalog.pg_roles where rolname = 'meu_acervo_api';
  if not found then
    create role meu_acervo_api nologin nobypassrls;
  elsif existing.rolcanlogin or existing.rolbypassrls or existing.rolsuper
     or existing.rolcreatedb or existing.rolcreaterole or existing.rolreplication then
    raise exception 'O papel meu_acervo_api tem atributos incompatíveis.';
  end if;
end
$$;
'@
    try {
        [System.IO.File]::WriteAllText($file, $guard + $sql.Substring($statement.Length))
        & npx.cmd --yes "supabase@$version" db push --linked
        if ($LASTEXITCODE -ne 0) {
            throw 'O push foi interrompido. Confira a mensagem do Supabase antes de repetir.'
        }
    } finally {
        [System.IO.File]::WriteAllBytes($file, $original)
    }

    & npx.cmd --yes "supabase@$version" migration list --linked
    if ($LASTEXITCODE -ne 0) {
        throw 'Nao foi possivel conferir o historico remoto.'
    }
} finally {
    Pop-Location
}
