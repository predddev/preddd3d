## 0.1.0

* Initial release of `predd3d` — menu-free 3D humanoid rig viewport and JSON-driven motion control engine for Flutter.
* Added `Human3DView` widget (with bundled Three.js WebGL renderer assets and `HumanModel` fallback on non-web platforms) to render rigged `.glb` humanoids (ReadyPlayerMe, Mixamo, Blender Rigify, Unreal, VRM) with zero built-in UI chrome.
* Added JSON motion and pose control: `HumanAnimation.fromJson` / `fromJsonString` / `toJson`, `AnimationKeyframe.fromJson` / `toJson`, `HumanPose.fromJsonString`, and `HumanController.playJson`, `playJsonMap`, `animateToJson`, `jumpToJson`, and `setPlaybackSpeed`.
* Added biomechanical pose models (`HumanPose`, `ArmPose`, `LegPose`, `SpinePose`, `HandPose`, `FingerPose`, `JointLimits`) and `HumanRigProfile`.
* Added `predd3d` CLI tools (`dart run predd3d check`, `rig`, `inspect`, `doctor`) for validating GLB rig acceptance, generating `*_rig.json` profiles, and checking project setup.
* Added the **3D Exercise Studio** example app (`example/`) demonstrating JSON-driven workouts and a live Motion JSON editor.
