param(
  [switch]$skipRust,
  [switch]$skipFlutter,
  [switch]$skipPython
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

Write-Host "Starting full build: Rust + Flutter + Python"

if (-not $skipRust) {
  Write-Host "Building Rust native library..."
  Push-Location apps/maya_core
  cargo build --release
  Pop-Location

  Write-Host "Copying maya_core.dll into Flutter outputs..."
  .\scripts\copy_maya_core_to_flutter_windows.ps1 -build
}

if (-not $skipFlutter) {
  Write-Host "Building Flutter Windows app..."
  Push-Location apps/maya_flutter
  flutter pub get
  flutter build windows
  Pop-Location
}

if (-not $skipPython) {
  Write-Host "Installing Python dependencies into .venv (if present)..."
  $venvActivate = "$PSScriptRoot\\..\\.venv\\Scripts\\Activate.ps1"
  if (Test-Path $venvActivate) {
    Write-Host "Activating .venv at workspace root"
    & $venvActivate
  } else {
    Write-Host "No .venv found at workspace root. Skipping activation."
  }

  $services = @(
    'backend/maya_ai_service',
    'backend/maya_sync_service',
    'backend/maya_voice_service'
  )

  foreach ($s in $services) {
    $req = Join-Path $s 'requirements.txt'
    if (Test-Path $req) {
      Write-Host "Installing $req"
      pip install -r $req
    } else {
      Write-Host "No requirements.txt for $s, skipping"
    }
  }
}

Write-Host "Build complete."
