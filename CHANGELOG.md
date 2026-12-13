## 0.2.0

* **Native rendering parity** — `Human3DView` now renders the identical `.glb` model, camera framing, lighting, floor grid + shadow, orbit/pinch/scroll/pan controls, auto-rotate and working `resetCamera()` on iOS/Android/desktop as on Flutter Web. Previously non-web platforms ignored `modelPath` and fell back to the procedural `HumanModel` (pink dress), so the model and behavior differed per platform.
* Native rendering uses Flutter GPU via Flutter Scene (Impeller) — no WebView. Added `NativeHumanRig`, a Dart port of the web renderer's kinematics: universal joint probing/auto-calibration, arm hang-drop, character-space ball-and-socket rotations, calibrated elbow/knee/ankle/finger hinges, companion `*_rig.json` loading, programmatic `HumanRigProfile` overrides, and world-space foot grounding. Supports asset, file and URL models; switching models preserves camera state like the web.
* Web renderer fixes: the initial `autoRotate` value is now honored when the scene is first created, and a programmatic rig profile applied before a model finishes loading now correctly overrides the companion `*_rig.json`/auto-calibration.
* **Breaking requirement** — native rendering needs Flutter ≥ 3.47 with Flutter GPU enabled in the host app (`FLTEnableFlutterGPU` on iOS, `EnableFlutterGPU` meta-data on Android; see README "Native (iOS/Android) one-time setup"). When Flutter GPU is unavailable (or no `modelPath` is given), `Human3DView` falls back to `fallbackBuilder`/`HumanModel` as before.
* Example app: gesture hints now match the input (pinch/two-finger pan on touch), an Android platform folder was generated, and Flutter GPU is enabled for iOS/Android so the Exercise Studio runs the same native 3D scene on all platforms.

## 0.1.0

* Initial release of `predd3d` — menu-free 3D humanoid rig viewport and JSON-driven motion control engine for Flutter.
* Added `Human3DView` widget (with bundled Three.js WebGL renderer assets and `HumanModel` fallback on non-web platforms) to render rigged `.glb` humanoids (ReadyPlayerMe, Mixamo, Blender Rigify, Unreal, VRM) with zero built-in UI chrome.
* Added JSON motion and pose control: `HumanAnimation.fromJson` / `fromJsonString` / `toJson`, `AnimationKeyframe.fromJson` / `toJson`, `HumanPose.fromJsonString`, and `HumanController.playJson`, `playJsonMap`, `animateToJson`, `jumpToJson`, and `setPlaybackSpeed`.
* Added biomechanical pose models (`HumanPose`, `ArmPose`, `LegPose`, `SpinePose`, `HandPose`, `FingerPose`, `JointLimits`) and `HumanRigProfile`.
* Added `predd3d` CLI tools (`dart run predd3d check`, `rig`, `inspect`, `doctor`) for validating GLB rig acceptance, generating `*_rig.json` profiles, and checking project setup.
* Added the **3D Exercise Studio** example app (`example/`) demonstrating JSON-driven workouts and a live Motion JSON editor.
