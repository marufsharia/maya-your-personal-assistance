# Maya

Tagline: "Your Personal Assistance"
Developer: Maruf Sharia

## Current Project Status (April 24, 2026)

- Overall stage: MVP foundation built, integration hardening in progress.
- Workspace inventory: 167 tracked files (63 Dart, 18 Rust, 25 Python, 10 Markdown).
- Strongest area: Flutter feature surface and AI provider integration.
- Biggest gaps: persistence, end-to-end Rust listener wiring, and CI/deployment automation.

Detailed status report: `docs/product/project_status.md`

Roadmap and milestones: `docs/product/project_roadmap.md`

## Monorepo Layout

- `apps/maya_flutter`: Flutter desktop/mobile client.
- `backend/maya_ai_service`: FastAPI AI service.
- `plugins`: Feature plugin packages and manifests.
- `shared`: Shared contracts and plugin descriptors.
- `docs`: Architecture, API, and product docs.
- `infra`: Docker and CI infrastructure.
- `tools`: Local developer scripts.

## MVP Build Order

1. Scaffold structure (done)
2. Flutter base UI + navigation
3. Command Bar MVP
4. Clipboard manager MVP (done)
5. FastAPI integration
6. AI features + voice input (done)
7. Plugin runtime (done)

## Status At A Glance

- apps/maya_flutter: Feature-rich UI baseline, partial native integration.
- apps/maya_core: Core models and FFI exports exist; listener/manager/storage modules are mostly stubs.
- backend/maya_ai_service: FastAPI routes and provider factory are working with tests.
- backend/maya_sync_service: API exists but uses in-memory store only.
- infra: CI and Docker scaffolding directories exist but are not yet implemented.

## Immediate Priorities

1. Restore fully reliable Windows build (audio plugin dependency and repeatable local setup).
2. Implement DB init/migrations and sync persistence.
3. Complete Rust listener/manager path and wire it end-to-end into Flutter.
4. Expand tests beyond smoke/plugin runtime/provider factory coverage.
