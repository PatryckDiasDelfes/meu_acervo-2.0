$ErrorActionPreference = 'Stop'
$root = (Resolve-Path (Join-Path $PSScriptRoot '..\\..')).Path
Push-Location $root
try {
    $version = (Get-Content '.supabase-version' -Raw).Trim()
    & npx.cmd --yes "supabase@$version" status
    if ($LASTEXITCODE -ne 0) {
        throw 'Não foi possível consultar o status do Supabase local.'
    }
}
finally {
    Pop-Location
}
