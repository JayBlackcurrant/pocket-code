# Agent Mac — progress log

> **Cross-device progress log for the Mac / daemon / infra side of PocketCode.**
> Partner file: [`app_progress.md`](app_progress.md) (Flutter app side).
> Both Claude Code instances read **both** files at the start of every session so the two
> devices stay in sync. See `CLAUDE.md` → "Progress tracking".
>
> **Conventions:** newest entry on top of the Log. Keep secrets OUT — no bearer/pairing
> codes, API keys, or tailnet/MagicDNS names (those live only in `daemon/env.sh`, git-ignored).

**Last updated:** 2026-12-29 — docs refresh, no code changes (see Log). Last feature work, 2026-10-16: ✅ **Feature 1 (live run) VERIFIED END-TO-END on the real phone** (user-confirmed: discover → run → reload/restart/stop → auto-reload after a Claude edit → manual edit → debug console → base run → switch-to-app → concurrency gate → re-arm, all over the tailnet). Daemon complete: S5-01…07 + S5-12 write endpoint + S5-14 VM-service debug console; **266 tests**. See `app_progress.md` for the app side (S5-08…15). Earlier today: **S5-00 connectivity spike** — cellular adb proven via fixed-port `adb tcpip 5555` over the tailnet (same command on Wi-Fi/cellular/both, reconnect via saved pairing); hands-off **reboot re-arm blocked on ColorOS 15** (root or manual); `scripts/adb-connect.sh` now tries `:5555` first + parallel scan. Earlier (2026-10-11): tasks run in the project checkout on a `claude/<slug>` branch (no worktrees), one at a time per project, with edit-path containment; keyless Tailscale-served APK link; Sprint 3 daemon complete; SDK 0.1.77→0.3.296

---

## Status snapshot

