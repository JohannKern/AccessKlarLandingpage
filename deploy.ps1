<#
.SYNOPSIS
    Deployt die statische Landingpage nach Cloudflare Pages.

.PARAMETER DryRun
    Prueft Dateien, CLI und Anmeldung, ohne etwas hochzuladen.

.PARAMETER SkipSmokeTest
    Ueberspringt die HTTP-200-Pruefung nach dem Deployment.

.PARAMETER Help
    Zeigt diese Hilfe an.

.EXAMPLE
    .\deploy.ps1
    .\deploy.ps1 -DryRun
    .\deploy.ps1 -SkipSmokeTest
#>
[CmdletBinding()]
param(
    [switch]$DryRun,
    [switch]$SkipSmokeTest,
    [switch]$Help
)

Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

$ProjectName = "accessklar-landingpage"
$ProductionBranch = "main"
$ScriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path

function Show-Usage {
    @"
Cloudflare-Pages-Deployment fuer die AccessAnalyzer-Landingpage

Projekt:  $ProjectName
Ordner:   $ScriptDir

Aufruf:
  .\deploy.ps1                 Dateien pruefen, deployen, Smoke-Test ausfuehren
  .\deploy.ps1 -DryRun         Nur pruefen, nichts hochladen
  .\deploy.ps1 -SkipSmokeTest  Deployment ohne anschliessende HTTP-Pruefung
  .\deploy.ps1 -Help           Diese Hilfe anzeigen

Anmeldung (eine der beiden Varianten genuegt):
  1. OAuth-Login:  npx wrangler login
  2. API-Token:    CLOUDFLARE_API_TOKEN und CLOUDFLARE_ACCOUNT_ID als
                   Umgebungsvariablen setzen. Tokens niemals in Dateien ablegen.

Wiederholbar: Das Skript kann fuer jedes spaetere Update unveraendert erneut
ausgefuehrt werden.
"@
}

function Fail {
    param([string]$Message)
    Write-Host ""
    Write-Host "FEHLER: $Message" -ForegroundColor Red
    Write-Host ""
    exit 1
}

function Remove-AnsiCodes {
    param([string]$Text)
    $withoutOsc = [regex]::Replace($Text, "\x1B\][^\x07\x1B]*(?:\x07|\x1B\\)", "")
    return [regex]::Replace($withoutOsc, "\x1B\[[0-9;?]*[ -/]*[@-~]", "")
}

function Invoke-Wrangler {
    param([string[]]$WranglerArgs)
    $previous = $ErrorActionPreference
    $ErrorActionPreference = "Continue"
    try {
        $raw = & npx --yes wrangler @WranglerArgs 2>&1
        $exitCode = $LASTEXITCODE
        $lines = @($raw | ForEach-Object { Remove-AnsiCodes ($_.ToString()) })
    } finally {
        $ErrorActionPreference = $previous
    }
    return [pscustomobject]@{
        ExitCode = $exitCode
        Output   = ($lines -join [Environment]::NewLine)
        Lines    = $lines
    }
}

function Test-Http200 {
    param([string]$Url)
    $lastStatus = "keine Antwort"
    for ($attempt = 1; $attempt -le 8; $attempt++) {
        try {
            $response = Invoke-WebRequest -Uri $Url -Method Get -UseBasicParsing -MaximumRedirection 5 -TimeoutSec 20
            if ([int]$response.StatusCode -eq 200) {
                Write-Host "  OK  $Url -> HTTP 200"
                return $true
            }
            $lastStatus = "HTTP $([int]$response.StatusCode)"
        } catch {
            if ($_.Exception.Response -and $_.Exception.Response.StatusCode) {
                $lastStatus = "HTTP $([int]$_.Exception.Response.StatusCode)"
            } else {
                $lastStatus = $_.Exception.Message
            }
        }
        if ($attempt -lt 8) { Start-Sleep -Seconds 3 }
    }
    Write-Host "  FEHLER  $Url -> $lastStatus" -ForegroundColor Red
    return $false
}

if ($Help) {
    Show-Usage
    exit 0
}

