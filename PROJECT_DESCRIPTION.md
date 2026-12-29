# Project Description: PocketCode (working name)

> Working name is a placeholder. Rename freely.
> Current status is in [`SPRINT_PLAN.md`](SPRINT_PLAN.md); screens are in [`APP_GUIDE.md`](APP_GUIDE.md).

## 1. One-line summary

A Flutter mobile app that remotely controls Claude Code running on a spare MacBook, so a Flutter developer can request code changes, review diffs, and send a test build to testers, all from a phone.

## 2. Problem

- Claude Code only runs where the repo lives (the Mac). Away from the desk, there is no good way to start tasks, approve actions, review changes, or ship a test build.
- Anthropic's Remote Control covers chat and approvals, but not a one-tap "build and send to testers" flow or a Flutter-focused review experience.

## 3. Goals

1. Start, follow, and cancel Claude Code tasks on the Mac from the phone.
2. Approve or deny Claude's risky actions (shell commands, edits) from the phone.
3. Review code changes: file list, per-file diff, code viewer.
4. Commit, push a branch, and revert or discard changes from the phone.
5. Build an Android APK on the Mac and share it with testers, with AI-written release notes.
6. Get notified when a task finishes, needs approval, or a build is ready.
7. Run the app live on the phone with hot reload (added after the MVP; see [`LIVE_RUN_PLAN.md`](LIVE_RUN_PLAN.md)).

## 4. Non-goals (MVP)

- iOS builds, TestFlight, or Apple signing (testers are Android only).
- Multi-user or multi-tenant use. Single user, personal tool.
- A full code editor. Changes go through Claude; the one exception, added in Sprint 5, is a small
  editor for a task's changed files during a live run.
- Running Claude Code on the phone or in a cloud sandbox.
- Publishing the client app to the Play Store or App Store (sideload only).

## 5. User

One Flutter developer (the owner) with a Claude Team account and one spare MacBook.

## 6. Setup facts and assumptions

| # | Item | Status |
|---|------|--------|
| 1 | Claude Code runs on a spare **MacBook**, kept awake, lid open, plugged in | Confirmed |
| 2 | Testers use **Android only** | Confirmed |
| 3 | Claude plan: **Team** | Confirmed |
| 4 | Builds run on the same Mac | Assumption (flag: move to CI if the Mac is unreliable) |
| 5 | Personal use, one user | Assumption |
| 6 | Server authenticates to Claude with an **API key or the Team plan's bundled API credits**, never with copied subscription login tokens | Safe default (Anthropic's rules on this changed several times in 2026; re-check before relying on it). **Not what runs today:** the agent Mac has neither variable set and uses the logged-in Claude Code session; see open question 3 |
| 7 | Remote access via **Tailscale only**, no public ports | Safe default |

## 7. System overview

```
Phone (Flutter app)
   │  HTTPS + WebSocket over Tailscale (private network)
   ▼
MacBook (dedicated macOS user "agent")
   relayd (Node/TypeScript daemon, LaunchAgent)
    ├─ REST + WebSocket API (Fastify)
    ├─ Agent runner (Claude Agent SDK, one query per task)
    ├─ Git service (one task branch per project, run in place)
    ├─ Build service (flutter build apk → signed download link)
    ├─ Run service (flutter run on the phone via adb over Tailscale)
    ├─ SQLite (tasks, events, approvals, builds, runs, notifications, devices)
    └─ Notification feed (in-app inbox over WebSocket, no external push)
```

### Components

| Component | Responsibility |
|-----------|----------------|
| **Flutter app** (`/app`) | UI: projects, task stream, approvals, diff/code viewer, builds, live run, notifications |
| **Daemon** (`/daemon`) | Runs Claude Code via Agent SDK, manages git task branches, builds, notifications, API |
| **Docs** (repo root) | Project description, sprint plan, roadmap, setup guides, progress logs |

## 8. Key design decisions

| Decision | Choice | Why |
|----------|--------|-----|
| Daemon language | TypeScript (Node LTS) | Agent SDK is first-class in TypeScript |
| Driving Claude Code | Claude Agent SDK `query()` | Gives cancel, resume, permission callback (`canUseTool`), and streaming |
| Task isolation | One task at a time per project, run in the checkout on branch `claude/<slug>`; edits contained to the project dir | Simple model; builds see local/gitignored files; clean diff base |
| Event delivery | Every event stored in SQLite with a sequence number, then streamed | Phone can disconnect and replay missed events with `since=<seq>` |
| Approvals | Parked `canUseTool` promise, resolved from the phone | Agent keeps waiting while the phone is offline |
| Remote access | Tailscale, daemon bound to Tailscale interface or localhost behind `tailscale serve` | No public exposure, end-to-end encrypted |
| App-to-daemon auth | Per-device bearer token (QR pairing), hash stored on Mac, revocable | Simple and strong enough for one user |
| State management (app) | Riverpod | Good fit for stream-heavy UI |
| Build and distribute (Android) | Manifest build command, then the daemon serves the APK over Tailscale HTTPS as a signed, expiring link | No Google service account; the trade-off is that testers must be on the tailnet. Firebase App Distribution is still supported as an option |
| Notifications | Daemon-only in-app inbox, replayed on reconnect | No extra service or account; the trade-off is no alert while the phone is off the tailnet |
| Release notes | Ask the same Claude session for tester-facing notes | Context is already loaded |

