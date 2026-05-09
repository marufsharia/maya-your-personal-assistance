Build and deploy

1. From a Visual Studio Developer x64 command prompt or appropriate MSVC shell, build the DLL:

```
cd apps/maya_core/windows_rust_bridge
cargo build --release
```

2. Copy the produced DLL to the Flutter Windows runner folder so the Flutter app can load it at runtime (next to the exe), for example:

```
copy target\release\maya_rust_window.dll ..\..\maya_flutter\build\windows\runner\Release\
```

During development you can copy to `apps/maya_flutter/windows/runner/Debug` or run-time working dir where the Flutter exe is launched.
