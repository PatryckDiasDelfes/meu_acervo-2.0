$ErrorActionPreference = 'Stop'
$confirmation = Read-Host 'Isso apagará os dados do banco LOCAL e reaplicará migrations + seed. Digite RESET LOCAL para continuar'
if ($confirmation -cne 'RESET LOCAL') {
    Write-Host 'Operação cancelada. Nenhum dado foi alterado.' -ForegroundColor Yellow
    exit 0
}

$root = (Resolve-Path (Join-Path $PSScriptRoot '..\\..')).Path
Push-Location $root
try {
    $version = (Get-Content '.supabase-version' -Raw).Trim()
    & npx.cmd --yes "supabase@$version" db reset
    if ($LASTEXITCODE -ne 0) {
        throw 'O reset local falhou. Consulte o erro do Supabase CLI.'
    }
    Write-Host 'Banco local recriado com as migrations e o seed de desenvolvimento.' -ForegroundColor Green
}
finally {
    Pop-Location
}