## 9. API surface (v1)

| Method and path | Purpose |
|---|---|
| `POST /pair` | Exchange a one-time pairing code for a device token |
| `GET /projects`, `POST /projects` | List projects; validate a candidate repo path (allowlisted paths only) |
| `GET /projects/:id/tree`, `/files`, `/search`, `/branches`, `/tasks` | Browse the checkout, search files, list branches and recent tasks |
| `POST /projects/:id/tasks` | Create the task branch and start a task (409 if one is already active) |
| `POST /tasks/:id/continue` | Follow-up prompt on the same session and branch |
| `POST /tasks/:id/cancel` | Interrupt a running task |
| `GET /tasks/:id/permissions`, `POST /tasks/:id/permissions/:toolUseId` | List pending tool calls; allow or deny a pending tool call |
| `GET /tasks/:id/diff/summary`, `GET /tasks/:id/diff?path=` | Changed files, then one file's patch |
| `GET /tasks/:id/files?path=` | Read file contents |
| `POST /tasks/:id/file` | Save a hand edit (only while the task's branch is checked out) |
| `GET /tasks/:id/review-status` | Whether changes are committed and ready to build |
| `POST /tasks/:id/commit`, `/revert`, `/push`, `/discard` | Git actions |
| `POST /projects/:id/builds`, `GET /builds/:id` | Queue and track an Android build |
| `POST /builds/:id/cancel`, `/retry`, `/upload` | Control a build; share it with testers |
| `GET /builds/:id/apk?t=<token>` | APK download, gated by a signed, expiring token instead of the device token |
| `GET /projects/:id/devices?host=`, `POST /projects/:id/runs` | Find the phone over adb; start a live run |
| `POST /runs/:id/reload`, `/restart`, `/stop` | Control a live run |
| `GET /notifications`, `POST /notifications/read` | Notification inbox |
| `GET /devices`, `POST /devices/:id/revoke` | List paired phones; revoke one |
| `WS /tasks/:id/stream`, `/builds/:id/stream`, `/runs/:id/stream`, `/notifications/stream` (`?since=<seq>`) | Event streams with replay |

## 10. Security requirements

1. Daemon never listens on a public interface.
2. Agent runs as a dedicated **non-admin** macOS user that owns only `~/workspaces`.
3. No production credentials, personal SSH keys, or browser profiles on that user.
4. Claude Code sandbox on (filesystem and network). Network allowlist: pub.dev, GitHub, Google Maven, Firebase.
5. Permission rules: auto-allow edits inside the project dir (paths that escape it are denied) and `flutter analyze`, `flutter test`, `dart format`, read-only git. Everything else needs phone approval. Deny `sudo`, `rm -rf`, `curl | sh`, keychain commands, and `git push` by the agent (the daemon pushes).
6. `bypassPermissions` mode is never used.
7. Secrets (API key, Firebase service account, tokens) live in the agent user's Keychain or a `0600` env file, outside any repo Claude can read.
8. Sensitive actions in the app (push, build and distribute, "always allow") require biometric confirmation.
9. GitHub access via a fine-grained token scoped to specific repos; `main` protected so only `claude/*` branches can be pushed.

## 11. Operational requirements (MacBook)

- Lid open, plugged in, screen brightness at zero, or an external display for closed-lid use.
- Sleep disabled (`pmset`), plus `caffeinate -i` inside long jobs.
- Charge limit enabled to protect the battery.
- Daemon runs as a **LaunchAgent** (not a LaunchDaemon) with `KeepAlive`.
- External uptime ping so an outage alerts the owner.
- FileVault decision: on (safer; Mac waits at unlock screen after a power cut) or off with auto-login (unattended, but less secure).

## 12. Success criteria (MVP)

- From the phone on mobile data (via Tailscale), start a task, see streamed output, approve one command, and see the result.
- Review all changed files and their diffs, then commit and push a branch.
- One tap produces an APK that testers can install, with release notes, within 10 minutes.
- A task survives the phone going offline for 30 minutes and the app replays all events on reconnect.
- No port is reachable from the public internet.

## 13. Risks

| Risk | Mitigation |
|------|------------|
| Anthropic credential or billing rules change again | Use API key or bundled credits; keep Remote Control as a fallback |
| Rate limits stall tasks | Surface limit errors in the app; cap concurrency to 1-2 tasks |
| Agent damages repo or leaks secrets | Edit-path containment to the project dir, task branch (base protected), sandbox, dedicated user |
| MacBook sleeps or runs out of battery | `pmset`, plugged in, charge limit, uptime alert |
| Large diffs or logs freeze the app | Paginate per file, virtualized lists, size caps (about 3,000 lines or 500 KB per file) |
| Android build fails on the Mac | Pin Flutter and Java versions; fall back to CI |

## 14. Open questions

1. ~~Which Flutter repos will be registered first?~~ `hedged-core-app`, staging only.
2. ~~Which tester groups exist in Firebase App Distribution?~~ Not needed with Tailscale-served links.
3. How should the daemon authenticate to Claude? The safe default (section 6, item 6) is an API key or Team credits, but the setup guides and the agent Mac use the logged-in Claude Code session. Decide which one is right, then align the docs.
4. Is Remote Control enabled for the Team account? (Admin setting may apply.)
5. FileVault on or off?
