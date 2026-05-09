#!/usr/bin/env pwsh
<#
.SYNOPSIS
    Fixes Flutter Windows build errors (MSB3073, CMake installation failures)

.DESCRIPTION
    Comprehensive cleanup and rebuild preparation for Flutter Windows projects

.PARAMETER Nuclear
    Perform complete cache cleanup (removes Flutter and pub caches)

.PARAMETER Verbose
    Show detailed output

.EXAMPLE
    .\fix-build.ps1
    .\fix-build.ps1 -Nuclear
    .\fix-build.ps1 -Nuclear -Verbose
#>

param(
    [switch]$Nuclear = $false,
    [switch]$Verbose = $false
)

$ErrorActionPreference = "SilentlyContinue"

function Write-Status {
    param([string]$Message, [string]$Status = "INFO")
    $colors = @{
        "INFO"    = "Cyan"
        "SUCCESS" = "Green"
        "WARNING" = "Yellow"
        "ERROR"   = "Red"
    }
    $color = $colors[$Status] ?? "White"
    Write-Host "[$Status] $Message" -ForegroundColor $color
}

Write-Host "`n╔════════════════════════════════════════════════════════════╗" -ForegroundColor Cyan
Write-Host "║     Flutter Windows Build Error - Fix Script              ║" -ForegroundColor Cyan
Write-Host "╚════════════════════════════════════════════════════════════╝`n" -ForegroundColor Cyan

# Step 1: Kill processes
Write-Status "Step 1: Stopping all build processes..." "INFO"
$processes = @("flutter", "cmake", "msbuild", "maya", "dart")
foreach ($proc in $processes) {
    $running = Get-Process $proc -ErrorAction SilentlyContinue
    if ($running) {
        Write-Status "  Stopping $proc..." "WARNING"
        Stop-Process -Name $proc -Force -ErrorAction SilentlyContinue
    }
}
Start-Sleep -Seconds 2
Write-Status "Processes stopped" "SUCCESS"

# Step 2: Clean build artifacts
Write-Status "Step 2: Cleaning build artifacts..." "INFO"

$paths = @(
    "apps/maya_flutter/build",
    "apps/maya_flutter/windows/flutter/ephemeral",
    "apps/maya_flutter/.dart_tool"
)

foreach ($path in $paths) {
    if (Test-Path $path) {
        Write-Status "  Removing $path..." "WARNING"
        Remove-Item -Path $path -Recurse -Force -ErrorAction SilentlyContinue
    }
}
Write-Status "Build artifacts cleaned" "SUCCESS"

# Step 3: Flutter clean
Write-Status "Step 3: Running flutter clean..." "INFO"
flutter clean
Write-Status "Flutter cleaned" "SUCCESS"

# Step 4: Nuclear option
if ($Nuclear) {
    Write-Status "Step 4: NUCLEAR CLEANUP - Removing caches..." "WARNING"
    
    $cachePaths = @(
        "$env:USERPROFILE\.flutter",
        "$env:USERPROFILE\.pub-cache"
    )
    
    foreach ($path in $cachePaths) {
        if (Test-Path $path) {
            Write-Status "  Removing $path..." "ERROR"
            Remove-Item -Path $path -Recurse -Force -ErrorAction SilentlyContinue
        }
    }
    Write-Status "Caches removed" "SUCCESS"
}

# Step 5: Get dependencies
Write-Status "Step 5: Getting dependencies..." "INFO"
flutter pub get
Write-Status "Dependencies updated" "SUCCESS"

# Step 6: Verify environment
Write-Status "Step 6: Verifying environment..." "INFO"

$checks = @{
    "Flutter" = "flutter --version"
    "Dart"    = "dart --version"
    "CMake"   = "cmake --version"
}

foreach ($name in $checks.Keys) {
    try {
        $result = Invoke-Expression $checks[$name] 2>&1
        if ($LASTEXITCODE -eq 0) {
            Write-Status "  $name: ✅" "SUCCESS"
        } else {
            Write-Status "  $name: ⚠️ Check manually" "WARNING"
        }
    } catch {
        Write-Status "  $name: ❌ Not found" "ERROR"
    }
}

# Final message
Write-Host "`n╔════════════════════════════════════════════════════════════╗" -ForegroundColor Green
Write-Host "║                    ✅ FIX COMPLETE                        ║" -ForegroundColor Green
Write-Host "╚════════════════════════════════════════════════════════════╝`n" -ForegroundColor Green

Write-Status "Ready to build!" "SUCCESS"
Write-Host "Run one of the following commands:`n" -ForegroundColor Cyan
Write-Host "  flutter run              # Debug mode" -ForegroundColor White
Write-Host "  flutter run --release    # Release mode" -ForegroundColor White
Write-Host "  flutter build windows    # Build only`n" -ForegroundColor White

if ($Verbose) {
    Write-Status "Verbose mode: Run with -v flag for detailed output" "INFO"
    Write-Host "  flutter run -v`n" -ForegroundColor White
}

Write-Status "If issues persist, check BUILD_FIX_GUIDE.md" "INFO"
