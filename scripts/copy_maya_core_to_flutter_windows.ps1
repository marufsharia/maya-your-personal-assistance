param(
    [string]$source = "apps/maya_core/target/release/maya_core.dll",
    [switch]$build
)

$errAction = $ErrorActionPreference
$ErrorActionPreference = "Stop"

try {
    if (-not (Test-Path $source)) {
        Write-Error "Source DLL not found: $source"
        exit 1
    }

    $targets = @()
    $targets += "apps/maya_flutter/assets/native/maya_core.dll"
    $targets += "apps/maya_flutter/windows/runner/Release/maya_core.dll"
    $targets += "apps/maya_flutter/build/windows/x64/runner/Debug/data/flutter_assets/assets/native/maya_core.dll"
    $targets += "apps/maya_flutter/build/windows/x64/runner/Release/data/flutter_assets/assets/native/maya_core.dll"
    if ($build) {
        $targets += "build/windows/x64/runner/Debug/data/flutter_assets/assets/native/maya_core.dll"
        $targets += "build/windows/x64/runner/Release/data/flutter_assets/assets/native/maya_core.dll"
    }

    foreach ($t in $targets) {
        $td = Split-Path $t -Parent
        if (-not (Test-Path $td)) { New-Item -ItemType Directory -Force -Path $td | Out-Null }
        Copy-Item -Path $source -Destination $t -Force
        Write-Host "Copied $source -> $t"
    }
} finally {
    $ErrorActionPreference = $errAction
}
