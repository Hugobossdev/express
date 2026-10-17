param(
  [ValidateSet('web', 'android', 'ios')][string]$Target = 'web',
  [switch]$Build,
  [switch]$ConfigureOnly,
  [string]$Device = ''
)
$ErrorActionPreference = 'Stop'
$expressRoot = [System.IO.Path]::GetFullPath((Join-Path $PSScriptRoot '..'))
$mapsEnvPath = Join-Path $expressRoot '.env.maps'
$allowedMapsNames = @('MAPBOX_PUBLIC_TOKEN', 'MAPBOX_STYLE', 'API_BASE_URL')
if (Test-Path -LiteralPath $mapsEnvPath) {
  foreach ($line in Get-Content -LiteralPath $mapsEnvPath) {
    if ($line -match '^([A-Z_]+)=(.*)$' -and $allowedMapsNames -contains $Matches[1]) {
      $mapsValue = $Matches[2].Trim().Trim('"').Trim("'")
      if ($mapsValue) { [Environment]::SetEnvironmentVariable($Matches[1], $mapsValue, 'Process') }
    }
  }
}
$mapsSdkKey = $env:MAPBOX_PUBLIC_TOKEN
if ($mapsSdkKey -and $mapsSdkKey -notmatch '^pk\.[A-Za-z0-9_-]+\.[A-Za-z0-9_-]+$') {
  throw 'MAPBOX_PUBLIC_TOKEN doit etre un jeton public pk. valide. Ne jamais utiliser un secret sk. dans Express.'
}
$mapsStyle = if ($env:MAPBOX_STYLE) { $env:MAPBOX_STYLE } else { 'mapbox/streets-v12' }
if ($mapsStyle -notmatch '^[A-Za-z0-9_-]+/[A-Za-z0-9_-]+$') { throw 'MAPBOX_STYLE invalide (proprietaire/style attendu).' }
$defines = @{ MAPBOX_PUBLIC_TOKEN = [string]$mapsSdkKey; MAPBOX_STYLE = $mapsStyle }
if ($env:API_BASE_URL) { $defines.API_BASE_URL = $env:API_BASE_URL }
$definesPath = Join-Path $expressRoot 'maps.defines.json'
$defines | ConvertTo-Json | Set-Content -LiteralPath $definesPath -Encoding utf8
if ($ConfigureOnly) { Write-Output 'Configuration Express preparee (cles non affichees).'; return }
$flutterArgs = @()
if ($Build) {
  $buildTarget = if ($Target -eq 'android') { 'apk' } else { $Target }
  $flutterArgs = @('build', $buildTarget)
} else {
  $flutterArgs = @('run')
  if ($Device) { $flutterArgs += @('-d', $Device) }
  elseif ($Target -eq 'web') { $flutterArgs += @('-d', 'chrome', '--web-port', '8080') }
}
$flutterArgs += "--dart-define-from-file=$definesPath"
if (-not $mapsSdkKey) { Write-Output 'Jeton public Mapbox vide : carte desactivee, adresse manuelle disponible.' }
# Temporary safe.directory override for SDK installations owned by another Windows user.
$previousGitCount = $env:GIT_CONFIG_COUNT
$previousGitKey = $env:GIT_CONFIG_KEY_0
$previousGitValue = $env:GIT_CONFIG_VALUE_0
try {
  if (-not $previousGitCount) {
    $flutterCommand = (Get-Command flutter).Source
    $flutterSdk = Split-Path (Split-Path $flutterCommand -Parent) -Parent
    $env:GIT_CONFIG_COUNT = '1'
    $env:GIT_CONFIG_KEY_0 = 'safe.directory'
    $env:GIT_CONFIG_VALUE_0 = $flutterSdk.Replace('\', '/')
  }
  Push-Location $expressRoot
  try { & flutter @flutterArgs; $flutterExit = $LASTEXITCODE }
  finally { Pop-Location }
} finally {
  $env:GIT_CONFIG_COUNT = $previousGitCount
  $env:GIT_CONFIG_KEY_0 = $previousGitKey
  $env:GIT_CONFIG_VALUE_0 = $previousGitValue
}
if ($flutterExit -ne 0) { throw "Flutter a echoue (code $flutterExit)." }
