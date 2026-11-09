param(
  [ValidateSet('web', 'android', 'ios')][string]$Target = 'web',
  [switch]$Build,
  [switch]$ConfigureOnly,
  [string]$Device = ''
)
$ErrorActionPreference = 'Stop'
$expressRoot = [System.IO.Path]::GetFullPath((Join-Path $PSScriptRoot '..'))
$definesPath = Join-Path $expressRoot '.env'
if (-not (Test-Path -LiteralPath $definesPath)) {
  throw 'Copier .env.example vers .env puis renseigner la configuration Express.'
}
$pythonCommand = if (Get-Command python3 -ErrorAction SilentlyContinue) { 'python3' } else { 'python' }
& $pythonCommand (Join-Path $PSScriptRoot 'prepare-environment.py') --env $definesPath --target $Target
if ($LASTEXITCODE -ne 0) { throw 'Configuration Express invalide.' }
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
