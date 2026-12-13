# predd3d — 3D Exercise Studio Example

Showcases `Human3DView` + `HumanController` driving rigged `.glb`
characters (ReadyPlayerMe athlete + Mixamo tactical) from JSON motion
payloads: squats, jumping jacks, bicep curls, high knees and more, plus a
live Motion JSON editor (`controller.playJson(...)`).

The same model, camera, lighting and orbit/pinch/scroll controls are used
on every platform: Three.js WebGL on Flutter Web, native Flutter GPU
(Flutter Scene) on iOS/Android — no WebView.

## Run

```bash
flutter pub get
flutter run -d chrome   # or: -d ios / -d android
```

Native iOS/Android runs require Flutter ≥ 3.47 with Flutter GPU enabled
(already configured in `ios/Runner/Info.plist` and
`android/app/src/main/AndroidManifest.xml` for this example).

Drag to orbit 360°, pinch/scroll to zoom, two-finger/right-drag to pan.
