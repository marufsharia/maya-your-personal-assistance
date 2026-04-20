# Maya Architecture Overview

## Principles

- Local-first by default
- Modular features with plugin-like boundaries
- Keyboard-first UX
- Cross-platform support from one core app

## Runtime Components

- Flutter app hosts UI and feature modules
- FastAPI provides AI endpoints via REST/WebSocket
- SQLite stores local state and history
- Plugin loader enables or disables modules by config
