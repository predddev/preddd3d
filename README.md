# predd3d — 3D Human Rig & JSON Motion Engine for Flutter

A clean, **menu-free** Flutter package for driving 3D humanoid characters dynamically from **JSON motions** or biomechanical Dart models (`HumanPose` & `HumanAnimation`).

Build fitness apps, physical therapy guides, martial arts trainers, or interactive 3D avatars — `predd3d` gives you **only the rig (`Human3DView` / `HumanModel`) and the controller (`HumanController`)** with zero forced menus, sidebars, or UI chrome.

🌐 **[Visit the predd3d landing page & live demo →](https://predddev.github.io/predddev-site/predd3d)**

---

## Example Showcase — 3D Exercise Studio (`example/`)

| Bodyweight Squats (Floor-Grounded) | Jumping Jacks (Full-Body Cardio) |
|---|---|
| ![Exercise Squats](doc/screenshots/exercise_squats.png) | ![Exercise Jumping Jacks](doc/screenshots/exercise_jumping_jacks.png) |

| Bicep Curls (Mixamo Rig + Fist Curl) | Live Motion JSON Control |
|---|---|
| ![Exercise Bicep Curls](doc/screenshots/exercise_bicep_curls.png) | ![Live Motion JSON Editor](doc/screenshots/motion_json_editor.png) |

---

## Features

- **Pure Rig + Controller (Zero Forced UI)** — Embed `Human3DView` anywhere in your own UI without built-in menus, sliders, or overlays.
- **JSON-Driven Dynamic Motion** — Load workouts or gestures straight from APIs, local JSON files, or AI output using `controller.playJson(jsonString)` and `HumanAnimation.fromJsonString(...)`.
- **Universal `.glb` Humanoid Engine** — Supports ReadyPlayerMe, Mixamo, Blender Rigify, Unreal Engine, and VRM rigs with character-space quaternion kinematics, finger/thumb curling, and world-space foot grounding.
- **Zero-Config WebGL Bundling** — Three.js + `GLTFLoader` + `OrbitControls` + `human_3d_renderer.js` are bundled inside `predd3d` package assets (`assets/js/`) — no manual `<script>` tags required in your `web/index.html`.
- **Same 3D Renderer on Every Platform** — `Human3DView` renders the identical scene (same `.glb`, camera, lighting, floor grid, orbit/zoom/pan, rig calibration) on Flutter Web **and** iOS/Android: on native it renders the same model with Flutter GPU / Flutter Scene (Impeller, no WebView). The pure-Flutter procedural `HumanModel` is only a fallback when the native GPU renderer cannot run or no `modelPath` is given.
- **Built-in `dart run predd3d` CLI** — Validate whether any `.glb` rig is accepted, inspect joint axes, generate `*_rig.json`, and audit your project setup.

---

## Installation

```bash
flutter pub add predd3d
```

If you are loading `.glb` character assets in your app, declare your model folder in `pubspec.yaml`:

```yaml
dependencies:
  flutter:
    sdk: flutter
  predd3d: ^0.2.0

flutter:
  uses-material-design: true
  assets:
    - assets/models/
```

### Native (iOS/Android) one-time setup

Native rendering uses Flutter GPU (via `flutter_scene`), which is off by
default. Enable it once per platform (the bundled `example/` app already
does this):

* **iOS** — add to `ios/Runner/Info.plist`:

  ```xml
  <key>FLTEnableFlutterGPU</key><true/>
  ```

* **Android** — add inside `<application>` in `AndroidManifest.xml`:

  ```xml
  <meta-data android:name="io.flutter.embedding.android.EnableFlutterGPU" android:value="true" />
  ```

Requires Flutter ≥ 3.47. If Flutter GPU is not enabled, `Human3DView`
falls back to `fallbackBuilder`/`HumanModel` instead of rendering the `.glb`.

---

## Quick Start: JSON-Driven 3D Exercise App

Drop `Human3DView` into your layout and pass any motion JSON string (from your backend, local asset, or state) to `HumanController.playJson(...)`:

```dart
import 'package:flutter/material.dart';
import 'package:predd3d/predd3d.dart';

class WorkoutPlayer extends StatefulWidget {
  const WorkoutPlayer({super.key});

  @override
  State<WorkoutPlayer> createState() => _WorkoutPlayerState();
}

class _WorkoutPlayerState extends State<WorkoutPlayer> {
  late final HumanController _controller;

  static const String squatMotionJson = '''
  {
    "name": "Bodyweight Squats",
    "durationMs": 1800,
    "looping": true,
    "keyframes": [
      {
        "time": 0.0,
        "curve": "easeInOut",
        "pose": {
          "leftLeg": { "hipFlexion": 0, "kneeFlexion": 0 },
          "rightLeg": { "hipFlexion": 0, "kneeFlexion": 0 }
        }
      },
      {
        "time": 0.5,
        "curve": "easeInOutCubic",
        "pose": {
          "leftLeg": { "hipFlexion": 80, "kneeFlexion": 95, "ankleFlexion": 20 },
          "rightLeg": { "hipFlexion": 80, "kneeFlexion": 95, "ankleFlexion": 20 },
          "leftArm": { "shoulderFlexion": 55, "elbowFlexion": 25 },
          "rightArm": { "shoulderFlexion": 55, "elbowFlexion": 25 },
          "spine": { "lowerFlexion": 22 }
        }
      },
      {
        "time": 1.0,
        "curve": "easeOut",
        "pose": {
          "leftLeg": { "hipFlexion": 0, "kneeFlexion": 0 },
          "rightLeg": { "hipFlexion": 0, "kneeFlexion": 0 }
        }
      }
    ]
  }
  ''';

  @override
  void initState() {
    super.initState();
    _controller = HumanController();
    _controller.playJson(squatMotionJson);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Human3DView(
        controller: _controller,
        modelPath: 'assets/models/athlete.glb',
        autoRotate: false,
      ),
    );
  }
}
```

### Controlling Single Poses or Playback Speed

```dart
// Smoothly transition to a single pose JSON
await controller.animateToJson('''
{
  "rightArm": { "shoulderFlexion": 80, "shoulderAbduction": 30, "elbowFlexion": 85 }
}
''');

// Adjust speed dynamically (0.1x to 4.0x)
controller.setPlaybackSpeed(1.5);

// Stop animation and hold current pose
controller.stop();
```

---

## Motion JSON Schema

Both `HumanAnimation.fromJson(...)` and `HumanController.playJson(...)` accept:

- **`name`** *(string, optional)*: Display/debug name of the motion.
- **`durationMs`** *(int)*: Duration of one animation cycle in milliseconds.
- **`looping`** *(bool)*: Whether the animation repeats continuously.
- **`keyframes`** *(array)*:
  - **`time`** *(0.0–1.0)*: Normalized position in the cycle.
  - **`curve`** *(string, optional)*: `linear`, `easeIn`, `easeOut`, `easeInOut`, `easeInOutCubic`, `easeInOutQuart`, `decelerate`, `fastOutSlowIn`, `bounceOut`.
  - **`pose`** *(object)*: Any subset of `leftArm`, `rightArm`, `leftLeg`, `rightLeg`, `spine` (omitted joints stay at `0°` neutral):
    - Arms: `shoulderFlexion`, `shoulderAbduction`, `shoulderRotation`, `elbowFlexion`, `forearmRotation`, `hand` (`wristFlexion`, `wristDeviation`, `thumb`, `index`, `middle`, `ring`, `pinky` with `mcpFlexion`, `pipFlexion`, `dipFlexion`).
    - Legs: `hipFlexion`, `hipAbduction`, `hipRotation`, `kneeFlexion`, `ankleFlexion`, `footRotation`.
    - Spine: `lowerFlexion`, `lowerLateralBend`, `lowerRotation`, `midFlexion`, `midLateralBend`, `midRotation`, `neckFlexion`, `neckLateralBend`, `neckRotation`.

---

## CLI Tools (`dart run predd3d`)

`predd3d` includes a CLI executable (`executables: predd3d`) so you can verify if a `.glb` rig is accepted, generate `*_rig.json` calibration files, and check your project setup before running your app.

### 1. Check if a `.glb` Rig is Accepted (`check`)

Validates glTF binary structure, skeletal skinning, all **16 required humanoid bones**, optional spine/toe alignment bones, **10 finger groups**, and any companion `*_rig.json`:

```bash
dart run predd3d check assets/models/character.glb
```

Example output:

```text
======================================================================
 Checking 3D Rig: example/assets/models/human_male.glb
======================================================================
Rig Architecture : ReadyPlayerMe
Skins / Joints   : 1 skin(s), 67 joint(s)
Required Bones   : 16 / 16
Finger Groups    : 10 / 10
Rig Profile JSON : example/assets/models/human_male_rig.json (valid)

✅ RIG ACCEPTED — Model is ready for predd3d.
```

Exits with code `0` if accepted and `1` if rejected. Pass `--json` for CI pipelines:

```bash
dart run predd3d check assets/models/character.glb --json
```

### 2. Generate a Rig Profile (`rig`)

Probes bone axes, rest arm elevation (T-pose vs A-pose), and facing direction (`+Z` / `-Z`) to write `<model>_rig.json` alongside your `.glb`:

```bash
dart run predd3d rig assets/models/character.glb
```

### 3. Inspect a Rig Without Writing Files (`inspect`)

```bash
dart run predd3d inspect assets/models/character.glb
```

### 4. Audit Your Flutter Project (`doctor`)

Checks `pubspec.yaml`, `assets/models/*.glb`, `*_rig.json` profiles, and asset declarations:

```bash
dart run predd3d doctor
```

### Optional Global Install

```bash
dart pub global activate predd3d
predd3d check assets/models/character.glb
```

For full rig customization details, see [CUSTOM_MODELS_GUIDE.md](CUSTOM_MODELS_GUIDE.md).

---

## Pure-Flutter Procedural Widget (`HumanModel`)

If you don't need `.glb` files at all, use `HumanModel` with zero external assets:

```dart
HumanModel(
  controller: _controller,
  renderMode: RenderMode.dressed, // dressed, dressedWithSkeleton, or skeleton
  dressStyle: DressStyle.sportyDress,
)
```

---

## Running the Exercise Studio Example App

```bash
cd example
flutter pub get
flutter run -d chrome   # or: -d ios / -d android — same model, renderer and controls everywhere
```

---

## pub.dev Pre-Publish Checklist

```bash
flutter test
(cd example && flutter test)
dart analyze
dart run predd3d doctor
dart pub publish --dry-run
```

---

## License

MIT — see [LICENSE](LICENSE).
