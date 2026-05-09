# Maya Monorepo Structure

This repository maps to the target architecture as:
- Flutter app: `apps/maya_flutter`
- Rust core: `apps/maya_core`
- Shared contracts: `shared`
- Docs: `docs`
- Scripts: `scripts`

## Flutter (apps/maya_flutter)
New scaffolded folders:
- `lib/core/constants`
- `lib/core/utils`
- `lib/core/routes`
- `lib/core/native`
- `lib/data/models`
- `lib/data/database`
- `lib/data/repositories`
- `lib/modules/*`
- `lib/widgets`

## Rust (apps/maya_core)
New scaffolded modules:
- `src/clipboard/*`
- `src/storage/*`
- `src/api/*`
- `src/automation/*`
- `src/security/*`
- `src/utils/logger.rs`
- `src/config.rs`

## Suggested next migration steps
1. Route current `features/*` into `modules/*` incrementally.
2. Move Flutter data layer to `lib/data/*` repositories.
3. Add FFI bridge implementation in `lib/core/native/rust_bridge.dart`.
4. Expose Rust module APIs through a stable command interface.
