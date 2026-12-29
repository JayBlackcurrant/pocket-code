# PocketCode app

Flutter client for the PocketCode daemon. Architecture mirrors **hedged-core-app**:
Riverpod 3 (codegen) + **AutoRoute** + feature-first `src/`, `core/` infra, and
`context.colors` / `context.text` theming.

> Routing note: the repo's root CLAUDE.md originally said go_router; per the owner's
> instruction this app uses **AutoRoute**, matching the hedged reference architecture.

## Structure (mirrors hedged)

```
lib/
├── main.dart            # WidgetsFlutterBinding, orientation, runApp(ProviderScope(App()))
├── app.dart             # App(ConsumerWidget): MaterialApp.router(appRouter + theme)
├── app_config.dart      # @Riverpod(keepAlive) appConfig → AppEnv via switch(appFlavor)
├── env/env.dart         # AppEnv + Staging/Production (base URL is runtime, from pairing)
├── core/
│   ├── instances/       # keepAlive providers: apiProvider (Dio), secureStorage, sharedPref; dio_instance
│   ├── interceptors/    # auth_interceptor (Bearer token per request)
│   ├── extension/       # context (colors/text), future (.guard → AppException)
│   └── error/           # AppException + ErrorType
└── src/
    ├── routes/          # app_router.dart (@AutoRouterConfig, keepAlive provider) + guards/
    ├── theme/           # app_color/app_text_theme (ThemeExtensions) + app_theme + theme provider
    ├── shared/          # pairing_provider (session: token+baseUrl in secure storage) + models
    ├── pairing/         # ui/ (QR scan + manual) + providers/ (pairing_controller) + pairing_link
    ├── home/            # projects list
    ├── project/         # recent tasks, file browser, composer with @-mentions
    ├── tasks/           # live task stream + approval cards
    ├── review/          # diffs, code viewer, git actions
    ├── builds/          # build log, release notes, share with testers
    ├── run/             # live run on the phone (hot reload) + small code editor
    ├── notifications/   # in-app inbox
    └── security/        # biometric gate
```

## Status

The app side of Sprints 1–3 and 5 is built. Every screen is described in
[`../APP_GUIDE.md`](../APP_GUIDE.md); history is in [`../app_progress.md`](../app_progress.md).

## Toolchain

FVM-pinned Flutter **3.38.3** (`.fvmrc`).

```bash
fvm flutter pub get
fvm dart run build_runner build --delete-conflicting-outputs   # riverpod + auto_route + flutter_gen
fvm flutter analyze
fvm flutter test
fvm flutter run            # on a simulator/device; pair against a running daemon
```

For a simulator, the daemon's default advertise URL (`http://127.0.0.1:8787`) is reachable
as-is. For a physical phone over Tailscale, set `RELAYD_ADVERTISE_URL` on the daemon to the
Mac's MagicDNS URL before `npm run pair` so the QR points at the right host.

## Dependencies added beyond hedged

- `mobile_scanner`: QR scanning on the pairing screen. iOS needs `NSCameraUsageDescription`
  (already in `ios/Runner/Info.plist`).
- `web_socket_channel`: live streams.
- `local_auth`: biometric gate. An iOS build would also need `NSFaceIDUsageDescription`.
