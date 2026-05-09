# Windows Build Error - Complete Fix Guide

## Error Description

```
error MSB3073: The command "... cmake.exe" -DBUILD_TYPE=Debug -P cmake_install.cmake
exited with code 1.
Error: Build process failed.
```

## Root Causes

1. **CMake Installation Failure**: CMake can't complete the installation phase
2. **Corrupted Build Cache**: Previous build artifacts interfering
3. **Locked Files**: Build files still in use by previous processes
4. **Missing Dependencies**: Native dependencies not properly installed

## Solution Steps

### Step 1: Complete Cleanup

```powershell
# Kill all processes
Get-Process flutter -ErrorAction SilentlyContinue | Stop-Process -Force
Get-Process cmake -ErrorAction SilentlyContinue | Stop-Process -Force
Get-Process msbuild -ErrorAction SilentlyContinue | Stop-Process -Force
Get-Process maya -ErrorAction SilentlyContinue | Stop-Process -Force

# Wait for processes to terminate
Start-Sleep -Seconds 2

# Remove build directory
Remove-Item -Path "apps/maya_flutter/build" -Recurse -Force -ErrorAction SilentlyContinue

# Remove Windows ephemeral
Remove-Item -Path "apps/maya_flutter/windows/flutter/ephemeral" -Recurse -Force -ErrorAction SilentlyContinue

# Clean Flutter
flutter clean

# Get dependencies
flutter pub get
```

### Step 2: Verify Environment

```powershell
# Check Flutter version
flutter --version

# Check Visual Studio
"C:\Program Files\Microsoft Visual Studio\2022\Preview\Common7\IDE\devenv.exe" /version

# Check CMake
cmake --version

# Check Windows SDK
Get-ChildItem "C:\Program Files (x86)\Windows Kits\10\bin" -ErrorAction SilentlyContinue
```

### Step 3: Build with Verbose Output

```bash
# Run with verbose output to see exact error
flutter run -v

# Or build directly
flutter build windows -v
```

### Step 4: If Still Failing - Nuclear Option

```powershell
# Remove all Flutter cache
Remove-Item -Path "$env:USERPROFILE\.flutter" -Recurse -Force -ErrorAction SilentlyContinue

# Remove pub cache
Remove-Item -Path "$env:USERPROFILE\.pub-cache" -Recurse -Force -ErrorAction SilentlyContinue

# Reinstall Flutter
flutter doctor -v

# Get dependencies again
flutter pub get

# Try building
flutter run
```

## Alternative: Use Release Build

If Debug build continues to fail, try Release build:

```bash
flutter run --release
```

Or build directly:

```bash
flutter build windows --release
```

## Troubleshooting

### If CMake Not Found

```powershell
# Install CMake via Visual Studio
# Or download from: https://cmake.org/download/

# Verify CMake path
where cmake

# Add to PATH if needed
$env:Path += ";C:\Program Files\CMake\bin"
```

### If Visual Studio Build Tools Missing

```powershell
# Install Visual Studio Build Tools
# Download from: https://visualstudio.microsoft.com/downloads/
# Select "Desktop development with C++"
```

### If Windows SDK Missing

```powershell
# Install Windows SDK
# Download from: https://developer.microsoft.com/en-us/windows/downloads/windows-sdk/
```

## Quick Fix Script

Save as `fix-build.ps1`:

```powershell
param(
    [switch]$Nuclear = $false
)

Write-Host "🔧 Flutter Windows Build Fix" -ForegroundColor Cyan

# Kill processes
Write-Host "Stopping processes..." -ForegroundColor Yellow
Get-Process flutter, cmake, msbuild, maya -ErrorAction SilentlyContinue | Stop-Process -Force
Start-Sleep -Seconds 2

# Clean build
Write-Host "Cleaning build..." -ForegroundColor Yellow
Remove-Item -Path "apps/maya_flutter/build" -Recurse -Force -ErrorAction SilentlyContinue
Remove-Item -Path "apps/maya_flutter/windows/flutter/ephemeral" -Recurse -Force -ErrorAction SilentlyContinue
flutter clean

# Nuclear option
if ($Nuclear) {
    Write-Host "Nuclear cleanup..." -ForegroundColor Red
    Remove-Item -Path "$env:USERPROFILE\.flutter" -Recurse -Force -ErrorAction SilentlyContinue
    Remove-Item -Path "$env:USERPROFILE\.pub-cache" -Recurse -Force -ErrorAction SilentlyContinue
}

# Get dependencies
Write-Host "Getting dependencies..." -ForegroundColor Cyan
flutter pub get

Write-Host "✅ Ready to build!" -ForegroundColor Green
Write-Host "Run: flutter run" -ForegroundColor Cyan
```

Run with:

```powershell
.\fix-build.ps1
# Or nuclear option:
.\fix-build.ps1 -Nuclear
```

## Prevention

### 1. Always Clean Before Building

```bash
flutter clean
flutter pub get
flutter run
```

### 2. Keep Visual Studio Updated

```powershell
# Check for updates in Visual Studio
# Help → Check for Updates
```

### 3. Keep CMake Updated

```bash
cmake --version
# Update from https://cmake.org/download/
```

### 4. Regular Cache Cleanup

```powershell
# Monthly cleanup
flutter clean
Remove-Item -Path "$env:USERPROFILE\.pub-cache/hosted" -Recurse -Force -ErrorAction SilentlyContinue
```

## Build Process Flow

```
flutter run
    ↓
Flutter generates Windows project
    ↓
CMake configures build
    ↓
Visual Studio builds native code
    ↓
CMake installs artifacts ← ERROR HERE
    ↓
Flutter packages app
    ↓
App launches
```

## Common Errors & Fixes

| Error                          | Cause                | Fix                         |
| ------------------------------ | -------------------- | --------------------------- |
| `cmake.exe exited with code 1` | CMake install failed | Clean build, check CMake    |
| `LNK1168: cannot open exe`     | File locked          | Kill processes, clean build |
| `MSB3073`                      | Build tool error     | Update Visual Studio        |
| `Cannot find SDK`              | Windows SDK missing  | Install Windows SDK         |
| `CMake not found`              | CMake not installed  | Install CMake               |

## Verification Checklist

- ✅ All processes stopped
- ✅ Build directory removed
- ✅ Flutter cache cleaned
- ✅ Dependencies updated
- ✅ Visual Studio up to date
- ✅ CMake installed and in PATH
- ✅ Windows SDK installed
- ✅ No antivirus blocking build

## If All Else Fails

1. **Restart Computer**: Clears all locks
2. **Reinstall Visual Studio**: Complete rebuild of tools
3. **Use WSL2**: Build in Windows Subsystem for Linux
4. **Use Release Build**: Skip some debug steps

## Support

If issue persists:

1. Run with verbose: `flutter run -v`
2. Check logs: `flutter logs`
3. Run doctor: `flutter doctor -v`
4. Check Visual Studio: `devenv /version`
5. Check CMake: `cmake --version`

---

**Last Updated**: April 29, 2026
**Status**: Comprehensive Fix Guide
**Tested**: Windows 10/11 with Visual Studio 2022
