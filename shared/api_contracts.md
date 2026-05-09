# API Contracts

## Rust Core FFI Contract (Draft)
- `health() -> string`
- `start_listener() -> bool`
- `stop_listener() -> bool`
- `get_latest_items(limit: int) -> json`

## AI Service HTTP Contract
- `GET /health`
- `POST /rewrite`
- `POST /summarize`
- `POST /translate`
