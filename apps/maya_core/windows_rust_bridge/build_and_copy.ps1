param(
  [string]$Configuration = "release"
)

$root = Split-Path -Parent $MyInvocation.MyCommand.Path
Push-Location $root

Write-Output "Building maya_rust_window ($Configuration)..."

if ($Configuration -eq "release") {
  cargo build --release
  $dll = Join-Path -Path (Join-Path $root "target\release") -ChildPath "maya_rust_window.dll"
} else {
  cargo build
  $dll = Join-Path -Path (Join-Path $root "target\debug") -ChildPath "maya_rust_window.dll"
}

if (-not (Test-Path $dll)) {
  Write-Error "DLL not found at $dll"
  Pop-Location
  exit 1
}

Write-Output "DLL built at: $dll"

# Try multiple potential destination folders
$possibleDests = @(
  "$root\..\..\maya_flutter\build\windows\runner\Release",
  "$root\..\..\maya_flutter\build\windows\runner\Debug",
  "$root\..\..\maya_flutter\windows\runner\Release",
  "$root\..\..\maya_flutter\windows\runner\Debug"
)

$dest = $null
foreach ($d in $possibleDests) {
  if (Test-Path $d) {
    $dest = $d
    break
  }
}

if (-not $dest) {
  Write-Warning "Could not find Flutter build folders. Checking common locations:"
  foreach ($d in $possibleDests) {
    Write-Output "  - $d"
  }
  $dest = Read-Host "Enter destination folder path for DLL (or leave empty to skip copy)"
  if ([string]::IsNullOrWhiteSpace($dest)) {
    Pop-Location
    exit 0
  }
}

if (-not (Test-Path $dest)) {
  Write-Error "Destination folder does not exist: $dest"
  Pop-Location
  exit 1
}

Copy-Item -Path $dll -Destination $dest -Force
Write-Output "Successfully copied $dll to $dest"

Pop-Location
