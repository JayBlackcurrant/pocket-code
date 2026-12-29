# pocket-code

Remotely control Claude Code running on a spare Mac from your phone: start tasks, watch
them stream, approve actions, review changes, build & ship to testers, and run the app live with
hot reload — over Tailscale.

## Layout

| Path | What |
|------|------|
| `daemon/` | Node/TypeScript server (Fastify + Claude Agent SDK + SQLite). Runs on the Mac. |
| `app/` | Flutter client (Riverpod + AutoRoute). Pairs with the daemon and drives tasks. |
| `scripts/` | LaunchAgent launcher + plist, and `adb-connect.sh` for live-run testing. |
| `PROJECT_DESCRIPTION.md`, `ROADMAP.md`, `SPRINT_PLAN.md` | What and why, scope, task status. |
| `LIVE_RUN_PLAN.md`, `NEXT_PHASE_IDEAS.md` | Live run (done); Shorebird and CI/CD (ideas). |
| `APP_GUIDE.md` | Every app screen, described. |
| `AGENT_MAC_SETUP.md`, `AGENT_LAUNCHD.md` | Set up the always-on Mac; keep the daemon running. |
| `ADB_CONNECT_TEST.md` | Connect the phone over adb for live runs. |
| `FIREBASE_APP_DISTRIBUTION.md` | Optional: ship through Firebase instead of a Tailscale link. |
| `agent_mac.md`, `app_progress.md` | Progress logs (daemon/Mac side, app side). |
| `RUNNING.md` | How to run the daemon and app (VS Code + terminal). |
| `CLAUDE.md` | Working rules for this repo. |

## Quick start

See **[RUNNING.md](RUNNING.md)**. In short:

```bash
cd daemon && npm ci && source env.sh && npm run dev
```

```bash
cd app && fvm flutter pub get && fvm dart run build_runner build --delete-conflicting-outputs && fvm flutter run
```

## Status

Sprints 1–3 are complete: pair, run tasks, approve, review, commit, build, and ship an APK link.
Sprint 5 (live run with hot reload) is complete on `claude/live-run`, not yet merged into `main`.
Sprint 4 (hardening) is partly done. See [SPRINT_PLAN.md](SPRINT_PLAN.md) for details.
