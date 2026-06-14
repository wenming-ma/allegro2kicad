param(
    [string]$RepoRoot = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path,
    [string]$PcbEnv = ''
)

$ErrorActionPreference = 'Stop'

if (-not $PcbEnv) {
    $PcbEnv = Join-Path $env:USERPROFILE 'pcbenv'
}

$source = Join-Path $RepoRoot 'skill'
$target = Join-Path $PcbEnv 'allegro2kicad'
$ilinit = Join-Path $PcbEnv 'allegro.ilinit'
$loadLine = 'loadi("allegro2kicad/allegro2kicad.il")'

if (-not (Test-Path -LiteralPath $source)) {
    throw "SKILL source directory not found: $source"
}

New-Item -ItemType Directory -Force -Path $target | Out-Null
Copy-Item -Path (Join-Path $source '*.il') -Destination $target -Force

if (Test-Path -LiteralPath $ilinit) {
    $content = Get-Content -LiteralPath $ilinit -Raw
    if ($content -notmatch [regex]::Escape($loadLine)) {
        Copy-Item -LiteralPath $ilinit -Destination "$ilinit.allegro2kicad.bak" -Force
        Add-Content -LiteralPath $ilinit -Value "`r`n$loadLine"
    }
} else {
    New-Item -ItemType Directory -Force -Path $PcbEnv | Out-Null
    Set-Content -LiteralPath $ilinit -Value $loadLine
}

Write-Host "Installed Allegro2KiCad SKILL plugin to $target"
Write-Host "Allegro startup file: $ilinit"
