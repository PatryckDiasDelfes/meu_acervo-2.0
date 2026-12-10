$ErrorActionPreference = 'Stop'
$root = (Resolve-Path (Join-Path $PSScriptRoot '..\\..')).Path
Push-Location $root
try {
    $version = (Get-Content '.supabase-version' -Raw).Trim()
    & npx.cmd --yes "supabase@$version" stop
    if ($LASTEXITCODE -ne 0) {
        throw 'Não foi possível parar o Supabase local.'
    }
    Write-Host 'Supabase local parado. Os dados persistidos foram preservados.' -ForegroundColor Green
}
finally {
    Pop-Location
}
