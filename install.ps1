$ErrorActionPreference = "Stop"

# One-line Windows installer for Vodka Legacy v0.9.2-a Vega64/GCN5 Edition (r4)
# Usage (PowerShell inside your Vodka folder):
#   irm https://raw.githubusercontent.com/vinsent0loy/vodka-legacy-vega64/main/install.ps1 | iex

$Target = (Get-Location).Path
$Url = "https://github.com/vinsent0loy/vodka-legacy-vega64/releases/download/v0.9.2-a-vega64-r4/vodka-092a-vega64-r4-portable-2027-01-02.zip"
$Ts = Get-Date -Format "yyyyMMdd_HHmmss"
$Tmp = Join-Path $env:TEMP "vodka-vega64-r4-$Ts"
$Zip = Join-Path $Tmp "release.zip"
$Out = Join-Path $Tmp "out"

New-Item -ItemType Directory -Force -Path $Tmp, $Out | Out-Null

try {
    Write-Host "[1/3] Backing up existing vodka.exe (data\ and mods\ are untouched)..."
    $Bkp = Join-Path $Target "backups\pre-vega64-r4-$Ts"
    New-Item -ItemType Directory -Force -Path $Bkp | Out-Null
    if (Test-Path (Join-Path $Target "vodka.exe")) {
        Copy-Item (Join-Path $Target "vodka.exe") $Bkp -Force
    }

    Write-Host "[2/3] Downloading portable release..."
    Invoke-WebRequest -Uri $Url -OutFile $Zip -UseBasicParsing

    Write-Host "[3/3] Extracting vodka.exe into $Target..."
    Expand-Archive -Path $Zip -DestinationPath $Out -Force
    Copy-Item (Join-Path $Out "vodka.exe") (Join-Path $Target "vodka.exe") -Force
    if (Test-Path (Join-Path $Out "profiles\gcn5-wave64-8g.env")) {
        New-Item -ItemType Directory -Force -Path (Join-Path $Target "profiles") | Out-Null
        Copy-Item (Join-Path $Out "profiles\gcn5-wave64-8g.env") (Join-Path $Target "profiles\gcn5-wave64-8g.env") -Force
    }

    Write-Host "Done! Backup saved to: $Bkp" -ForegroundColor Green
    Write-Host 'Next step (first run): .\vodka.exe prepare --pipelines "D:\Path\To\GTA VI\game_scarlett_master.exe"'
    Write-Host 'Launch game:           .\vodka.exe run --execute --console series-s --card-budget 6200 --stream-budget 240 "D:\Path\To\GTA VI\game_scarlett_master.exe"'
} finally {
    Remove-Item -Recurse -Force $Tmp -ErrorAction SilentlyContinue
}
