$ErrorActionPreference = 'Stop'
$root = (Resolve-Path (Join-Path $PSScriptRoot '../..')).Path
Push-Location $root
try {
    $versionFile = Join-Path $root '.supabase-version'
    if (-not (Test-Path $versionFile)) {
        throw 'Arquivo .supabase-version não encontrado.'
    }
    $version = (Get-Content $versionFile -Raw).Trim()
    if ($version -notmatch '^\d+\.\d+\.\d+$') {
        throw "Versão inválida em .supabase-version: $version"
    }
    if (-not (Get-Command docker -ErrorAction SilentlyContinue)) {
        throw 'Docker não encontrado. Instale o Docker Desktop e reinicie o terminal.'
    }
    & docker info *> $null
    if ($LASTEXITCODE -ne 0) {
        throw 'Docker está instalado, mas não está em execução. Abra o Docker Desktop e aguarde ficar pronto.'
    }
    if (-not (Get-Command npx.cmd -ErrorAction SilentlyContinue)) {
        throw 'npx.cmd não encontrado. Instale o Node.js indicado em .nvmrc.'
    }

    Write-Host "Iniciando Supabase CLI $version..." -ForegroundColor Cyan
    & npx.cmd --yes "supabase@$version" start
    if ($LASTEXITCODE -ne 0) {
        throw 'A inicialização do Supabase falhou. Leia o erro acima antes de tentar novamente.'
    }

    Write-Host ''
    Write-Host 'Supabase local iniciado. Confira URLs e chaves abaixo:' -ForegroundColor Green
    & npx.cmd --yes "supabase@$version" status
    if ($LASTEXITCODE -ne 0) {
        throw 'O Supabase iniciou, mas não foi possível consultar o status.'
    }
}
finally {
    Pop-Location
}
) {
        throw "Versão inválida em .supabase-version: $version"
    }
    if (-not (Get-Command docker -ErrorAction SilentlyContinue)) {
        throw 'Docker não encontrado. Instale o Docker Desktop e reinicie o terminal.'
    }
    & docker info *> $null
    if ($LASTEXITCODE -ne 0) {
        throw 'Docker está instalado, mas não está em execução. Abra o Docker Desktop e aguarde ficar pronto.'
    }
    if (-not (Get-Command npx.cmd -ErrorAction SilentlyContinue)) {
        throw 'npx.cmd não encontrado. Instale o Node.js indicado em .nvmrc.'
    }

    Write-Host "Iniciando Supabase CLI $version..." -ForegroundColor Cyan
    & npx.cmd --yes "supabase@$version" start
    if ($LASTEXITCODE -ne 0) {
        throw 'A inicialização do Supabase falhou. Leia o erro acima antes de tentar novamente.'
    }

    Write-Host ''
    Write-Host 'Supabase local iniciado. Confira URLs e chaves abaixo:' -ForegroundColor Green
    & npx.cmd --yes "supabase@$version" status
    if ($LASTEXITCODE -ne 0) {
        throw 'O Supabase iniciou, mas não foi possível consultar o status.'
    }
}
finally {
    Pop-Location
}
