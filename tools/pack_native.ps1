# Sync mobile/ web assets into native/www, then create Capacitor projects when possible.
# Usage:
#   powershell -ExecutionPolicy Bypass -File tools\pack_native.ps1 -SyncOnly
#   powershell -ExecutionPolicy Bypass -File tools\pack_native.ps1
param(
    [switch]$SyncOnly,
    [ValidateSet('both', 'android', 'ios')]
    [string]$Platform = 'both'
)

$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$src = Join-Path $root 'mobile'
$dst = Join-Path $root 'native\www'

Write-Host "[1/5] sync assets: $src -> $dst"
if (Test-Path $dst) { Remove-Item -Recurse -Force $dst }
New-Item -ItemType Directory -Force -Path $dst | Out-Null

$include = @('index.html', 'ziwei.js', 'kb.js', 'patterns.js', 'topics.js', 'teachers.js', 'lectures.js', 'extra.js', 'app.js', 'share.js',
             'manifest.webmanifest', 'sw.js', 'icon-180.png', 'icon-512.png')
foreach ($f in $include) {
    $p = Join-Path $src $f
    if (-not (Test-Path $p)) { throw "missing $f (run build_kb_js.py first)" }
    Copy-Item $p $dst
}
$kb = ((Get-ChildItem $dst | Measure-Object Length -Sum).Sum / 1KB)
Write-Host ("      copied {0} files, {1:N0} KB" -f $include.Count, $kb)

if ($SyncOnly) { Write-Host 'done (sync only)'; exit 0 }

Write-Host '[2/5] check node'
$node = (Get-Command node).Source
$ver = & $node -v
Write-Host "      node $ver"
if ([int]($ver.TrimStart('v').Split('.')[0]) -lt 18) { throw 'Capacitor 6 needs Node 18+' }

Push-Location (Join-Path $root 'native')
try {
    Write-Host '[3/5] npm install'
    & npm install --no-audit --no-fund
    if ($LASTEXITCODE -ne 0) { throw 'npm install failed (network required)' }

    Write-Host '[4/5] create native projects'
    if ($Platform -in @('both', 'android')) {
        if (-not (Test-Path 'android')) { & npx cap add android }
    }
    if ($Platform -in @('both', 'ios')) {
        if (-not (Test-Path 'ios')) { & npx cap add ios }
    }

    Write-Host '[5/5] cap sync'
    & npx cap sync
}
finally {
    Pop-Location
}

Write-Host ''
Write-Host 'Next:'
Write-Host '  Android: npx cap open android   (Android Studio + JDK 17)'
Write-Host '  iOS    : npx cap open ios       (macOS + Xcode 15 + CocoaPods)'
