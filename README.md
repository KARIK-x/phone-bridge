# WhatsApp-to-OpenCode Remote AI Workstation

Control your Mac's OpenCode development environment from anywhere via WhatsApp.

Send natural-language instructions, manage OpenCode sessions/models/agents, queue tasks, monitor progress, and receive completion notifications — all from your phone.

## Features

- **Natural language control** — any WhatsApp message becomes an OpenCode instruction
- **Speak plainly** — "use session X in mode low and fix the bug", "send me ~/Desktop/report.pdf"
- **Full access** — the agent can read, search, edit and run commands on the Mac; answers come back as messages
- **Send files** — `/file <path>` or "send me <path>" delivers documents/images straight to WhatsApp
- **Session management** — list, create, switch OpenCode sessions via `/sessions`, `/session`
- **Model & agent selection** — discover and switch models (`/models`, `/model use`), agents (`/agents`, `/agent`), thinking levels (`/variant` = ctrl+t, `/variants`, `/think`)
- **Task queue** — queue follow-up instructions while busy; process sequentially
- **Proactive notifications** — task start, completion, failure, permission requests, restart
- **Real answers** — the assistant's actual reply is sent back to WhatsApp when a task finishes
- **Permission handling** — `/approve` and `/deny`, or `AUTO_APPROVE=true` for unattended runs
- **Security** — sender allowlist, HMAC-SHA256 webhook verification, duplicate detection, credential-file guard on `/file`
- **Reliability** — supervisor restarts the bridge, tunnel manager re-registers the webhook, caffeinate keeps the Mac awake, structured logging, health checks
- **OpenCode Server API** — uses official `opencode serve` API for structured session/model/agent management
- **WhatsApp Cloud API** — webhook verification, signature validation, chunked text, media uploads

## Architecture

```
Phone (WhatsApp) -> Meta Cloud API -> Cloudflare Tunnel (HTTPS)
  -> Mac: bridge.py HTTP server (:3000)
    -> Security (allowlist + HMAC-SHA256 + dedup)
    -> Message router (commands vs free-form)
    -> Task queue (persistent JSON state)
    -> OpenCode Server API (localhost:4096, password-protected)
    -> tmux (persistent terminal, manual use)
    -> Output monitor + notifications
```

See [ARCHITECTURE.md](ARCHITECTURE.md) for details.

## Commands

| Command | Description |
|---|---|
| `/status` | Session state, task, queue, last activity, model, agent |
| `/tail N` | Last N lines of terminal output |
| `/sessions [N]` | List the most recent N OpenCode sessions |
| `/session current\|new\|<id>` | View/create/switch sessions (id or title fragment) |
| `/models [provider]` | List available models (grouped by provider) |
| `/model current\|use <id>` | View or set active model |
| `/variant [level]` | Cycle/list thinking variants — same as **ctrl+t** |
| `/mode [level]` | Alias for `/variant` |
| `/variants` | List reasoning levels for current model |
| `/think <level>` | Set thinking level |
| `/do [-s <session>] [-v <level>] [-m <model>] <task>` | Set context and run a task in one message |
| `/file <path>` | Send a document/image from the Mac to WhatsApp |
| `/agents` | List available agents |
| `/agent <name>` | Set active agent |
| `/project` | Current project + list projects |
| `/queue` | Pending tasks |
| `/tasks` | Queued tasks |
| `/clear` | Clear queue (with confirmation) |
| `/approve` | Approve permission prompt (only if detected) |
| `/deny` | Reject permission prompt |
| `/stop` | Interrupt current run |
| `/pair <token>` | One-time pairing |
| `/help` | Command list |
| *any text* | Sent to OpenCode as a prompt; the answer is sent back |

### Natural phrasing

| You say | What happens |
|---|---|
| `use session ses_x in mode low and refactor auth` | Switches session, sets variant, runs the task |
| `open a new session and count the .py files` | Creates a session, then runs the task |
| `change model to deepseek-v4.1-flash` | Switches model |
| `set mode to high` | Cycles/sets the variant |
| `show me my last 4 sessions` | Lists recent sessions |
| `what's my status` | Same as `/status` |
| `send me ~/Desktop/report.pdf` | Sends the file |
| `read ~/notes.txt and summarise it` | Agent reads the file and replies |

## Requirements

