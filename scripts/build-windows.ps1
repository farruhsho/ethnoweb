# Собирает портативную Windows-сборку и упаковывает в ZIP.
# Полноценный .exe-инсталлер требует Inno Setup — для простоты делаем portable zip.
#
# Использование:
#     powershell -ExecutionPolicy Bypass -File .\scripts\build-windows.ps1

param(
  [string]$ProjectDir = "C:\project\ethnocount"
)

$ErrorActionPreference = 'Stop'

$WebRoot   = Split-Path -Parent $PSScriptRoot
$BuildsDir = Join-Path $WebRoot 'builds'
$VersionFile = Join-Path $BuildsDir 'version.json'
$ZipName   = 'EthnoCount-windows-portable.zip'

if (-not (Test-Path $ProjectDir)) { Write-Host "Проект не найден: $ProjectDir" -ForegroundColor Red; exit 1 }
if (-not (Get-Command flutter -ErrorAction SilentlyContinue)) {
  Write-Host "Flutter SDK не найден в PATH" -ForegroundColor Red; exit 1
}

Write-Host "==> Сборка Windows release из $ProjectDir" -ForegroundColor Cyan
Push-Location $ProjectDir
try {
  flutter config --enable-windows-desktop | Out-Null
  flutter pub get
  flutter build windows --release
  if ($LASTEXITCODE -ne 0) { throw "flutter build windows упал" }
}
finally { Pop-Location }

$Release = Join-Path $ProjectDir 'build\windows\x64\runner\Release'
if (-not (Test-Path $Release)) {
  Write-Host "Сборка не найдена: $Release" -ForegroundColor Red; exit 1
}

if (-not (Test-Path $BuildsDir)) { New-Item -ItemType Directory $BuildsDir | Out-Null }

$Dest = Join-Path $BuildsDir $ZipName
if (Test-Path $Dest) { Remove-Item $Dest }
Compress-Archive -Path (Join-Path $Release '*') -DestinationPath $Dest
$Size = (Get-Item $Dest).Length
$SizeMb = [math]::Round($Size / 1MB, 1)
Write-Host "==> Готово: $Dest ($SizeMb МБ)" -ForegroundColor Green

# Обновляем version.json: только размер windows-zip, остальные значения
# не трогаем — их обновляют другие скрипты сборки.
if (Test-Path $VersionFile) {
  try {
    $info = Get-Content $VersionFile -Raw | ConvertFrom-Json
    if (-not $info.sizes) { $info | Add-Member -NotePropertyName sizes -NotePropertyValue ([pscustomobject]@{}) }
    if ($info.sizes.PSObject.Properties.Name -contains 'win-zip') {
      $info.sizes.'win-zip' = "$SizeMb МБ"
    } else {
      $info.sizes | Add-Member -NotePropertyName 'win-zip' -NotePropertyValue "$SizeMb МБ"
    }
    $json = $info | ConvertTo-Json -Depth 4
    [System.IO.File]::WriteAllText($VersionFile, $json, (New-Object System.Text.UTF8Encoding $false))
    Write-Host "==> version.json обновлён: win-zip = $SizeMb МБ" -ForegroundColor Green
  } catch {
    Write-Host "Не удалось обновить version.json: $_" -ForegroundColor Yellow
  }
}
