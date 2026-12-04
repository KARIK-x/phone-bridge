# Architecture

## Data flow

Phone (WhatsApp) -> Meta Cloud API -> Cloudflare Tunnel -> Mac webhook server (bridge.py) -> security/auth -> message router -> task queue -> OpenCode Server API (localhost) -> completion detector -> assistant reply + notifications back to WhatsApp.

tmux is kept only for manual terminal access and `/tail`; it is no longer the transport for prompts or output.

## Components (bridge.py)

- Config: env vars loaded from .env (stdlib, no python-dotenv).
- State: JSON file (state.json) holding the active OpenCode session, preferred model, serve password, seen message IDs and task queue.
- Chat backends: Telegram (polling) and WhatsApp (webhook). Unified send_chat().
- Security: sender allowlist, HMAC-SHA256 signature verification (constant-time), duplicate-message detection.
- Command router: slash commands are handled locally (sessions, models, agents, queue, permissions) and never forwarded as prompts.
- Task manager: state machine (idle/running/waiting_permission), persistent queue, completion/failure detection from session metadata.
- HTTP server: /health, /webhook (GET verify + POST messages).
- Watchdog: keeps the tmux session and the active OpenCode session available.

## Task states

RECEIVED (implicit) -> QUEUED -> RUNNING -> WAITING_FOR_APPROVAL -> COMPLETED/FAILED/CANCELLED/INTERRUPTED.

## OpenCode integration

Uses OpenCode's local `serve` HTTP API (`opencode_api.py`), bound to 127.0.0.1 with HTTP Basic auth:

- Prompts: `POST /api/session/:id/prompt` with an explicit model (`{"id","providerID","variant"}`).
- Completion: compared against a baseline captured at task start (`time.idle` advancement, or `outcome` change). Both baselines are module globals, so the watcher sees them.
- Permissions: `GET /api/session/:id/permission`; replies via `/permission/:id/reply`.
- Discovery: `/api/model`, `/api/agent`, `/api/project` need a `directory` query parameter.
- Replies: `GET /api/session/:id/message` returns assistant messages. Its `content` array is populated for recently streamed messages but can come back empty for older ones, so `last_assistant_text()` falls back to a read-only query against `~/.local/share/opencode/opencode.db` (`session_part` rows with `type = 'text'`).

The assistant's final answer is forwarded to the chat (`FORWARD_ANSWERS=true`); the metadata summary is only sent when no answer text is found.

## Persistence

- state.json: active session id, preferred model, seen message IDs (bounded 1000), task queue.
- OpenCode stores its own history in SQLite (`~/.local/share/opencode/opencode.db`); the bridge only reads it as a fallback.

## Notifications

Configurable via NOTIFY_ON_* env vars. Sent via send_chat (chunked to 3500 chars). Outbox/retry not yet implemented (noted as limitation).

## Deployment

- LaunchAgent (launchd) with KeepAlive + RunAtLoad.
- caffeinate -s in plist to prevent sleep on AC power.
- Cloudflare Tunnel for HTTPS. Quick tunnels (`*.trycloudflare.com`) are ephemeral and get invalidated by Cloudflare; a named tunnel is required for a permanent Meta webhook URL.