- macOS (Apple Silicon tested)
- Python 3.9+
- tmux
- OpenCode CLI (authenticated with your subscription)
- WhatsApp Cloud API credentials (Meta Developer account)
- Cloudflare Tunnel (for HTTPS webhook)

## Quick start

1. `cd ~/phone-bridge`
2. `cp .env.example .env` and fill in credentials
3. `bash scripts/start-tmux.sh` (creates tmux session running OpenCode)
4. `python3 bridge.py` (starts the bridge)
5. Expose via Cloudflare Tunnel and register webhook in Meta dashboard

See [SETUP.md](SETUP.md) for exact steps.

## Configuration

All configuration via `.env` (see `.env.example`). Key variables:

| Variable | Description |
|---|---|
| `BACKEND` | `whatsapp` or `telegram` |
| `WHATSAPP_PHONE_NUMBER_ID` | Meta phone number ID |
| `WHATSAPP_ACCESS_TOKEN` | Meta access token (System User recommended) |
| `WHATSAPP_VERIFY_TOKEN` | Webhook verification token |
| `WHATSAPP_APP_SECRET` | App secret for HMAC signature verification |
| `ALLOWED_CHAT_ID` | Your WhatsApp number (digits only, no +) |
| `OPENCODE_WORKDIR` | Working directory for OpenCode (default: home) |
| `TMUX_SESSION` | tmux session name (default: ai-bridge) |

## Security

- Only the configured `ALLOWED_CHAT_ID` can control the system
- Webhook signatures verified via HMAC-SHA256 (constant-time comparison)
- Duplicate messages detected and dropped
- `/file` refuses `.env`, `state.json`, key material and credential directories
- `AUTO_APPROVE=true` gives the agent unattended tool access — enable only on a trusted account
- Secrets never logged or sent to WhatsApp
- See [SECURITY.md](SECURITY.md)

## Testing

```bash
cd ~/phone-bridge
python3 -m pytest tests/ -q
```

54 tests covering: webhook auth, duplicate prevention, task queue, completion markers, permission handling, composite command parsing, file-send guards, notification failures, restart recovery.

## 24/7 Deployment

### Managed by launchd (installed)

```bash
bash scripts/install-launchd.sh     # install + start all three agents
bash scripts/uninstall-launchd.sh   # stop and remove them
```

| Agent | Purpose |
|---|---|
| `com.ashim.ai-bridge` | Runs `scripts/supervise.sh` → restarts `bridge.py` on exit |
| `com.ashim.ai-bridge-tunnel` | Runs `scripts/tunnel.sh` → restarts cloudflared and re-syncs the Meta webhook |
| `com.ashim.ai-bridge-caffeinate` | `caffeinate -s -i` → prevents idle sleep on AC power |

All three use `RunAtLoad` + `KeepAlive`, so they come back after a crash or logout/login.
Logs rotate automatically at 5 MB (`bridge.log`, `bridge.out`).

### Without launchd

```bash
nohup bash scripts/supervise.sh > /dev/null 2>&1 &
nohup bash scripts/tunnel.sh    > /dev/null 2>&1 &
nohup caffeinate -s -i          > /dev/null 2>&1 &
```

The tunnel script updates the WhatsApp callback URL automatically whenever the
quick-tunnel hostname changes, so no manual Meta edits are needed.

### Known limits

- A reboot requires you to log in before LaunchAgents start (normal macOS behaviour).
- A closed MacBook lid still sleeps; `caffeinate -s` needs AC power and an open lid.
- Proactive notifications require the 24-hour WhatsApp window; they fail silently if you
  have not messaged the bot in the last 24 hours (replies to your messages always work).

### Alternative: named tunnel

- Named tunnel config: `cloudflared/config.example.yml`
- Health check: `bash scripts/health-check.sh`
- Diagnostics: `bash scripts/diagnose.sh`

## Project structure

```
phone-bridge/
├── bridge.py              # Main application
├── opencode_api.py        # OpenCode Server API client
├── .env.example           # Config template
├── .gitignore
├── requirements.txt       # No dependencies (stdlib only)
├── README.md
├── SETUP.md
├── ARCHITECTURE.md
├── SECURITY.md
├── cloudflared/           # Tunnel config
├── launchd/               # LaunchAgent plists
├── scripts/               # start-tmux, install-launchd, health-check, diagnose, stop
└── tests/                 # Automated tests
```

## License

Personal use.