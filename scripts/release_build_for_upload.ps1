$ErrorActionPreference = 'Stop'

function Step([string]$text) {
  Write-Host ""
  Write-Host "=== $text ===" -ForegroundColor Cyan
}

function RunStep([string]$description, [string]$command) {
  Step $description
  Write-Host "> $command" -ForegroundColor DarkGray
  Invoke-Expression $command
}

RunStep "1/5 Flutter-Abhaengigkeiten aktualisieren" "flutter pub get"

Step "2/5 Statische Analyse starten (Info-Warnungen sind erlaubt)"
Write-Host "> flutter analyze" -ForegroundColor DarkGray
flutter analyze
if ($LASTEXITCODE -ne 0) {
  Write-Host "Analyse meldet Warnungen/Hinweise. Build wird trotzdem fortgesetzt." -ForegroundColor Yellow
}

Step "3/5 Impressum-Angaben pruefen"
$legalFile = "legal/anbieter.json"
if (-not (Test-Path $legalFile)) {
  throw "$legalFile fehlt - ohne Anbieterangaben zeigt die App ein leeres Impressum."
}
$legal = Get-Content $legalFile -Raw -Encoding UTF8 | ConvertFrom-Json
$required = @(
  "LEGAL_PROVIDER_NAME",
  "LEGAL_PROVIDER_ADDRESS",
  "LEGAL_PROVIDER_EMAIL",
  "LEGAL_PROVIDER_PHONE",
  "LEGAL_CONTENT_RESPONSIBLE"
)
$missing = $required | Where-Object {
  $value = $legal.$_
  [string]::IsNullOrWhiteSpace($value) -or $value -eq "NICHT KONFIGURIERT"
}
$optionalPlaceholders = $legal.PSObject.Properties |
  Where-Object { $_.Value -eq "NICHT KONFIGURIERT" -and $required -notcontains $_.Name } |
  ForEach-Object { $_.Name }
if ($missing) {
  throw "Pflichtangaben im Impressum fehlen in ${legalFile}: $($missing -join ', ')"
}
if ($optionalPlaceholders) {
  throw "In $legalFile stehen noch Platzhalter: $($optionalPlaceholders -join ', '). Trifft eine Angabe nicht zu, den Wert auf `"`" (leer) setzen."
}
Write-Host "Impressum vollstaendig." -ForegroundColor Green

$buildCommand = "flutter build appbundle --dart-define-from-file=$legalFile"
if ($env:REVENUECAT_API_KEY) {
  $buildCommand += " --dart-define=REVENUECAT_API_KEY=$env:REVENUECAT_API_KEY"
} else {
  Write-Host "Hinweis: REVENUECAT_API_KEY ist nicht gesetzt - Build nutzt den im Code hinterlegten Standard-Key." -ForegroundColor DarkGray
}
RunStep "4/5 Signiertes Android App Bundle bauen" $buildCommand

Step "5/5 Upload-Artefakt pruefen"
$aabPath = "build/app/outputs/bundle/release/app-release.aab"
if (-not (Test-Path $aabPath)) {
  throw "AAB nicht gefunden: $aabPath"
}

Get-Item $aabPath |
  Select-Object FullName, Length, LastWriteTime |
  Format-List |
  Out-String |
  Write-Host

Write-Host "Release-AAB ist bereit fuer den Play-Console-Upload." -ForegroundColor Green
