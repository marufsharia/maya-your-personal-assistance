# Project Overview: Maya

**Maya** is a cross-platform personal assistant application that integrates AI capabilities, voice commands, and various productivity tools. It is structured as a **monorepo** with a Flutter-based client, Rust core modules, and Python backend services.

## Project Structure

### 1. Applications

- **maya_flutter**  
  Flutter-based client for **desktop** and **mobile** platforms.  
  **Status**: Feature-rich UI baseline with partial native integration.

- **maya_core**  
  Rust-based core library for performance-critical operations.  
  **Purpose**: Provides FFI (Foreign Function Interface) bindings for the Flutter app.  
  **Status**: Core models and FFI exports are implemented; listener, manager, and storage modules are mostly stubs.

### 2. Backend Services

- **maya_ai_service**  
  Python-based **FastAPI** service for AI features.

  **Endpoints:**
  - `POST /speech-to-text`
  - `POST /rewrite`
  - `POST /summarize`
  - `POST /translate`
  - `GET /health`
  - `WS /ws` (WebSocket for streaming updates)

  **Status**: Functional with tests; requires deployment hardening.

- **maya_sync_service**  
  Python-based service for data synchronization.  
  **Status**: API exists but currently uses in-memory storage only.

### 3. Shared Resources

- **shared**  
  Contains shared contracts, enums, and plugin manifests.

### 4. Plugins

- **plugins**  
  Modular feature plugins (e.g., AI tools, clipboard manager, translator).

### 5. Infrastructure

- **infra**  
  Docker configurations and CI/CD scaffolding (currently incomplete).

### 6. Documentation

- **docs**  
  Architecture, API, and product documentation.

### 7. Tools

- **tools**  
  Developer scripts for building and running the project.

## Primary Features

- Command Bar
- Clipboard Manager
- Voice Input
- AI Integration
- Translator
- Notes

## Why Rust and Python?

### Rust (`maya_core`)
**Purpose**: Performance-critical operations and native integrations.  
**Advantages**:
- Memory safety without garbage collection
- High performance for low-level tasks
- Excellent interoperability with Flutter via FFI

**Impact**: Ensures efficient handling of clipboard management and native system integrations.

### Python (Backend Services)
**Purpose**: Rapid development of REST APIs and AI-powered features.  
**Advantages**:
- FastAPI for quick API development
- Rich ecosystem for AI model integration
- Simplified maintenance of backend services

## API Guidelines – Maya AI Service

- **Base URL**: `http://127.0.0.1:8000`

**Available Endpoints**:
- `POST /speech-to-text`
- `POST /rewrite`
- `POST /summarize`
- `POST /translate`
- `GET /health`
- `WS /ws` (WebSocket)

**Environment Variables**:
- `MAYA_AI_PROVIDER` (e.g., `gemini`)
- `GEMINI_API_KEY`
- `GEMINI_MODEL` (e.g., `gemini-1.5-flash`)

## Development Status

### Completed Tasks
- Monorepo structure and initial scaffolding
- Clipboard Manager MVP
- AI integration with Gemini provider
- Modular plugin runtime system

### Pending Tasks
- Windows build reliability (audio plugin dependency issues)
- Database integration and migrations
- Rust listener wiring and end-to-end Flutter integration
- CI/CD pipeline automation
- Backend persistence (replace in-memory storage in `maya_sync_service`)

## Next Steps

- Resolve Rust compilation errors (trait implementation issues in `maya_core`)
- Expand test coverage for backend services and Rust modules
- Finalize Docker and CI/CD pipelines

---

**Last Updated**: April 27, 2026