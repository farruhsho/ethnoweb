# Собирает релизный APK Flutter-проекта и кладёт его в ../builds/.
#
# Использование (из папки ethnoweb):
#     powershell -ExecutionPolicy Bypass -File .\scripts\build-android.ps1
#
# По умолчанию ищет проект в C:\project\ethnocount. Поменяйте $ProjectDir,
# если репозиторий лежит в другом месте.

param(
  [string]$ProjectDir = "C:\project\ethnocount",
  [string]$OutputName = "ethnocount.apk"
)

$ErrorActionPreference = 'Stop'

$WebRoot   = Split-Path -Parent $PSScriptRoot
$BuildsDir = Join-Path $WebRoot 'builds'
$VersionFile = Join-Path $BuildsDir 'version.json'

if (-not (Test-Path $ProjectDir)) {
  Write-Host "Проект не найден: $ProjectDir" -ForegroundColor Red
  Write-Host "Передайте путь параметром -ProjectDir 'C:\путь\к\проекту'" -ForegroundColor Yellow
  exit 1
}

# Проверяем что flutter в PATH
$flutter = Get-Command flutter -ErrorAction SilentlyContinue
if (-not $flutter) {
  Write-Host "Flutter SDK не найден в PATH. Установите Flutter:" -ForegroundColor Red
  Write-Host "    https://docs.flutter.dev/get-started/install/windows" -ForegroundColor Yellow
  exit 1
}

Write-Host "==> Сборка APK из $ProjectDir" -ForegroundColor Cyan
Push-Location $ProjectDir
try {
  flutter pub get
  if ($LASTEXITCODE -ne 0) { throw "flutter pub get упал" }

  flutter build apk --release
  if ($LASTEXITCODE -ne 0) { throw "flutter build apk упал" }
}
finally {
  Pop-Location
}

$Apk = Join-Path $ProjectDir 'build\app\outputs\flutter-apk\app-release.apk'
if (-not (Test-Path $Apk)) {
  Write-Host "Собранный APK не найден: $Apk" -ForegroundColor Red
  exit 1
}

if (-not (Test-Path $BuildsDir)) {
  New-Item -ItemType Directory -Path $BuildsDir | Out-Null
}

$Dest = Join-Path $BuildsDir $OutputName
Copy-Item $Apk $Dest -Force
$Size = (Get-Item $Dest).Length
$SizeMb = [math]::Round($Size / 1MB, 1)
Write-Host "==> Готово: $Dest ($SizeMb МБ)" -ForegroundColor Green

# Обновляем version.json: подтягиваем версию из pubspec.yaml + текущая дата
# + реальный размер APK. Лендинг тут же покажет свежие данные.
$Pubspec = Get-Content (Join-Path $ProjectDir 'pubspec.yaml') -Raw
$VersionMatch = [regex]::Match($Pubspec, '(?m)^version:\s*([^\s#]+)')
$Version = if ($VersionMatch.Success) { $VersionMatch.Groups[1].Value } else { '1.0.0+1' }
$Today = Get-Date -Format 'yyyy-MM-dd'

$existingSizes = @{}
if (Test-Path $VersionFile) {
  try {
    $existing = Get-Content $VersionFile -Raw | ConvertFrom-Json
    if ($existing.sizes) {
      $existing.sizes.PSObject.Properties | ForEach-Object {
        $existingSizes[$_.Name] = $_.Value
      }
    }
  } catch { }
}
$existingSizes['apk'] = "$SizeMb МБ"

$json = [ordered]@{
  version = $Version
  date    = $Today
  sizes   = $existingSizes
} | ConvertTo-Json -Depth 4

# Пишем в UTF-8 без BOM (иначе fetch в браузере может прочитать с мусором)
[System.IO.File]::WriteAllText(
  $VersionFile,
  $json,
  (New-Object System.Text.UTF8Encoding $false)
)

Write-Host "==> version.json обновлён: версия $Version, $SizeMb МБ" -ForegroundColor Green
Write-Host ""
Write-Host "Теперь:" -ForegroundColor Cyan
Write-Host "  • Локально: откройте index.html — кнопка 'Скачать APK' заработает"
Write-Host "  • На сервере: загрузите ethnoweb/builds/$OutputName и version.json"
