# AGENTS.md

Guidance for coding agents working on **predd3d** (Flutter package published to
pub.dev, repository `predddev/preddd3d`).

## Git identity & auth

- Commits must be authored/committed as `muhammedansaff <muhammedansaf44@gmail.com>`.
  This is the global git config; never replace it with the `predddev` machine/push
  identity. Verify before releasing:
  `git log -1 --format='%an <%ae> / %cn <%ce>'`.
- Pushes authenticate as `predddev` (repo owner) — this is expected and separate
  from commit authorship.
- A Git MCP server may be connected to the session. Prefer its branch/commit/push/PR
  tools when available; otherwise use `git` and `gh` CLI. Always verify with
  `git status`, `git log --oneline -1` and `git ls-remote` after pushing.

## Branch model (one branch per version)

| Branch | Purpose |
| --- | --- |
| `main` | Stable, latest **released** code. Receives release PRs and hotfixes only; no unreleased feature work. |
| `release/vX.Y.Z` | Long-lived branch for a specific package version (`X.Y.Z` = `version:` in `pubspec.yaml`). The lowest release branch is the frozen release line for hotfixes; the highest is active development for the next release. |
| `feat/<name>`, `fix/<name>` | Optional short-lived branches off the current `release/vX.Y.Z`, merged back via PR when a change is large or risky. |

Current branches:

- `release/v0.2.0` — released v0.2.0 (matches tag `v0.2.0`).
- `release/v0.3.0` — active development branch for the next release (v0.3.0).

Do **not** develop new features directly on `main`.

## Workflow: start a new version

1. `git checkout main && git pull` and confirm the tree is clean.
2. Create the version branch from `main`:
   `git checkout -b release/vX.Y.Z`
3. Push it immediately so the version branch exists on GitHub:
   `git push -u origin release/vX.Y.Z`
4. Do all feature work for that version on `release/vX.Y.Z` (or `feat/...` branches
   PR'd into it). Commit/push regularly.
5. Keep `pubspec.yaml` `version:` and `CHANGELOG.md` in step with the target
   version; bump when starting release prep, not mid-feature unless asked.

## Workflow: finish a version and release

1. On `release/vX.Y.Z`, update:
   - `pubspec.yaml` → `version: X.Y.Z` (pub.dev never allows republishing a version)
   - `CHANGELOG.md` → new `## X.Y.Z` entry at the top
   - `README.md` install snippet (`predd3d: ^X.Y.Z`)
   - `bin/predd3d.dart` CLI version string
   - `example/pubspec.lock` via `flutter pub get`
2. Verify:
   - `flutter analyze` (no new issues; pre-existing `material.dart` deprecation infos are OK)
   - `flutter test` and `cd example && flutter test`
   - `cd example && flutter build web` (if web/JS changed)
   - `dart run predd3d doctor`
   - `dart pub publish --dry-run` (must have 0 warnings, clean tree)
3. Commit: `Release vX.Y.Z: <summary>` and push the version branch.
4. Open a PR from `release/vX.Y.Z` → `main` (`gh pr create --base main --head release/vX.Y.Z ...`
   or Git MCP), merge it.
5. On `main`: `git pull`, tag `git tag vX.Y.Z && git push origin vX.Y.Z`.
6. Publish: `dart pub publish --force`, then verify
   `https://pub.dev/api/packages/predd3d` reports the new latest version.
7. For the next version (e.g. `v0.4.0`), return to **start a new version** from the
   updated `main`.

## Project notes

- Web renders `.glb` via Three.js (`assets/js/human_3d_renderer.js` +
  `lib/src/widgets/human_3d_view_web.dart`); iOS/Android/desktop render the same
  scene natively with Flutter GPU / `flutter_scene` (`human_3d_view_stub.dart` +
  `native_human_rig.dart`). **No WebView** on native.
- Flutter requirement is `>=3.47.0`; host apps need Flutter GPU enabled
  (`FLTEnableFlutterGPU` on iOS, `EnableFlutterGPU` meta-data on Android).
- Keep the example Exercise Studio parity across Chrome, iOS Simulator/device,
  and Android.
