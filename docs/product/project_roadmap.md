## Rust Implementation Tasks (R1–R5)

### R1: Basic Native Bridge (Foundation)
**Owner:** Rust, Flutter

- [ ] Set up Rust crate with `cdylib` target and export test function
- [ ] Add FFI bindings in Flutter (`rust_bridge.dart`)
- [ ] Implement string and JSON roundtrip test
- [ ] Document build/run steps for both sides

**Acceptance:**
- Flutter can call a Rust function and receive a response (string/JSON)
- Build is reproducible on Windows

**Test checklist:**
- [ ] Unit test for FFI call in Flutter
- [ ] Manual test: run Flutter app, call Rust, verify output

---

### R2: Clipboard Listener Engine (Core)
**Owner:** Rust

- [ ] Implement system clipboard monitor (Win32 API)
- [ ] Detect copy events (Ctrl+C, programmatic)
- [ ] Capture clipboard data (text)
- [ ] Add duplicate filter logic
- [ ] Maintain in-memory history buffer
- [ ] Expose listener start/stop/status via FFI

**Acceptance:**
- Clipboard changes are detected in real time (background)
- No duplicate entries for repeated copies

**Test checklist:**
- [ ] Unit test: simulate clipboard event, verify buffer
- [ ] Manual: copy text, see event in Flutter

---

### R3: Clipboard Processing Engine
**Owner:** Rust

- [ ] Implement type detection (URL, email, code, etc.)
- [ ] Normalize/clean text (trim, dedupe whitespace)
- [ ] Add metadata (category, sensitivity)
- [ ] Expose processed entry via FFI

**Acceptance:**
- Each clipboard entry is categorized and enriched
- Flutter receives structured data

**Test checklist:**
- [ ] Unit: input sample, check detected type/category
- [ ] Manual: copy code/email/link, see correct tag

---

### R4: High-Performance Storage Layer
**Owner:** Rust

- [ ] Integrate SQLite (via rusqlite or similar)
- [ ] Implement fast insert/query for clipboard history
- [ ] Add indexing for quick search
- [ ] Expose DB ops via FFI (add, get, clear)

**Acceptance:**
- Large clipboard history is persisted and fast to query
- No UI lag for 1000+ entries

**Test checklist:**
- [ ] Unit: insert/query/clear DB
- [ ] Manual: stress test with bulk copy

---

### R5: Global Hotkeys + Background Service
**Owner:** Rust

- [ ] Register global hotkey (Ctrl+Space)
- [ ] Implement background service/daemon pattern
- [ ] Expose hotkey events to Flutter via FFI
- [ ] Ensure service runs when app is minimized

**Acceptance:**
- Pressing hotkey triggers event in Flutter
- Service stays alive in background

**Test checklist:**
- [ ] Unit: hotkey registration logic
- [ ] Manual: minimize app, press hotkey, see response
# Maya Project Roadmap

Date: 2026-04-24
Horizon: 6 weeks

## Goal

Move Maya from feature-foundation state to a stable, testable MVP candidate with repeatable local builds and basic release readiness.

## Guiding Outcomes

- End-to-end clipboard pipeline works reliably (capture, store, search, sync).
- AI-assisted actions are stable for rewrite/summarize/translate flows.
- Local development and CI builds are predictable.
- Persistence and security are no longer placeholder-level.

## Rust Workstream Rules

- Do in Rust: system-level and performance-critical work.
- Do not do in Rust: pure UI work.
- Do not do in Rust: simple app-layer business logic better suited to Flutter/backend.

## Rust Implementation Phases (R1-R11)

This workstream defines the native-core implementation path from bridge setup to advanced OS-level integration.

### R1: Basic Native Bridge (Foundation)

Goal:
- Establish Flutter <-> Rust connection.

Scope:
- FFI setup.
- Basic test function call.
- Data transfer for string and JSON payloads.

Output:
- Flutter can call Rust functions reliably.

### R2: Clipboard Listener Engine (Core)

Goal:
- Build the highest-priority native feature: real-time clipboard tracking.

Scope:
- System clipboard monitor.
- Copy detection for keyboard/programmatic copy flows.
- Clipboard capture for text (image capture can be added later).
- Duplicate filtering.
- Basic history buffer.

Output:
- Fast background clipboard tracking with low overhead.

### R3: Clipboard Processing Engine

Goal:
- Make raw clipboard data smart and structured.

Scope:
- Detect URL, email, phone, and code snippet patterns.
- Normalize/clean captured text.
- Add metadata for downstream use.

Output:
- Smart categorized clipboard entries.

### R4: High-Performance Storage Layer

Goal:
- Move heavy history operations into native storage for speed.

Scope:
- SQLite integration on Rust side.
- Fast insert/query paths.
- Indexing strategy for history retrieval.

Output:
- Large clipboard history support without UI lag.

### R5: Global Hotkeys and Background Service

Goal:
- Deliver always-available desktop utility behavior.

Scope:
- Global shortcut support (for example: Ctrl+Space to open Maya).
- Background daemon/service lifecycle.

Output:
- System-level always-active experience.

### R6: Overlay Window (Advanced)

Goal:
- Add floating quick-access entry point.

Scope:
- Floating trigger behavior.
- Always-on-top window controls.

Output:
- Floating assistant interaction model.

### R7: Automation Engine

Goal:
- Add event-driven automation on clipboard events.

Scope:
- Rule system (example: if copied URL then action).
- Trigger and action execution pipeline.

