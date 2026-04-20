# Maya

Tagline: "Your Personal Assistance"
Developer: Maruf Sharia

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
