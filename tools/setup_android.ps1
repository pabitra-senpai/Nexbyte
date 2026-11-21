# Windows PowerShell version of setup_android.sh. Run from the project root:
#   powershell -ExecutionPolicy Bypass -File tools\setup_android.ps1
$ErrorActionPreference = "Stop"
Set-Location (Join-Path $PSScriptRoot "..")

if (-not (Test-Path "android")) {
  flutter create --org io.nexbyte --project-name nexbyte --platforms android .
}
Remove-Item -Recurse -Force "android\app\src\main\kotlin" -ErrorAction SilentlyContinue
Remove-Item -Recurse -Force "android\app\src\main\java" -ErrorAction SilentlyContinue
Remove-Item -Force "test\widget_test.dart" -ErrorAction SilentlyContinue
Copy-Item -Recurse -Force "android_overlay\*" "android\"
Write-Host "Android setup done. Next: flutter pub get; flutter run"