Output:
- Smart automation workflows.

### R8: Security Layer

Goal:
- Make clipboard handling privacy-first.

Scope:
- Clipboard encryption.
- Secure storage.
- Sensitive data detection.

Output:
- Privacy-focused native data handling.

### R9: Performance Optimization Layer

Goal:
- Ensure smooth behavior under continuous background load.

Scope:
- Memory management improvements.
- Background threading model.
- Queueing/backpressure strategy.

Output:
- Smooth and lag-free runtime behavior.

### R10: System Integration (Advanced)

Goal:
- Provide full OS-level assistant capabilities.

Scope:
- Global typing/text injection into active app.
- Active window focus detection.
- App detection (for example: editor/browser aware behavior).

Output:
- Full OS-level assistant integration.

### R11: Plugin Runtime (Future Expansion)

Goal:
- Enable extensibility around native capabilities.

Scope:
- External module loading.
- Plugin execution/runtime hooks.

Output:
- Extensible native ecosystem.

## Rust Phase Priority Matrix

| Phase | Purpose | Priority |
| --- | --- | --- |
| R1 | FFI bridge | Critical |
| R2 | Clipboard listener | Critical |
| R3 | Processing engine | High |
| R4 | Storage layer | High |
| R5 | Hotkeys/service | High |
| R6 | Overlay | Medium |
| R7 | Automation | Medium |
| R8 | Security | Medium |
| R9 | Optimization | Medium |
| R10 | OS integration | Critical |
| R11 | Plugin system | Medium |

## Recommended Rust Execution Order

1. R1 (Bridge)
2. R2 (Clipboard tracking)
3. R3 (Smart processing)
4. R5 (Hotkeys and service)
5. R4 (Storage)
6. R7 and beyond (advanced phases)

## Phase Plan

### Phase 1 (Week 1): Build and Baseline Stabilization

Deliverables:
1. Fix Windows build reliability issues and verify clean local startup path.
2. Normalize lint/analysis warnings in primary Flutter services.
3. Add quickstart developer checklist for Windows.

Exit criteria:
- A new contributor can run services and app from a clean clone using documented steps.
- Build blockers are documented with workaround or resolved.

### Phase 2 (Week 2): Persistence Foundations

Deliverables:
1. Implement Flutter DB helper init/open/migration path.
2. Add persistent store for sync service (SQLite or equivalent).
3. Add migration/versioning strategy for sync data.

Exit criteria:
- Clipboard/sync data survives process restarts.
- Schema upgrades are deterministic.

### Phase 3 (Week 3): Native Core Integration

Deliverables:
1. Implement Rust listener/manager/storage modules.
2. Connect Rust clipboard updates to Flutter runtime service path.
3. Validate hotkey and listener lifecycle behavior.

Exit criteria:
- Clipboard event flow runs end-to-end without manual polling stubs.
- Native bridge startup/stop is deterministic and testable.

### Phase 4 (Week 4): Feature Completion

Deliverables:
1. Implement command bar behavior beyond current UI shell.
2. Upgrade translator page from placeholder to real API-backed feature.
3. Improve sync conflict handling behavior and response diagnostics.

Exit criteria:
- Command bar and translator are user-functional, not just presentational.
- Sync APIs provide actionable responses for conflict scenarios.

### Phase 5 (Week 5): Testing and Reliability

Deliverables:
1. Add test suites for sync service endpoints.
2. Add Flutter tests for critical clipboard and command-bar logic.
3. Add Rust tests around listener/manager behavior where feasible.

Exit criteria:
- Core flows covered by automated tests with meaningful assertions.
- Regression-prone areas have baseline test protection.

### Phase 6 (Week 6): Release Readiness

Deliverables:
1. Add CI workflows for lint, test, and build verification.
2. Add minimal Docker compose/dev container setup for backend services.
3. Prepare MVP release checklist and known-issues register.

Exit criteria:
- Pull requests run automated checks.
- Team has a documented go/no-go process for an MVP tag.

## Cross-Cutting Work Items

- Security hardening:
  - Replace placeholder encryption implementation in Rust module.
  - Audit handling of sensitive clipboard content.

- Observability:
  - Add structured logs around sync and AI calls.
  - Add basic health dashboards/metrics notes in docs.

- Product docs:
  - Keep status report current at end of each sprint.
  - Track deferred items explicitly to avoid silent backlog drift.

## Milestones

- M1 (End of Week 2): Persistence complete.
- M2 (End of Week 3): Rust-native clipboard path connected.
- M3 (End of Week 4): Command bar + translator functional.
- M4 (End of Week 6): CI-backed MVP candidate.

## Risks and Mitigations

1. Risk: Native integration complexity causes schedule slip.
- Mitigation: Implement bridge in narrow vertical slices and verify each slice with smoke tests.

2. Risk: Build environment instability on Windows.
- Mitigation: Pin toolchain versions and document exact prerequisites in quickstart.

3. Risk: Feature breadth outpaces test depth.
- Mitigation: Treat test creation as part of feature definition of done.

4. Risk: Persistence model changes late.
- Mitigation: Lock schema decisions early and enforce migration reviews.

## Definition of Done (MVP Candidate)

- Clipboard capture and retrieval are persistent and reliable.
- AI rewrite/summarize/translate paths are functional from UI to backend.
- Sync survives restart and handles basic conflicts.
- CI validates lint, tests, and build on every change.
- Core security placeholders are removed or clearly documented as non-production.