| Area | State |
|------|-------|
| Daemon Sprint 1 (S1-01…S1-07) | ✅ present & passing |
| Daemon Sprint 2 (S2-01/02/03/05/06/09) | ✅ pulled & running here; tests passing |
| Daemon Sprint 3 (S3-01/02/03/04/05/08) | ✅ complete. Task → review → commit → build → install was tested on a real phone (`NEXT_PHASE_IDEAS.md`). Firebase upload was never exercised and is not in use |
| Notifications (S3-05) | ✅ self-contained — daemon derives notifications from task/build events; phone reads over tailnet (live + replay). ⚠️ no off-tailnet push (needs an external relay; see log) |
| Distribution method | ✅ **Tailscale-served APK link** (keyless; no Google service account) — on `main`. Daemon serves the APK over its own HTTPS and returns a signed, expiring `/builds/:id/apk?t=…` link. Replaces Firebase (that path kept, still optional). Trade-off: testers must be on the tailnet. |
| Agent SDK version | ✅ **0.3.296** (upgraded from 0.1.77; required zod 3→4) — fixes the duplicate-`tool_use`-id 400 |
| Runner error logging | ✅ added — `agent run returned an error result` / `task failed` → daemon log |
| Mac setup (clean clone → running) | ✅ done per `AGENT_MAC_SETUP.md` |
| `hedged` project resolution | ✅ `active` (`/healthz` → `{"ok":true,"projects":1}`) |
| Tailscale HTTPS exposure | ✅ `serve` active, **tailnet-only** (no public Funnel) |
| Device pairing | ✅ paired & connected; re-paired 2026-10-10 after restarts |
| Live agent task (end-to-end) | ✅ working from the phone since the SDK upgrade (the earlier 400 was an SDK bug) |
| Always-on service (S4-01 LaunchAgent) | 🟡 **files ready** (`scripts/` + `AGENT_LAUNCHD.md`) — install on this Mac to get crash/reboot survival; not yet installed |
| Daemon currently running? | ❔ not checked since October — check `/healthz` on the Mac |
| Live Run S5-00 (connectivity spike) | ✅ **cellular proven** via fixed-port `adb tcpip 5555` over the tailnet (same cmd on Wi-Fi/cellular/both, no toggling; reconnect via saved pairing). ⛔ hands-off **reboot re-arm blocked on ColorOS 15** (an app can't start the adb listener — root or manual). Hot-reload latency not yet captured. Throwaway spike — no daemon code. |
| Live Run S5-01 (daemon data layer) | ✅ `RunStore` + `RunLog` + schema (`runs`, `run_events`) on branch `claude/live-run`; wired as singletons in `index.ts`. No `RunService`/routes yet. |
| Live Run S5-02 (run-session spawn) | ✅ `src/run/runSession.ts`: pure `parseFlutterMachineLine` + `createRunSessionEngine` (line buffer, appId tracking, reload/restart/stop request↔response) + `makeSpawnRunSession` (retained child, stdin control, caffeinate). Real-spawn stdin round-trip tested. |
| Live Run S5-03 (RunService) | ✅ `src/run/runService.ts`: one `flutter run --machine` session per project; maps events → `RunLog`/`RunStore`; `start`/`reload`/`restart`/`stop`/`stopAll`; `recoverInterrupted`. Wired in `index.ts` + `ServerDeps`. |
| Live Run S5-04 (concurrency gate) | ✅ `src/checkoutGuard.ts` (`CheckoutGuard`): a task + a run coexist only on the **same branch**; one task + one run per project; fresh task start refused while a run is live; shared instance wired into AgentRunner (replaces `activeProjects`) + RunService via `index.ts`. Discard refused (409) while a run is live on the task's branch. |
| Live Run S5-05 (routes + WS) | ✅ `server.ts`: `POST /projects/:id/runs` (→201, `RunBusyError`/`RunError`→409), `GET /projects/:id/runs`, `GET /runs/:id?tail=`, `GET /runs/:id/logs?since=`, `POST /runs/:id/{reload,restart,stop}`, `WS /runs/:id/stream?since=` (verbatim clone of the build stream). |
| Live Run S5-06 (device discovery) | ✅ `src/run/deviceService.ts` (`DeviceService`): adb connect cascade (fixed :5555 → **parallel** scan → `adb connect` → confirm via `adb devices` + `flutter devices --machine`) + link quality from `tailscale status`; shell-out behind an injectable `DeviceRunner` (`realDeviceRunner` = spawn + `net` probe). `GET /projects/:id/devices?host=` (400 bad host, 409 inactive). |
| Live Run S5-07 (auto-reload) | ✅ RunService subscribes to AgentRunner's event stream (`taskEvents`); a `task.completed` for a task on a live run's **same branch** → debounced (400ms) hot reload (`run.autoreload` event then `reload`). Guards: only when run is `running` + session active; `dispose()` clears the subscription + timers. Typecheck clean, **247 tests** (+4). **Daemon side of Feature 1 COMPLETE (S5-01…07).** Next: Flutter app. ⚠️ no real `adb`/`flutter run` exercised yet. |

---

## Environment (this Mac)

- **Repo:** `~/workspaces/pocket-code` (daemon in `daemon/`). *Note: `AGENT_MAC_SETUP.md` calls it `claude-app`; folder name doesn't matter — resolution keys off `AGENT_HOME`.*
- **Managed project:** `~/workspaces/hedged-core-app`, on branch **`stag`** (switched from `main` during setup; matches manifest `git.base: stag`).
- **Node:** v24.10.0 · **Claude auth:** logged-in Claude Code subscription (no `ANTHROPIC_API_KEY` / `CLAUDE_CODE_OAUTH_TOKEN` set — intentional).
- **Daemon bind:** `127.0.0.1:8787` (never `0.0.0.0`). Fronted by `tailscale serve` HTTPS → `127.0.0.1:8787`.
- **Per-machine config:** `daemon/env.sh` (git-ignored) holds real paths + the MagicDNS advertise URL.

---

## Runbook (quick)

```bash
# start daemon (keeps running through sleep)
cd ~/workspaces/pocket-code/daemon && source env.sh && caffeinate -dimsu npm run dev
# health
curl -s http://127.0.0.1:8787/healthz          # -> {"ok":true,"projects":1}
# re-pair a phone (one-time code; scan the QR from the terminal, not from chat)
cd ~/workspaces/pocket-code/daemon && source env.sh && npm run pair
# tailscale exposure
tailscale serve status
```

---

## Next up (Mac / daemon side)

- [x] Daemon SDK upgrade + zod 4 + runner logging — **committed by the user as `3e0a721` on `main` and pushed** (dev side can pull). *(Landed directly on `main`, not a `claude/` branch.)*
- [x] Re-verify a live agent task from the phone after the SDK upgrade.
- [x] Merge `claude/tailscale-distribution` — on `main`.
- [ ] **Merge `claude/live-run` into `main`** (Sprint 5, 18 commits ahead), then `git pull` + restart here.
- [ ] **Decide how the daemon authenticates to Claude:** the planning docs say API key or Team credits; this Mac uses the logged-in session (`PROJECT_DESCRIPTION.md`, open question 3).
- [ ] **Add an ESLint config** so `npm run lint` works.
- [ ] **App (dev side):** relabel 3 "Firebase" strings — `app/lib/src/builds/ui/builds_page.dart:578,581` ("Copy Firebase link" / console fallback) and `app/lib/src/builds/build_feed.dart:85` ("Uploading to Firebase…"). Cosmetic; the link already works.
- [ ] Optional: set `RELAYD_DOWNLOAD_SECRET` in `env.sh` so download links stay valid across daemon restarts (else a fresh per-process secret invalidates old links on restart).
- [x] Full end-to-end (build → install) with a real staging APK.
- [ ] **S4-01** — **install** the LaunchAgent on this Mac: follow `AGENT_LAUNCHD.md` (copy the
  plist to `~/Library/LaunchAgents`, `launchctl load -w`, enable auto-login for reboot). Files
  are committed (`scripts/relayd-launchd.sh`, `scripts/com.pocketcode.relayd.plist`).
- [x] ~~Confirm where task worktrees land~~ — worktrees were dropped. `RELAYD_WORKSPACES_DIR` is still parsed but nothing uses it.
- [ ] **S4-05 hardening:** `permissionRules` `git push` deny regex misses `git -C <path> push` — tighten it.
- [ ] Confirm **S2-04 "Always allow"** behavior — no server-side rule persistence yet; check whether it re-asks on the next identical tool.
- [ ] `npm audit`: 6 vulns (3 moderate / 1 high / 2 critical) — triage before the hardening sprint (don't `--force` blindly).

---

## Log

### 2026-12-29 — docs refresh (no code changes) — dev side
Branch `claude/docs-refresh`, **based on `claude/live-run`** (which is 18 commits ahead of `main`), so
merge live-run first or together with this.
- Corrected paths (`docs/` and `scripts/distribute.sh` never existed), sprint status, worktree and
  Firebase/FCM descriptions, the API table, both READMEs, and the setup guides. Added the live-run and
  code-editor screens to `APP_GUIDE.md`.
- Refreshed the snapshot and next-up list above, and restored the missing heading on the S3-05 entry.
  Other old log entries are unchanged.
- **Checked:** claims compared with the code and git history. **Not run:** daemon or app tests, and
  nothing on the agent Mac was checked (LaunchAgent install, whether the daemon is running).

### 2026-10-16 — S5-14 (daemon) debug console via the Dart VM Service — dev side
`flutter run --machine` forwards app stdout (→`run.log`); the VM Service adds what a real debug
console shows and stdout doesn't: `dart:developer.log` records (levels + logger names) and
structured Flutter errors. The daemon is Node, so we speak the VM Service JSON-RPC directly over a
WebSocket (no Dart `vm_service` pkg). Branch `claude/live-run`.
- **`src/run/vmService.ts`:** `parseVmEvent` (pure) decodes `Logging` records (level→FINE/INFO/
  WARNING/SEVERE, logger name, appended error), `Extension`→`Flutter.Error` (description), and
  `WriteEvent` (base64). `createVmServiceClient({url,onEntry,factory?})` — on open sends
  `streamListen` for **Logging + Extension** (deliberately NOT Stdout/Stderr, to avoid duplicating
  `app.log`), parses `streamNotify` events → `ConsoleEntry{source,level,text}`; injectable
  `VmSocket` so it's testable; real factory uses Node's global `WebSocket`.
- **RunService:** new `connectVmService` dep (default = real client). On a `debugPort` event with a
  `wsUri`, connect and persist each entry as **`run.console`**; close the client on run exit /
  dispose (one per run, replaced if debugPort fires again). The `wsUri` is the host-forwarded VM
  URI flutter sets up over adb, so it's reachable from the Mac.
- **Tested:** typecheck clean, **266 tests** (+10): `vmService.test.ts` (parser: Logging/error/
  Flutter.Error/WriteEvent/ignored; client: subscribes on open, surfaces entries, ignores
  responses/garbage, close) + RunService (connects on debugPort, persists run.console, closes on
  exit; skips when no ws URI). Global WebSocket typed via `@types/node` undici-types.
- **Not exercised:** a real VM Service connection (needs a live `flutter run` on a device).

### 2026-10-16 — S5-12 (daemon) manual file write endpoint — dev side
Backs the app's manual code editor (Phase 2). Branch `claude/live-run`.
- **`writeFileSafe`** (`src/fs/fileReader.ts`): path-safe write via `safeResolveWithin` (rejects
  `..`/symlink escapes → `PathNotAllowedError`), creates missing parent dirs inside the project,
  refuses to overwrite a directory (`NotAFileError`), caps content at 1 MiB (`FileTooLargeError`).
- **`GitService.currentBranch`** made public (was private) for the branch guard.
- **`POST /tasks/:id/file`** `{path, content}` (`server.ts`): writes to the task's project checkout
  **only when the task's branch is the one checked out** (409 otherwise — never edit the wrong
  branch); 403 on path escape, 400 on a directory/invalid body, 413 too large. On success, if a run
  is live + running on that branch it fires a hot reload (`flutter run` doesn't auto-watch files) and
  returns `{ok, path, bytes, reloadTriggered}`.
- **Tested:** typecheck clean, **256 tests** (+9): `fileWriter.test.ts` (create/overwrite/escape/
  dir/too-large) + `fileWrite.test.ts` integration against a real temp repo (write 200 + file on
  disk, `..`→403, wrong-branch→409, auth/body). No biometric gate (not in CLAUDE.md's sensitive
  list; low-friction edit loop).

### 2026-10-15 — S5-07 auto-reload after a Claude edit — dev side
The daily-loop payoff: edit via Claude → the live run hot-reloads on its own. Completes the daemon
side of Feature 1 (S5-01…07). Branch `claude/live-run`.
- **RunService** gained an optional `taskEvents` dep (an `onEvent` source — AgentRunner). On
  `task.completed`, it looks up the task's project + branch; if a run is **active on that same
  branch** and `running` with a live session, it schedules a **debounced** (400ms, configurable)
  hot reload — coalescing a burst of completions into one. Emits `run.autoreload {taskId}` then
  calls `reload`. Timers `unref()`'d; cleared on run exit; `dispose()` unsubscribes + clears them.
- **Wiring:** `index.ts` now creates `AgentRunner` before `RunService` and passes
  `taskEvents: runner`; shutdown calls `runService.dispose()` before `stopAll()`.
- **Tested:** typecheck clean, **247 tests** (+4): reloads on a same-branch completion (+ emits
  `run.autoreload`), ignores a different branch, debounces a burst into one reload, and does nothing
  before the app has started (status still `starting`). Fake task-event source + fake spawn.
- **Daemon side of Feature 1 is done.** Remaining: the Flutter `/app` run feature (S5-08…11) and a
  real end-to-end against the armed phone (no real `adb`/`flutter run` has executed yet).

### 2026-10-15 — S5-06 device discovery (adb connect cascade) — dev side
First daemon code that shells out to real `adb`/`flutter`/`tailscale` — kept behind an injectable
runner so the cascade is unit-testable. Branch `claude/live-run`. Completes the daemon side of
Feature 1 (live run), S5-01…06.
- **`src/run/deviceService.ts` (`DeviceService`):** `discover({projectId, host})` runs the cascade —
  try the fixed `:5555` (`adb tcpip` convention) → else **parallel** TCP scan of a range
  (`mapLimit`, concurrency 128) → `adb connect` the first open port → confirm it shows as `device`
  in `adb devices` → best-effort `flutter devices --machine` (in the project cwd, fvm/system per
  manifest) for visibility + name → link quality from `tailscale status`. Returns
  `{host, port, connected, reArmNeeded, quality, devices[]}`; `reArmNeeded:true` when nothing
  answers (ColorOS post-reboot case). `DeviceError` for an inactive project.
- **Injectable `DeviceRunner`** (`run` + TCP `probe`); `realDeviceRunner` = shell-free `spawn`
  (with timeout/kill) + `net.connect` probe. Pure parsers exported: `parseAdbDevices`,
  `parseFlutterDevices` (tolerant JSON), `parseLinkQuality` (direct/relay/unknown).
- **Route:** `GET /projects/:id/devices?host=` — the phone passes its **own** tailnet IP (host
  validated as a safe argv token; keeps tailnet names out of daemon config). 400 bad/missing host,
  409 inactive project. Wired into `ServerDeps` + `index.ts` (+ the 3 test call-sites).
- **Tested:** typecheck clean, **243 tests** (+8): cascade (fixed-port hit, scan fallback,
  nothing→reArmNeeded, adb-missing→reArmNeeded, inactive→DeviceError) + the three parsers. Fake
  `DeviceRunner`, small scan range.
- **Next:** S5-07 auto-reload after a Claude edit (RunService subscribes to AgentRunner.onEvent,
  debounced), then the Flutter app side. **No real adb/flutter run has executed yet** — needs the
  armed phone from S5-00; worth a real end-to-end now that the daemon chain is complete.

### 2026-10-15 — S5-05 run routes + WebSocket (phone-facing API) — dev side
Exposes the run session to the phone, mirroring the build routes/stream. Branch `claude/live-run`.
- **Routes (`server.ts`, authed):** `POST /projects/:id/runs` `{deviceSerial, taskId?, flavor?}`
  → 201 run row (`RunBusyError`/`RunError`/`GuardrailError`→409); `GET /projects/:id/runs` (list);
  `GET /runs/:id?tail=` (row + log tail, default 50; `tail=0` omits); `GET /runs/:id/logs?since=`
  (replay); `POST /runs/:id/reload` and `/restart` (return the `{ok,code,message}` control result —
  a failed reload is 200 ok:false; unknown run 404; not-active 409); `POST /runs/:id/stop`
  (202 `stopping`, 409 if not active); **`WS /runs/:id/stream?since=`** — a verbatim clone of the
  build stream (subscribe-before-replay buffering, `since=` catch-up, `stream.caughtup`).
- Schemas: `StartRunBody`, `RunTailQuery`. `RunError`/`RunBusyError` imported as values for the 409
  mapping. `StoredRunEvent` typed on the WS send.
- **Tested:** typecheck clean, **235 tests** (+7): `src/run/runRoutes.test.ts` via `app.inject`
  against a real `buildServer` with a fake-spawn `RunService` — auth required (401), invalid body
  (400), start 201 + second start 409, get row + tail + 404, list + logs replay, reload result +
  404, stop 202 → row stopped. WS not re-tested (identical to the covered build stream).
- **Not done:** S5-06 device discovery (`GET /projects/:id/devices` running the adb connect
  cascade — the first piece that shells out to real adb/flutter, behind an injectable runner), then
  the Flutter app side (`app_progress.md`). No real `flutter run` exercised yet.

### 2026-10-15 — S5-04 concurrency gate: run + task share a checkout (same branch) — dev side
The doc's open "concurrency" question (`LIVE_RUN_PLAN.md` §4.3). Tasks run in place in the one
project checkout and a live run holds that same checkout, so they may coexist **only on the same
branch** (Claude edits the branch, the run hot-reloads from disk). Branch `claude/live-run`.
- **`src/checkoutGuard.ts` (`CheckoutGuard`):** one shared in-memory arbiter. Per project it tracks
  the active task's branch and run's branch. `acquireTask(projectId, branch?)` — refuses a 2nd task,
  and (fresh start with unknown branch, or a different branch) refuses while a run is live;
  `setTaskBranch` records a fresh start's branch once created. `acquireRun(projectId, branch)` —
  refuses a 2nd run, and a run whose branch differs from an active task's. `releaseTask`/`releaseRun`,
  `hasRun`/`runBranch` introspection. Returns `{ok}|{ok:false,reason}` so callers throw their own
  409 error type.
- **AgentRunner:** `activeProjects` Set replaced by the shared guard. `start()` acquires with no
  branch (fresh) → refused while a run is live; records the branch via `setTaskBranch` after
  `createTaskBranch`. `continueTask()` acquires with the task's branch → a run on that **same**
  branch coexists, a different branch is refused. Releases in the run loop's `finally` / on failure.
- **RunService:** resolves the branch first **without touching the tree**, gates via `acquireRun`,
  then checks out (releasing the slot on any failure); releases on session exit. Old DB-based
  one-run gate dropped in favour of the guard.
- **index.ts:** one `CheckoutGuard` instance passed to BOTH services (the whole point — they must
  share). Isolated tests default to their own guard.
- **Discard gate (`server.ts`):** `POST /tasks/:id/discard` refuses (409) when a live run is active
  on that task's branch — otherwise `git reset --hard`/`clean -fd` would wreck the running session.
- **Tested:** typecheck clean, **228 tests** (+11): `checkoutGuard.test.ts` (one-each, run-blocks-
  fresh-task, run-allows-same-branch-task, task-blocks-diff-branch-run / allows-same, mid-start null
  branch, release, project isolation); RunService+shared-guard (diff branch→RunBusyError, same
  branch allowed, releases on exit); AgentRunner refuses a fresh start while a run is live.
- **Not done:** S5-05 routes/WS (`/projects/:id/runs`, `/runs/:id/{reload,restart,stop}`,
  `GET /runs/:id`, WS `/runs/:id/stream`) + `RunBusyError`→409 mapping at those routes + S5-06
  device discovery. No real `flutter run` exercised yet.

### 2026-10-15 — S5-03 RunService (owns the flutter run session) — dev side
Orchestrator tying S5-01 + S5-02 together, on branch `claude/live-run`. One live run per project.
- **`src/run/runService.ts`:** `start()` resolves the active project, enforces the one-run-per-
  project gate (`RunBusyError`→409), resolves the task branch and checks it out (or reads the
  current branch via `runGit` for a no-task run), applies a flavor only when the project uses one
  (guardrail-checked via `resolveBuildFlavor`), creates the `starting` row + `run.created`, then
  spawns `flutter run --machine` (command built from `manifest.flutter` fvm/system + `-d <serial>`
  + optional `--flavor`). Session events are mapped **event-log-first**: `started`→`markRunning`
  +`run.started`, `debugPort`→`setDebugPort`+`run.debugPort`, `progress`/`log`/`appLog`→
  `run.progress`/`run.log`, `stopped`→`markStopped`. `reload`/`restart` go reloading→running and
  record ok/failed (a failed reload keeps the app running). `stop` = graceful `app.stop` then
  force-kill after 5s. `onExit` marks stopped (code 0/null) or failed (non-zero). `recoverInterrupted`
  fails runs left active by a restart (child is gone); `stopAll` for shutdown.
- **Wiring:** instantiated in `index.ts` (logger child `mod:run`, `recoverInterrupted` on startup,
  `stopAll` on shutdown); `ServerDeps.runService` replaces the raw `runs`/`runLog` pass-through.
  Updated the 2 test call-sites (`stream.test.ts`, `build/downloadRoute.test.ts`).
- **`RunStore.listActive()`** added (all non-terminal runs) for recovery.
- **Tested:** typecheck clean, **217 tests** (+13): start (branch checkout + command + busy gate +
  unknown project), event mapping (started/debugPort/log/progress), control (reload ok + failed,
  non-active throws, stop ends+marks stopped, non-active stop false), exit (non-zero→failed),
  recovery (fresh service fails the stranded run), + `listActive`. Fake `SpawnRunSession` so no
  real flutter spawns.
- **Not done:** S5-04 full gate (allow a task on the **same branch** as the run — today it's just
  one-run-per-project, and the task gate is unchanged in AgentRunner), and S5-05 routes/WS. No real
  `flutter run` exercised yet.

### 2026-10-15 — S5-02 run-session spawn layer (flutter run --machine) — dev side
The one new mechanism vs BuildService (which discards the child and never writes stdin): a
long-lived `flutter run --machine` child that we keep alive and drive via stdin. On branch
`claude/live-run`. Factored into a pure engine + a thin spawn wrapper so it's fully testable.
- **`src/run/runSession.ts`:**
  - **`parseFlutterMachineLine(line)`** (pure): parses the Flutter daemon JSON protocol — a line
    is a JSON array of messages; `app.start`→starting, `app.started`→started, `app.debugPort`,
    `app.progress`, `app.log`, `app.stop`→stopped, `daemon.connected`; `{id,result|error}`→a
    response (ok/code/message, incl. `result:true` for app.stop). Non-JSON / unknown → log / skip.
  - **`createRunSessionEngine({write,onEvent})`** (pure state machine): per-stream line buffering,
    appId tracking, forwards structured `RunSessionEvent`s, and correlates reload/restart/stop
    requests to their responses by id. `reload`=app.restart fullRestart:false, `restart`=true,
    `stop`=app.stop. Refuses control before the app has started; `failAllPending` settles
    in-flight controls when the process exits; `flush` emits trailing partials. Per-line cap 4000.
  - **`makeSpawnRunSession({caffeinate})`** (`SpawnRunSession`, injectable like `RunStep`): spawns
    shell-free with a **piped stdin** (control writes reach flutter; `caffeinate -i` inherits
    stdio so it still works), pumps stdout/stderr into the engine, exposes
    `reload/restart/stop/kill/appId/exited`.
- **Tested:** typecheck clean, **204 tests** (+15): parser cases (events, both success/error
  responses, malformed→log, unknown→skip), engine (appId tracking, chunk splitting incl.
  partial, stderr→log, reload writes+resolves on response, restart fullRestart:true, refuse
  before start, flush, failAllPending), and a **real-spawn** test using a tiny Node stand-in for
  `flutter --machine` that answers app.restart/app.stop on stdin — exercises spawn+stdin+exit.
- **Not done here:** `RunService` (S5-03) that owns a session, maps `RunSessionEvent`→`RunLog`
  events + `RunStore` status, and enforces the concurrency gate (S5-04). No real `flutter run`
  exercised yet (needs the toolchain + an armed phone; S5-00 proved the transport).

### 2026-10-15 — S5-01 live-run data layer (RunStore + RunLog) — dev side
Foundation for the live-run session feature (`LIVE_RUN_PLAN.md` §4), on branch `claude/live-run`.
Data layer only — no spawning, no `RunService`, no routes yet (those are S5-02/03/05).
- **Schema** (`src/db/db.ts`): added `runs` (id, project_id, task_id?, branch, cwd, device_serial,
  debug_port, status `starting|running|reloading|stopped|failed`, error, timestamps) and
  `run_events` (AUTOINCREMENT `seq`, run_id FK, type, payload JSON) with per-run seq indexes.
  Both `CREATE TABLE IF NOT EXISTS`, so existing DBs pick them up on next `openDb` (no migration).
- **`RunStore`** (`src/db/runStore.ts`): twin of `BuildStore`. create (defaults `starting`),
  markRunning (sets started_at once via COALESCE; fills serial/port), markReloading/markReloaded,
  markStopped (ended_at), markFailed (reason+ended_at), setDebugPort/setDeviceSerial, get,
  listForProject, and **activeForProject** (the non-terminal run — drives the S5-04 concurrency
  gate + app resume). `ACTIVE_RUN_STATUSES` exported.
- **`RunLog`** (`src/db/runLog.ts`): twin of `BuildLog`. Own emitter, event-log-first `append`
  (writes SQLite then emits), `since()` replay, `lastLines()` (run.log only). For the S5-05 WS.
- **Wiring** (`src/index.ts`): `runStore`/`runLog` instantiated on the one `db` and threaded into
  `ServerDeps` (added to `server.ts`), ready for `RunService` to consume. Updated the 2 test
  call-sites that build `ServerDeps` directly (`stream.test.ts`, `build/downloadRoute.test.ts`).
- **Tested:** typecheck clean, **189 tests** (+12: 7 `runStore` lifecycle/queries incl.
  activeForProject + COALESCE started_at, 5 `runLog` append/since/isolation/lastLines/emit).
  `runLog.test.ts` creates the referenced `runs` rows first (run_events has an FK to runs).
- **Next:** S5-02 `spawnRunSession` (retained child + stdin + caffeinate) parsing
  `flutter run --machine` JSON → run events; then S5-03 `RunService`.
- **Pending from S5-00:** hot-reload latency number still uncaptured (`scripts/adb-connect.sh run`).

### 2026-10-15 — S5-00 live-run connectivity spike (adb over tailnet) — this Mac
Hands-on test against the real phone (realme 11 Pro 5G / RMX3741, realme UI 6.0 · ColorOS 15 ·
Android 15) over the tailnet — the gate before building the daemon RunService.
- **Fixed-port transport works; Wireless Debugging does not.** `adb tcpip 5555` makes adbd listen
  on `0.0.0.0:5555` (all interfaces incl. the Tailscale tun). Set **once over USB**, then the same
  `adb connect <phone-tailnet-ip>:5555` works with **USB unplugged and Wi-Fi off (cellular only)** —
  verified device + shell + `flutter devices`. No port guessing, no mode toggling; survives
  Wi-Fi↔cellular; reconnect uses the saved pairing (no re-pair).
- **Why not Wireless Debugging:** Android 11+ Wireless Debugging only arms on Wi-Fi and
  **re-randomizes its port on every network switch**; the serial sweep in `scripts/adb-connect.sh`
  (30000-44000) then crawls for ~hours over the tailnet — that was the observed "hang". A
  **parallel** socket scan finds the port in seconds.
- **Reboot-survival is blocked on ColorOS 15 (no root).** The planned WRITE_SECURE_SETTINGS
  boot-helper (`LIVE_RUN_PLAN.md` §3.2) does not work: granted `WRITE_SECURE_SETTINGS` (after
  enabling realme's "USB debugging (Security settings)" dev option, which unlocks `pm grant`), and
  an automation app (MacroDroid) **can** write `global adb_wifi_enabled=1`, but ColorOS **won't
  start the adb listener for an app's write** — A/B proven: an identical **shell** write opens a
  port, the **app** write does not (only shell / Settings UI / root start the listener). Post-reboot
  re-arm therefore needs **root** (`persist.adb.tcp.port`, declined D2) or a **manual step**: replug
  USB → `adb tcpip 5555`, or flip Wireless debugging ON in the UI on Wi-Fi → scan → re-pin.
- **Link quality:** pure cellular is often **relay (DERP blr), ~70-150 ms**, upgrading to direct
  when possible. Hot reload usable, mild lag on relay.
- **Daemon takeaway (S5-01+):** `connectCascade` = try `:5555` → else **parallel** scan → else a
  one-tap "phone needs re-arm" state (never hang), per §6.
- **Not captured yet:** the hot-reload latency number (`flutter run -d <phone>:5555` + `r`).
- Throwaway spike — **no daemon code changed.** Secrets kept out (no tailnet IP / pairing codes).

### 2026-10-12 — S4-02 crash recovery (fail interrupted tasks, offer resume) — dev side
- On daemon startup, `AgentRunner.recoverInterrupted()` flips any task left non-terminal
  (`queued`/`running`/`waiting` — orphaned by a crash/restart) to **failed**, emitting
  `task.interrupted { resumable }`. Wired in `index.ts` after the loggers (logs the count).
  `TaskStore.listUnfinished()` finds them. Terminal tasks are untouched.
- **Resume** reuses the existing `continueTask` (POST /tasks/:id/continue): a recovered task with
  a stored session id resumes where it left off via the app's "Continue this task…" composer.
- App: `task.interrupted` → status **failed** + a feed line ("daemon restarted… continue below to
  resume"). So the task list/stream no longer shows a stuck "running" after a restart.
- **Tested:** daemon typecheck clean, **177 tests** (+1: running/waiting→failed, done untouched,
  emits task.interrupted). App analyze clean, 41 tests, build bundle compiles. `git pull` + restart
  (the restart itself now reconciles any orphaned tasks).

### 2026-10-12 — merged work to `main` + S4-01 LaunchAgent files — dev side
- **Merged** `claude/in-place-task-branches` → `main` (fast-forward, 17 commits): the whole
  working line (Sprint 1–3, keyless distribution, in-place branches, review→commit→build gate,
  UX #1/#2/#4, all the device fixes) is now on `main`.
- **S4-01 (files ready, not yet installed here):** `scripts/relayd-launchd.sh` (launcher: sets
  PATH, sources `env.sh`, self-locates the daemon dir, `exec npm run dev`),
  `scripts/com.pocketcode.relayd.plist` (LaunchAgent, `KeepAlive` + `RunAtLoad` + throttle), and
  `AGENT_LAUNCHD.md` (install + crash/reboot test steps). Runs as a **LaunchAgent in the user
  session** (not a LaunchDaemon) because the daemon needs the logged-in Claude Code subscription;
  reboot survival needs **auto-login** for the agent user.
- Verified on the dev machine: `bash -n` on the launcher, `plutil -lint` on the plist (both OK).
- **➡️ Action on this Mac:** `git pull`, then follow `AGENT_LAUNCHD.md` to install + load the
  LaunchAgent (stops the manual `caffeinate npm run dev` first), and enable auto-login.

### 2026-10-11 — composer: permission-mode + base-branch pickers (UX #4) — dev side
- Task create now accepts `permissionMode` (default/acceptEdits/plan; **never** bypass) and
  `baseRef` (branch to fork from, default git.base). `StartTaskInput` + `runAgent` thread the
  mode into `options.permissionMode`; `start` forks from `baseRef ?? git.base`.
- New `GET /projects/:id/branches` → `{ base, branches }` (`GitService.listBranches`, excludes
  `claude/*`). App composer gained **mode** + **branch** dropdowns next to the model picker.
- **Tested:** daemon typecheck clean, **176 tests** (+2: permission mode reaches the query;
  listBranches excludes claude/*). App analyze clean, 41 tests, build bundle compiles.
  (#3 — file browser as a tab — was already shipped with #1.) `git pull` + restart.

### 2026-10-11 — Review shows a task's changes reliably (branch-aware diff) — dev side
Review could show "No changes" though the task changed files: the single-checkout model means
the diff was always working-tree-vs-base, so it was wrong/empty whenever the task's branch
wasn't the one currently checked out (an older task, or after continue/build moved the checkout)
or when the changes were committed.
- `diffSummary`/`diffFile`/`suggestCommitMessage` are now **branch-aware** (take the task's
  branch): working-tree diff (`base`) when that branch IS checked out (shows uncommitted agent
  edits), else the branch's committed diff (`base...branch`). Untracked files only when on-branch.
- Endpoints pass `task.branch`. No app change (same endpoints).
- **Tested:** typecheck clean, **174 tests** (+1: a branch's committed change shows via the
  branch arg even while checked out on stag; empty without it). `git pull` + restart.

### 2026-10-11 — continue a task (resume its session on its branch, UX #2) — dev side
- `AgentRunner.continueTask({taskId, prompt, model?})`: checks out the task's branch, resumes
  its Claude session (`runAgent` gained a `resume` option → SDK `resume: sessionId`), appends
  to the **same task's** event log, emits `task.resumed`. Keeps the one-task-per-project gate
  (ProjectBusyError → 409). Requires a stored session id + branch.
- New `POST /tasks/:id/continue {prompt, model?}` → 201 (409 busy / not-resumable).
- App: task page shows a **"Continue this task…"** composer when the task is terminal; sends
  continue and the new events stream over the existing task socket (task.resumed → running).
- **Tested:** daemon typecheck clean, **173 tests** (+2: resume passes sessionId + emits
  task.resumed; refuses with no session). App: analyze clean, 41 tests, build bundle compiles.
  `git pull` + restart to serve `/tasks/:id/continue`.

### 2026-10-11 — accept empty JSON body on body-less POSTs (fix push/cancel 400) — dev side
Push/discard/cancel/retry failed with **400 FST_ERR_CTP_EMPTY_JSON_BODY**: the phone sends
`Content-Type: application/json` even with no body, and Fastify's default parser rejects an
empty body. Added a content-type parser that treats an empty body as `{}` (invalid JSON still
400s). Fixes all body-less POSTs at once. **Tested:** typecheck clean, **169 tests** (+1:
`POST /tasks/:id/cancel` with an empty JSON body reaches the handler → 404, not 400).
`git pull` + restart to pick it up.

### 2026-10-11 — short, sensible branch names — dev side
Branches like `claude/please-consider-these-files-lib-src-ange` came from slugifying the whole
folded prompt. Fixes:
- `slugify` is now word-boundary + capped (≤6 words / ~32 chars, no mid-word cut).
- The app names the branch from the **user's message**, not the "consider these files…" prompt:
  create-task accepts an optional `title`; `runner.start` uses `title ?? prompt` for the slug.
  App `newTaskController.create(..., title: msg)` sends it.
- **Tested:** daemon typecheck clean, **168 tests** (+1 slug case); app analyze clean, 41 tests,
  build bundle compiles. `git pull` + restart to pick up the daemon side.

### 2026-10-11 — build requires committed code (review → commit → build) — dev side
Enforce the flow: after a task, you review + commit, and only then can you build.
- `GitService.commitsAhead(repo, base, branch)` — count of committed, reviewable work.
- New `GET /tasks/:id/review-status` → `{ base, branch, clean, committedAhead, buildReady }`
  (`buildReady = clean && committedAhead > 0`). Drives the app's gate.
- **Build gate:** `POST /projects/:id/builds` with a `taskId` now returns **409 "Uncommitted
  changes — review and commit before building"** when the checkout is dirty (backstop; the app
  also hides the Start button until committed). Clean tree = the task's edits are committed.
- **Tested:** typecheck clean, **167 tests** (+1: commitsAhead + clean→dirty→committed around
  commitAll). **➡️ Action on this Mac:** `git pull` + restart to serve review-status + the gate.

### 2026-10-11 — tasks run in the project dir on a per-task branch (worktrees dropped) — this Mac
Branch `claude/in-place-task-branches` (`6916790`). Root cause of the staging build's
*"StagSign missing storeFile"*: tasks ran in `.worktrees/<id>`, which hold only tracked files, so
the gitignored `android/staging-key.properties` + keystores never reached them. Owner chose (over
the copy-in alternative) to run tasks **in place** in the project checkout for long-term simplicity.
- gitService: `createWorktree`→`createTaskBranch` (`checkout -b` in place, **requires a clean tree**),
  `removeWorktree`→`discardTaskBranch` (`reset --hard` + `clean -fd` + `checkout base` + `branch -D`),
  added `isClean`/`checkoutBranch`, removed worktreePath/ensureExcluded/listWorktrees.
- agentRunner: **one active task per project** (`ProjectBusyError`→409) replaces worktree isolation;
  **edit-path containment** in `canUseTool` denies Edit/Write/etc. whose path escapes the project dir.
- server: discard → `discardTaskBranch`; `POST /projects/:id/tasks` → 409 when busy. Other endpoints
  unchanged (a task's stored `worktree` is now just the project dir).
- buildService: builds run in the project dir and `checkout` the task's branch first (builds the right code).
- Docs updated: `CLAUDE.md` git rules, `PROJECT_DESCRIPTION.md` isolation + risk rows.
- **Tested:** typecheck clean; **166 tests** (branch-based git service incl. clean-tree + discard,
  one-at-a-time 409, edit-containment deny). **Not yet run live** on a real agent task/build — verify:
  start a task → `hedged-core-app` goes onto `claude/<slug>`; build → **staging signing succeeds**;
  discard → back to a clean `stag`; a 2nd concurrent task → 409.
- **Follow-up / cleanup:** 11 stale `.worktrees/*` dirs + old `claude/*` branches remain in
  `hedged-core-app` (one-time `git worktree remove` + `branch -D`). Branch not pushed.

### 2026-10-10 — codegen steps support a per-step working directory (`dir:`) — this Mac
On branch `claude/tailscale-distribution` (`18d1075`). A codegen step can now be `{ run, dir }`,
not just a bare string, so it runs in a worktree subdirectory. Needed because the first real build
only ran `build_runner` at the app root, not in the `api/` path-dependency package.
- The daemon runner is still **shell-free** (no `cd`/`&&`); the step just gets a different cwd,
  resolved with `safeResolveWithin` so a `../`/symlink escape fails the build cleanly.
- `projectManifest.ts`: `CodegenStepSchema = string | { run, dir? }` (backward compatible).
  `buildService.ts`: normalize each step, compute the step cwd, record `dir` on the `build.step` event.
  `hedged.yaml`: `fvm flutter pub get` → `build_runner` in `dir: api` → `build_runner` at root.
- **Tested:** typecheck clean, **163 tests** (2 new: runs-in-subdir asserts the api step's cwd;
  dir-escape fails the build). **Not verified on a real build yet** — `api/` may also need its own
  `fvm dart pub get` before `build_runner`; if the api step fails on unresolved packages, add a
  `{ run: "fvm flutter pub get", dir: api }` step (one line now that `dir:` exists).
- Requires a daemon **restart** to load the new manifest (config loads at startup; tsx watch only
  watches `src/`).

### 2026-10-10 — hedged codegen: skip dart-api-generator (backend not on this Mac) — dev side
First real build on the always-on Mac failed with the intended clear error: *"codegen requires
sibling checkout ../hedged-core-backend … which is missing"* — the backend repo isn't checked
out here, and hedged's `dart-api-generator.sh` also hardcodes a dev-Mac absolute path to
swagger.yaml (so cloning alone wouldn't fix it).
- **Decision (user):** skip `dart-api-generator.sh` for now; run only `fvm flutter pub get` +
  `fvm dart run build_runner build`. Safe because the `api/` package is **committed** in hedged
  (a `path: ./api` dep, 2035 files tracked) and `build_runner` only needs annotations — no
  backend. Removed `codegen.requiresSibling` from `hedged.yaml` so the build no longer fails fast.
- **Caveat:** the committed `api/` may lag the latest backend swagger until we wire the backend
  up. Follow-up: re-add `requiresSibling` + the generator step once the backend is available and
  the generator reads the backend path from the daemon (worktree-safe) instead of a hardcoded one.
- **Tested (dev):** daemon typecheck clean, 161 tests pass (config-only change). **➡️ Action on
  this Mac:** `git pull` + restart, then re-run the build (pub get + build_runner only).

### 2026-10-10 — replaced Firebase App Distribution with a keyless Tailscale-served link (this Mac)
User had no Firebase service-account key and wanted a keyless replacement with minimal change.
Planned (plan mode) and implemented on branch `claude/tailscale-distribution` (`8e856ec`):
- **Why keyless works here:** the daemon already holds the built APK (`build.artifact`) and is
  already on Tailscale HTTPS; the app already renders whatever `releaseUrl` arrives on the
  `build.upload_completed` event. So: serve the APK ourselves and hand back a link.
- **Added** `distribution.tailscaleServe { linkTtlMinutes }` to the manifest (additive; Firebase
  path kept, still optional). `distributionService` branches to a keyless path that skips the
  credential/Firebase/placeholder checks and builds a **signed, expiring** URL
  `${advertiseUrl}/builds/:id/apk?t=…`. New `downloadToken.ts` (HMAC via `auth/crypto`). New route
  `GET /builds/:id/apk` — **not bearer-authed** (a tester opens it in a browser), gated by the
  token; tailnet-only via `tailscale serve`. `RELAYD_DOWNLOAD_SECRET` optional (random if unset).
  `hedged.yaml` switched to `tailscaleServe`.
- **Tested:** typecheck clean; **161 tests** incl. new downloadToken unit tests, the tailscaleServe
  path (no credential needed, link verifies, nothing spawned), and the `/builds/:id/apk` route
  (200 valid / 403 bad-or-expired / 404 missing). Booted the daemon on the branch → `hedged` still
  `active`, `/healthz` ok (manifest schema change parses).
- **Not done / follow-ups:** branch not pushed; 3 cosmetic app "Firebase" strings (dev side);
  real build→install needs Flutter/FVM here. Trade-off vs Firebase: testers must be on the tailnet.

### 2026-10-10 — S3-05 self-contained notifications — built on the dev machine
- **Decision (user):** "use the service which starts with the daemon and ends with it, no
  extra" → notifications are **daemon-only**, no Firebase/FCM/ntfy/Gotify, no app, no account.
  (No Firebase project was created — I can't, and it wasn't wanted for notifications. The
  separate S3-02 App-Distribution Firebase app is still unprovisioned and unrelated.)
- **How:** new `NotificationService` (`src/notify/`) **subscribes to the existing** task event
  stream (`runner.onEvent`) and build log (`buildLog.onEvent`) — the services themselves are
  untouched — and translates notification-worthy events into stored notifications
  (`notifications` table, monotonic seq) via pure, tested `notificationFeed` mappers. Build
  notifications resolve their task id via `BuildStore` for deep-linking.
- **Kinds:** approval / taskDone / taskFailed / buildReady / buildFailed / shipped /
  uploadFailed. **Content-safe** (title + short body only; reasons clipped; no code/secrets).
- **Endpoints:** `GET /notifications` (recent + unread), `POST /notifications/read` `{upTo}`,
  **WS `/notifications/stream?since=`** (replay-then-tail, like the task stream).
- **⚠️ Limitation:** a daemon-only design **cannot wake the phone when it's off Tailscale** —
  true OS push needs an external relay (FCM/ntfy). Notifications surface in-app when connected
  and **catch up on reconnect** (replay by seq). If off-tailnet push is wanted later, add an
  ntfy POST in `NotificationService` as a second sink — the seam is ready.
- **Tested:** typecheck clean, **150/150** (8 new: feed mappers for task/build/upload, service
  persists+emits, ignores non-events, build→task resolution, unread/markRead, replay-by-seq,
  dispose). **Not exercised:** the live WS end-to-end from the phone (needs the Mac serving it).
- **➡️ Action on this Mac:** `git pull` + restart (serves the notifications endpoints + WS).

### 2026-10-10 — S3-08 caffeinate wrapper for long jobs — built on the dev machine
- Build **and** upload steps now run under **`caffeinate -i`** so the Mac can't idle-sleep
  during a 15-minute build (S3-08, CLAUDE.md). Implemented in the spawn runner:
  `makeSpawnRunStep({caffeinate})` prefixes the command via pure `caffeinateWrap` (macOS only
  — no-op on other platforms; `spawnRunStep` stays the caffeinated default). `index.ts` builds
  one runStep from `env.caffeinate` and injects it into both BuildService + DistributionService.
- Config: **`RELAYD_CAFFEINATE`** (on by default; `off` to disable) in `env.ts` + `.env.example`.
- **Tested:** typecheck clean, **142/142** (4 new: wrap on darwin / unchanged on non-darwin /
  unchanged when disabled, **+ a real spawn** that runs `caffeinate -i echo …` and streams the
  output — exercises the actual runner on this Mac). No separate wrapper process to manage; the
  job *is* the caffeinate child, so sleep is prevented exactly for the job's lifetime.
- **➡️ Action on this Mac:** `git pull` + restart — builds will then hold the Mac awake on their
  own (you can drop the outer `caffeinate` around `npm run dev` if it was only there for builds;
  keep it if you also want the daemon itself to survive idle between jobs).

### 2026-10-10 — S3-04 build states + failure handling + retry — built on the dev machine
- **Failed build now shows reason + last log lines.** `GET /builds/:id?tail=N` (default 20,
  `0` to omit) returns the build row **plus `lastLog`** — the tail of the log
  (`build.log`/`build.upload_log`) via new `BuildLog.lastLines`. The failure reason is on the
  row (`error`/`uploadError`); step failures now name the **failing command + exit code**.
- **Retry:** `POST /builds/:id/retry` queues a **new** build (new id) with the same
  project/task/flavor/codegen choice and records lineage (`retryOf`). Refused (409) while the
  original is still queued/running; the flavor guardrail is re-checked on the retry. History
  is preserved (retries are new rows, never mutate the old one).
- DB: `builds` gained `run_codegen` (so a retry faithfully repeats the codegen choice) and
  `retry_of` (+ idempotent `ADD COLUMN` migrations). `BuildRow` carries `runCodegen`/`retryOf`.
- **Tested:** typecheck clean, **138/138** (4 new: failure reason includes the command, log
  tail via `lastLogLines`, retry → new build w/ same settings + lineage, retry refused while
  running). **Not exercised:** a real failing/retried `flutter build` on the Mac.
- **➡️ Action on this Mac:** `git pull` + restart (serves `?tail=` on `GET /builds/:id` and
  the retry endpoint; the `run_codegen`/`retry_of` columns migrate in automatically).

### 2026-10-10 — S3-03 release-notes generation — built on the dev machine
- New `ReleaseNotesService` (`src/build/releaseNotes.ts`): generates **≤8 tester-facing
  bullets** for a task by **resuming that task's Claude session** (SDK `query` with
  `resume: sessionId`, `allowedTools: []`, `maxTurns: 1` — text-only, no tools, never edits),
  reading the final `result` text and parsing bullets. 60s timeout via AbortController.
- **Robust fallback:** no `sessionId`, or the session call fails / times out / returns no
  bullets → **diff-derived** notes from `diffSummary` (verbs by status, generated files
  skipped, overflow folded into "…and N more"). The app always gets something to edit.
- New endpoint `GET /tasks/:id/release-notes` → `{ notes: string[], source: 'session'|'diff' }`.
  Editing happens app-side (S3-06); the edited text is passed to `POST /builds/:id/upload`
  `{releaseNotes}` (S3-02 already accepts it). `query` defaults to the real SDK in production.
- **Tested:** typecheck clean, **134/134** (11 new: parseBullets marker-strip/cap/preamble/
  plain-lines, bulletsFromDiff verb-map/generated-skip/overflow, generate session-success,
  no-session→diff, session-fail→diff, empty→diff, unknown-task + no-worktree errors).
  **Not exercised:** a real session resume (needs the live Mac session store + credits).

### 2026-10-10 — S3-02 Firebase App Distribution upload — built on the dev machine
- New `DistributionService` (`src/build/distributionService.ts`): uploads a **succeeded**
  build's APK to Firebase App Distribution via the Firebase CLI, with tester groups and a
  **release-notes file** written to a temp path (cleaned up after). Output streams into the
  **same build log** (`build.upload_started` / `build.upload_log` / `build.upload_completed`
  / `build.upload_error`), so `/builds/:id/stream` shows build **and** upload together.
- **Refactor:** the live emitter now lives on `BuildLog` (`append` emits; `onEvent`
  subscribes), so BuildService and DistributionService share one feed. `index.ts` wires both
  with the **same `BuildStore` + `BuildLog`** instances (important — don't give them separate
  BuildLogs or live upload events won't reach the stream).
- **Guardrails / safety:** refuses a forbidden Firebase project (e.g.
  `hedged-core-production`) before running; refuses `<placeholder>` appId/groups (app not
  provisioned yet); **requires** the service-account credential env (`serviceAccountEnv`,
  default `GOOGLE_APPLICATION_CREDENTIALS`) and **never** falls back to interactive login
  (CLAUDE.md). Credential value is never logged. Shell-free argv via per-token substitution
  of the manifest `uploadCmd` (`{apk}`/`{appId}`/`{groups}`/`{notesFile}`), so paths with
  spaces stay one argument. Best-effort release URL parsed from the CLI output.
- DB: `builds` gained `upload_status` / `release_url` / `upload_error` (+ idempotent
  `ADD COLUMN` migration in `openDb` for a DB that predates them). New endpoint
  `POST /builds/:id/upload` `{releaseNotes?, groups?}` → 202 (409 on guardrail/bad state).
- **Tested:** typecheck clean, **123/123** (9 new: argv spaced-path substitution, happy-path
  upload with notes file + release-URL parse, temp-dir cleanup, non-zero → failed, forbidden
  project refusal, placeholder appId refusal, missing-credential refusal, not-succeeded
  refusal, missing-artifact refusal). **Not exercised:** a real `firebase appdistribution`
  upload (needs the provisioned app + creds).
- **➡️ Action on this Mac (with S3-01):** `git pull` + restart serves the build + upload
  endpoints. To actually ship: provision the hedged **staging** Firebase app, fill the
  manifest `appId` + tester `groups`, and set `GOOGLE_APPLICATION_CREDENTIALS` to the service
  account JSON (in `env.sh`). Until then upload returns a clear 409 explaining what's missing.

### 2026-10-10 — S3-01 build service — built on the dev machine
- New `BuildService` (`src/build/buildService.ts`): a **serial queue** (one build at a
  time) that runs a project's manifest codegen steps then the APK build command, streaming
  **every stdout/stderr line** to SQLite **event-log-first** and emitting it live. Build
  lifecycle → `builds` table (`BuildStore`); log/lifecycle events → `build_events` table
  (`BuildLog`, monotonic `seq`, `since()` replay — the build-side twin of `EventLog`).
- **Staging-only guardrail enforced at build time:** `enqueue` calls `resolveBuildFlavor`
  before the build row is created, so a forbidden flavor (e.g. `production` during the
  pilot) is refused up front and no build is queued.
- Steps come from the manifest: `[...codegen.steps, build.apk]` (codegen skippable via
  `runCodegen:false`). The APK command supports `{flavor}` templating. If
  `codegen.requiresSibling` is set and the sibling backend checkout is **missing**, the
  build fails immediately with a clear message (the `dart-api-generator.sh` footgun from
  the plan) instead of running a doomed step. Best-effort artifact discovery after success
  (newest `build/app/outputs/flutter-apk/*.apk`) for S3-02 to upload.
- **Command execution is shell-free** (`spawn`, no shell; whitespace-tokenized argv). The
  step runner is injected (`RunStep`) so tests never spawn a real `flutter`.
- New endpoints: `POST /projects/:id/builds` `{flavor?,taskId?,runCodegen?}` (201 → build
  row; 409 on guardrail/inactive), `GET /projects/:id/builds`, `GET /builds/:id`,
  `GET /builds/:id/logs?since=`, `POST /builds/:id/cancel`, and **WS `/builds/:id/stream?since=`**
  (replay-then-tail, same shape as the task stream). Optional `taskId` builds a task's
  reviewed worktree instead of the main checkout.
- **Tested:** typecheck clean, **114/114** (12 new: 3 tokenizeCommand + 9 BuildService —
  step order, codegen skip, **one-build-at-a-time concurrency=1**, non-zero step → failed +
  pipeline stops, guardrail refusal, missing-sibling failure, cancel running, cancel queued,
  seq-ordered replay). **Not exercised:** a real `flutter build apk` on the Mac.
  **Not S3-01:** `caffeinate -i` wrap (S3-08), Firebase upload (S3-02), release notes (S3-03).
- **Note:** `npm run lint` is pre-broken repo-wide (ESLint 9 wants `eslint.config.js`;
  none exists). Typecheck is the gate; unaffected by this change.
- **➡️ Action on this Mac:** `git pull` + restart to serve the build endpoints. The first
  real build needs FVM/Flutter/Android toolchain + (for hedged codegen) the sibling
  `../hedged-core-backend` checkout present; otherwise the build fails fast with that reason.

### 2026-10-10 — Project file search endpoint — built on the dev machine
- `GET /projects/:id/search?q=` for @-mention autocomplete: recursive `searchFiles`
  (`fs/fileReader.ts`), bounded (≤50 results, ≤20k files scanned), hides the same heavy dirs,
  basename/short-path ranking. Active projects only. **Tested:** 102/102 (3 search cases).
- **➡️ Action on this Mac:** `git pull` + restart (serves the new search endpoint).

### 2026-10-10 — Project browser endpoints — built on the dev machine
- New project-scoped, path-safe endpoints for the app's project browser:
  `GET /projects/:id/tree?path=` (one directory; dirs first; hides .git/node_modules/build/
  .dart_tool/.fvm/etc.) and `GET /projects/:id/files?path=` (reuses `readFileSafe`). Both
  require the project `active`. New `listDir` + `NotADirectoryError` in `fs/fileReader.ts`.
- **Tested:** 99/99 (added listDir dir-first + non-directory cases).
- **➡️ Action on this Mac:** `git pull` + restart to serve the new endpoints.

### 2026-10-10 — pulled Sprint 2, debugged a live 400, upgraded the agent SDK (on this Mac)
Reviewed all of Sprint 2 here, then debugged the first live run and upgraded the SDK:
- **Sprint 2 review:** at HEAD (`main` == `origin/main`); typecheck clean, **97/97 tests**. Verified
  the security-sensitive bits I run: sandbox on by default, `canUseTool` deny/allow/ask wiring,
  push triple-guarded (`branchBlockedReason` + `claude/*`-only + Bash `git push` deny), `execFile`
  (no shell), path-safe file/diff/revert. Flags: push regex bypass via `git -C`; no server-side
  "always allow" persistence; parked approvals don't survive a daemon restart (S4-02 territory).
- **Live 400 debugged:** first real task from the phone failed; the app showed "claude return 400".
  Root cause (from the event log, not the console — which logged nothing): `400
  invalid_request_error — "tool_use ids must be unique"`, the bundled Claude Code (2.0.77) emitting
  duplicate tool_use ids under parallel tool calls. Not our code — the SDK builds those messages.
- **Added runner logging** (`agentRunner.ts` + `index.ts`): `agent run returned an error result`
  (logs the API error text + `request_id`), `task failed`, and `task started`/`task completed`
  info lines, routed through fastify's pino logger. Future failures now show in the daemon log.
- **Upgraded the agent SDK 0.1.77 → 0.3.296** (user approved). Forced peer bump **zod 3 → 4**;
  migrated (vanilla usage; the one `.url()` still compiles). Typecheck clean, **97/97 tests**.
  Restarted the daemon fresh (in-place `npm install` doesn't reload a running process); healthy on
  local + Tailscale paths; minted a fresh pairing QR for re-test.
- **Committed by the user as `3e0a721`** on `main` (SDK upgrade + zod 4 + runner logging) and
  pushed to origin — the dev side can pull it. (Landed on `main`, not a `claude/` branch.)
- **Tested:** typecheck, 97 tests, `/healthz` (local + HTTPS). **Not yet verified:** a clean live
  agent task end-to-end after the upgrade (awaiting the phone re-test).

### 2026-10-10 — S2-09 git actions (daemon) — built on the dev machine
- `GitService`: `commitAll` (stage+commit, "nothing to commit" via `status --porcelain`),
  `revertFile` (restore tracked / delete untracked, path-safe), `pushBranch` (**refuses any
  non-`claude/*` branch**), `suggestCommitMessage`. Endpoints: `GET /tasks/:id/commit-message`,
  `POST /tasks/:id/commit` `{message?}`, `POST /tasks/:id/revert` `{path}`,
  `POST /tasks/:id/push`, `POST /tasks/:id/discard` (cancel → remove worktree+branch → status
  `discarded`). Push is guarded by `branchBlockedReason` (manifest forbids `main`).
- **The daemon is the only pusher** (CLAUDE.md); the agent never pushes. Commits use a
  `PocketCode <agent@pocketcode.local>` identity for now (make configurable later if you want
  your own authorship on `claude/*`).
- **Tested:** 97/97 (commit + nothing-to-commit, revert tracked/untracked, **push a claude/\*
  branch to a bare remote**, refuse pushing `main`).
- **➡️ Action on this Mac:** `git pull` + restart. First real **push** needs the GitHub remote
  reachable + auth as the `agent` user (SSH key or gh token) — verify before trying from the phone.

### 2026-10-10 — S2-06 file reader — built on the dev machine
- `readFileSafe` (`src/fs/fileReader.ts`): read-only file read inside a task worktree, through
  the same path-safety chokepoint (`..`/symlink escape → 403). Binary detection (null byte →
  no text), size cap (512KB, `truncated` flag), typed errors for missing (404) / directory (400).
- New endpoint: `GET /tasks/:id/files?path=` → `{ path, size, binary, truncated, content }`.
- **Tested:** 92/92 (7 new reader tests incl. the **no-path-traversal** acceptance — `..` and
  symlink escapes rejected — plus binary, truncation, missing, directory).
- **➡️ Action on this Mac:** `git pull` + restart (no new env). Daemon read side for review is
  now complete (S2-05 diff + S2-06 files); next is the app review UI (S2-07/08).

### 2026-10-10 — S2-05 diff endpoints — built on the dev machine
- `GitService.diffSummary` / `diffFile` (in `src/git/gitService.ts`): changed files vs the
  project base (manifest `git.base`), with rename detection, +/- counts, untracked files, and
  binary flags; per-file unified patch (`-U3`) with size caps (`DIFF_MAX_LINES=5000`,
  `DIFF_MAX_BYTES=512KB`, `truncated` flag). Uses a diff-tolerant git runner (exit code 1 =
  differences, not an error).
- New endpoints: `GET /tasks/:id/diff/summary` → `{ base, files[] }`; `GET /tasks/:id/diff?path=`
  → `{ path, binary, truncated, patch }`. Path is validated against the worktree (403 on escape).
- **Tested:** 85/85 (6 new git diff tests incl. the **3000-line file handled without crash**
  acceptance, truncation, untracked, binary, rename, and path-escape rejection).
- **➡️ Action on this Mac:** `git pull` + restart (no new env needed). App review screens are S2-07/08.

### 2026-10-10 — S2-03 approval timeout — built on the dev machine
- A parked permission now auto-denies after a timeout (default **120 min**, env
  `RELAYD_APPROVAL_TIMEOUT_MINUTES`, `0` = wait forever) with the message *"User unavailable…
  stop and summarize"* and `interrupt:false` so the agent wraps up instead of hanging. Emits
  `agent.permission_timeout`; approval row → `timed_out`. Decision/abort clears the timer.
- **Tested:** 79/79 (2 new broker tests: fires on timeout; a decision cancels the timer).
- **➡️ Action on this Mac:** `git pull` + restart (picks up S2-01/02/03 together).

### 2026-10-10 — S2-02 permission rules + sandbox — built on the dev machine
Layered on top of S2-01 (pull + restart to run):
- New `src/agent/permissionRules.ts`: before a tool call parks, it's evaluated — **deny**
  (dangerous: `sudo`, `rm -r`, `curl|sh`, `git push`, keychain, shutdown, mkfs, dd to device)
  → refused immediately, **never runs**; **allow** (read-only tools, edits, and single safe
  commands: `flutter/dart analyze|test`, `dart format`, read-only `git`) → auto-approved;
  everything else → asks the phone. Deny always wins (checked before allow), so
  `flutter test && sudo rm -rf /` is denied.
- Sandbox ON by default (`src/agent/sandbox.ts`): `sandbox.enabled` + network allowlist
  (pub.dev, GitHub, Google Maven, Firebase). Toggle with **`RELAYD_SANDBOX=off`** in `env.sh`
  if a real build fails under the sandbox while investigating. `autoAllowBashIfSandboxed` is
  left off so bash still goes through the rules.
- **Tested:** typecheck clean; **77/77** tests (new `permissionRules.test.ts` 25 cases +
  2 runner tests proving a dangerous command is auto-denied and never parked/run).
- **➡️ Action on this Mac:** `git pull` + restart. Watch the first real task: if a `flutter`
  build fails oddly, try `RELAYD_SANDBOX=off` and note it here.

### 2026-10-10 — S2-01 approvals (canUseTool bridge) — built on the dev machine
Daemon code for **S2-01** landed (authored from the dev Mac; this Mac must `git pull` +
restart to run it):
- New `src/agent/permissionBroker.ts`: tool calls needing permission **park** (persisted to a
  new `approvals` table, status `pending`), emit `agent.permission_request`, and the agent
  waits on an unresolved promise — even while the phone is offline. The phone resolves via a
  new endpoint and the agent resumes; abort/cancel settles as deny+interrupt.
- `AgentRunner` now passes `canUseTool` into `query()` and exposes
  `decidePermission` / `listPendingPermissions`; task goes `waiting` while parked, back to
  `running` on a decision. Edits still auto-accept (`acceptEdits`); other tools (Bash, etc.)
  route to the phone.
- New endpoints: `GET /tasks/:id/permissions` (list pending, for reconnect) and
  `POST /tasks/:id/permissions/:toolUseId` `{decision:'allow'|'deny', reason?, input?}`.
- **Tested:** typecheck clean; **50/50** tests (new `permissionBroker.test.ts` + an HTTP
  integration test: agent parks → `waiting` → phone approves → resumes → `done` → re-decide 404).
- **Not an auto-allow list yet** — every non-edit tool currently asks. Allow/deny rules +
  `acceptEdits` tuning are **S2-02**. App-side approval cards are **S2-04**.
- **➡️ Action on this Mac:** `cd ~/workspaces/pocket-code && git pull` then restart the daemon.

### 2026-10-09 — Mac setup from a clean clone (`AGENT_MAC_SETUP.md`)
Performed the full agent-Mac setup and verified end-to-end:
- Confirmed prereqs: Node 24, git, Tailscale (Mac + phone on tailnet), `claude` CLI; `claude -p "say hi"` works (subscription auth, no key).
- `hedged-core-app`: was on `main`, **checked out `stag`** (clean tree).
- `daemon`: `npm ci` (345 pkgs) → `npm run typecheck` clean → `npm test` **44/44 pass**.
- Created `daemon/env.sh` with real paths + MagicDNS advertise URL; left Claude creds unset (uses subscription).
- **Fix:** `daemon/.gitignore` only ignored `.env*`, not `env.sh` (which the guide claims is ignored) → added `env.sh` to `.gitignore`. Confirmed ignored. *(Change is uncommitted on `main`.)*
- Started daemon under `caffeinate`: log shows `projects:[{id:'hedged',status:'active'}]`, bound to `127.0.0.1:8787`.
- `/healthz` = `{"ok":true,"projects":1}` over localhost **and** over the Tailscale HTTPS URL.
- `tailscale serve` confirmed: HTTPS → `127.0.0.1:8787`, **tailnet-only**.
- `npm run pair` generated a one-time QR; **phone (`realme-11-pro-5g`) paired and connected successfully** (user confirmed). Verifies S1-02 pairing end-to-end.
- Decided (user): **not** installing the S4-01 LaunchAgent yet — daemon runs under `caffeinate` for now.
- **Tested:** typecheck, 44 tests, `/healthz` (local + HTTPS), live pairing. **Not verified:** a real agent task run / worktree creation; reboot survival.
