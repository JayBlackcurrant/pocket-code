# relayd — PocketCode daemon

Runs on the Mac. Drives Claude Code via the Agent SDK, manages git task branches, builds,
live runs, and distribution for the registered Flutter projects. See `../PROJECT_DESCRIPTION.md`.

## Status

Sprints 1–3 and 5 are built; Sprint 4 (hardening) is partly done. Task status is in
[`../SPRINT_PLAN.md`](../SPRINT_PLAN.md), history in [`../agent_mac.md`](../agent_mac.md).

| Area | Code | What it does |
|------|------|--------------|
| Config and guardrails | `src/config/`, `src/guardrails.ts` | Env loader that refuses `0.0.0.0`; per-project manifests; staging-only rules |
| Pairing and auth | `src/auth/`, `src/cli/pair.ts` | One-time QR codes; bearer tokens stored as hashes and compared in constant time |
| Projects and files | `src/registry/`, `src/fs/` | Path allowlist (blocks `..` and symlink escapes); capped file reads and writes |
| Git | `src/git/gitService.ts` | One branch per task (`claude/<slug>`) in the project checkout; diff, commit, revert, push, discard |
| Agent | `src/agent/` | Runs the Agent SDK `query()`; permission rules, phone approvals with a timeout, sandbox, resume, crash recovery |
| Checkout sharing | `src/checkoutGuard.ts` | One task and one live run per project, and only on the same branch |
| Builds | `src/build/` | One build at a time; release notes; signed APK download links (or Firebase) |
| Live run | `src/run/` | Finds the phone over adb; runs `flutter run --machine`; reload, restart, auto-reload, debug console |
| Notifications | `src/notify/` | In-app inbox built from task and build events; no external push |
| Storage | `src/db/` | SQLite. Events are written with a monotonic `seq` before they are streamed |
| API | `src/server.ts` | Fastify REST + WebSocket. Everything needs a device token except `/healthz`, `/pair` and the token-signed `/builds/:id/apk` |

Every WebSocket stream takes `?since=<seq>`: it replays missed events, then sends live ones. The main
routes are listed in [`../PROJECT_DESCRIPTION.md`](../PROJECT_DESCRIPTION.md) section 9.

## Pairing a phone

On the Mac, with the daemon running:

```bash
npm run pair   # prints a QR (and a paste-able pocketcode:// link); valid ~5 min
```

The phone scans it and calls `POST /pair` to receive its bearer token (returned once).
For a phone over Tailscale, set `RELAYD_ADVERTISE_URL` to the Mac's MagicDNS URL first so
the QR points at the right host.

## Project manifests

Each registered repo has a manifest in `config/projects/<id>.yaml`. It is the only thing
that differs per project; the daemon services are generic and read from it. The pilot
example is `config/projects/hedged.yaml` (staging only, production actions forbidden).

## Run locally

```bash
npm install
# .env is only read by the VS Code launch config; in a terminal, export the same
# variables first (see ../RUNNING.md). Defaults bind to 127.0.0.1:8787.
npm run dev
# public:
#   curl localhost:8787/healthz
# pair to get a token (run in another shell): npm run pair  -> copy the code
#   TOKEN=$(curl -s -XPOST localhost:8787/pair -H 'content-type: application/json' \
#            -d '{"code":"<code>","deviceName":"dev"}' | jq -r .token)
# authenticated:
#   curl localhost:8787/projects -H "authorization: Bearer $TOKEN"
#   curl localhost:8787/projects/hedged/build-command -H "authorization: Bearer $TOKEN"
#   curl "localhost:8787/projects/hedged/build-command?flavor=production" -H "authorization: Bearer $TOKEN"  # 409 guardrail
```

## Checks

```bash
npm run typecheck
npm test
```

`npm run lint` currently fails because no ESLint config is committed yet.

## Security notes (see root CLAUDE.md)

- Binds to `127.0.0.1` or the Tailscale interface only — never `0.0.0.0`.
- Claude credentials come from env/Keychain (API key or Team credits). Never read
  subscription login tokens from `~/.claude`.
- The daemon pushes branches; the agent never runs `git push`.