Push-Location $ScriptDir
try {
    Write-Host "Cloudflare-Pages-Deployment: $ProjectName"
    Write-Host "Quellordner: $ScriptDir"

    if (-not (Get-Command npx -ErrorAction SilentlyContinue)) {
        Fail "Node.js/npx wurde nicht gefunden. Bitte Node.js installieren und die Konsole neu starten."
    }

    $requiredFiles = @("index.html", "impressum.html", "datenschutz.html", "style.css", "demo.js", "_headers", "wrangler.toml")
    $missing = @($requiredFiles | Where-Object { -not (Test-Path (Join-Path $ScriptDir $_)) })
    if ($missing.Count -gt 0) {
        Fail "Folgende Dateien fehlen in $ScriptDir`: $($missing -join ', ')"
    }

    $configText = Get-Content (Join-Path $ScriptDir "wrangler.toml") -Raw -Encoding UTF8
    if ($configText -notmatch ('name\s*=\s*"' + [regex]::Escape($ProjectName) + '"')) {
        Fail "wrangler.toml enthaelt nicht den erwarteten Projektnamen '$ProjectName'."
    }

    $token = [Environment]::GetEnvironmentVariable("CLOUDFLARE_API_TOKEN")
    $accountId = [Environment]::GetEnvironmentVariable("CLOUDFLARE_ACCOUNT_ID")

    if (-not [string]::IsNullOrWhiteSpace($token)) {
        if ([string]::IsNullOrWhiteSpace($accountId)) {
            Fail "CLOUDFLARE_API_TOKEN ist gesetzt, aber CLOUDFLARE_ACCOUNT_ID fehlt. Bitte beide Umgebungsvariablen setzen."
        }
        Write-Host "Anmeldung: API-Token aus Umgebungsvariablen (CLOUDFLARE_API_TOKEN + CLOUDFLARE_ACCOUNT_ID)."
    } else {
        Write-Host "Anmeldung: keine API-Token-Variablen gesetzt, pruefe gespeicherte Wrangler-Anmeldung ..."
    }

    $whoami = Invoke-Wrangler @("whoami")
    if ($whoami.ExitCode -ne 0 -or $whoami.Output -notmatch "logged in") {
        Write-Host $whoami.Output
        Fail @"
Keine gueltige Cloudflare-Anmeldung gefunden.
Bitte zuerst eine der folgenden Varianten einrichten:
  1. OAuth-Login:   npx wrangler login
  2. API-Token:     `$env:CLOUDFLARE_API_TOKEN  = "<API-Token>"
                    `$env:CLOUDFLARE_ACCOUNT_ID = "<Account-ID>"
Die Anmeldedaten ausschliesslich in der Umgebung bzw. im Wrangler-Login speichern, niemals in Dateien oder Git.
"@
    }
    Write-Host "Cloudflare-Anmeldung ist gueltig."

    $projects = Invoke-Wrangler @("pages", "project", "list")
    if ($projects.ExitCode -ne 0) {
        Write-Host $projects.Output
        Fail "Cloudflare-Pages-Projekte konnten nicht abgefragt werden."
    }
    $projectExists = $projects.Output -match ('(^|\s)' + [regex]::Escape($ProjectName) + '(\s|$)')

    if (-not $projectExists) {
        if ($DryRun) {
            Write-Host "[Dry-Run] Projekt '$ProjectName' existiert noch nicht und wuerde angelegt."
        } else {
            Write-Host "Projekt '$ProjectName' existiert noch nicht, wird angelegt ..."
            $create = Invoke-Wrangler @("pages", "project", "create", $ProjectName, "--production-branch", $ProductionBranch)
            if ($create.ExitCode -ne 0) {
                Write-Host $create.Output
                Fail "Cloudflare-Pages-Projekt '$ProjectName' konnte nicht angelegt werden."
            }
        }
    } else {
        Write-Host "Cloudflare-Pages-Projekt '$ProjectName' gefunden."
    }

    if ($DryRun) {
        Write-Host ""
        Write-Host "[Dry-Run] Es wird nichts hochgeladen. Ausgefuehrt wuerde:"
        Write-Host "  oeffentliche Dateien nach .deploy kopieren"
        Write-Host "  npx wrangler pages deploy .deploy --project-name $ProjectName --branch $ProductionBranch --commit-dirty=true"
        Write-Host "Dry-Run erfolgreich."
        exit 0
    }

    $stagingDir = Join-Path $ScriptDir ".deploy"
    if (Test-Path $stagingDir) {
        Remove-Item -LiteralPath $stagingDir -Recurse -Force
    }
    New-Item -ItemType Directory -Path $stagingDir | Out-Null
    $excludedEntries = @("wrangler.toml", "deploy.ps1", "deploy.sh", "README.md", "package.json", ".gitignore", ".deploy", ".wrangler", "node_modules")
    try {
        Get-ChildItem -LiteralPath $ScriptDir -Force | Where-Object { $excludedEntries -notcontains $_.Name } | ForEach-Object {
            Copy-Item -LiteralPath $_.FullName -Destination $stagingDir -Recurse -Force
        }

        Write-Host ""
        Write-Host "Lade Landingpage hoch ..."
        $deploy = Invoke-Wrangler @("pages", "deploy", ".deploy", "--project-name", $ProjectName, "--branch", $ProductionBranch, "--commit-dirty=true")
        Write-Host $deploy.Output
        if ($deploy.ExitCode -ne 0) {
            Fail "Deployment fehlgeschlagen (Exit-Code $($deploy.ExitCode))."
        }
    } finally {
        if (Test-Path $stagingDir) {
            Remove-Item -LiteralPath $stagingDir -Recurse -Force -ErrorAction SilentlyContinue
        }
    }

    $matchedUrls = [regex]::Matches($deploy.Output, "https://[a-z0-9.-]+\.pages\.dev") | ForEach-Object { $_.Value } | Sort-Object -Unique
    $aliasUrl = "https://$ProjectName.pages.dev"
    $deploymentUrl = $matchedUrls | Where-Object { $_ -ne $aliasUrl } | Select-Object -First 1
    if (-not $deploymentUrl) { $deploymentUrl = $matchedUrls | Select-Object -First 1 }
    if (-not $deploymentUrl) { $deploymentUrl = $aliasUrl }

    Write-Host ""
    Write-Host "Deployment-URL: $deploymentUrl"
    Write-Host "Produktions-Alias: $aliasUrl"

    if (-not $SkipSmokeTest) {
        Write-Host ""
        Write-Host "Smoke-Test ..."
        $paths = @("/", "/impressum.html", "/datenschutz.html")
        $allOk = $true
        foreach ($path in $paths) {
            if (-not (Test-Http200 -Url ($deploymentUrl.TrimEnd("/") + $path))) {
                $allOk = $false
            }
        }
        if (-not $allOk) {
            Fail "Mindestens eine Seite war nicht mit HTTP 200 erreichbar."
        }
        Write-Host "Smoke-Test erfolgreich (HTTP 200 fuer /, /impressum.html, /datenschutz.html)."
    }

    Write-Host ""
    Write-Host "Fertig. Fuer spaetere Updates einfach erneut ausfuehren: .\deploy.ps1" -ForegroundColor Green
} finally {
    Pop-Location
}
