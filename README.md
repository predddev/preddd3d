# Human Pose 3D — Flutter Package (`predd3d`)

A Flutter package for procedural 3D human animation. Pass high-level joint values
(elbowFlexion, kneeFlexion, fingerCurl…) and the package drives a skeletal 3D-like
human character — no GIF, no video, no separate 3D engine required.

---

## Features

- 🦴 **Full skeleton** — Shoulder, elbow, wrist, fingers, hip, knee, ankle, spine, neck
- 🎞️ **Smooth animations** — Pose transitions with configurable easing curves
- 🔑 **Keyframe system** — Build multi-step animation sequences
- 🎨 **Customisable** — Colours, stroke weights, silhouette fill, joint dots
- 🧩 **Developer-first API** — Intuitive `HumanPose` / `ArmPose` / `LegPose` data classes
- ✅ **Pure Flutter** — No native plugins, no platform channels

---

## Quick start

```dart
import 'package:predd3d/predd3d.dart';

// Static pose
HumanModel(
  pose: HumanPose(
    leftArm: ArmPose(shoulderFlexion: 20, elbowFlexion: 90),
    rightArm: ArmPose(shoulderFlexion: 20, elbowFlexion: 90),
  ),
)

// Animated via controller
final ctrl = HumanController();

HumanModel(controller: ctrl)

// Smooth transition
await ctrl.animateTo(
  HumanPose(rightArm: ArmPose(elbowFlexion: 90)),
  duration: const Duration(milliseconds: 600),
  curve: Curves.easeInOutCubic,
);

// Keyframe animation
await ctrl.playAnimation(HumanAnimation(
  name: 'wave',
  duration: const Duration(milliseconds: 1000),
  looping: true,
  keyframes: [
    AnimationKeyframe(
      pose: HumanPose(rightArm: ArmPose(shoulderFlexion: 90, elbowFlexion: 0)),
      time: 0.0,
    ),
    AnimationKeyframe(
      pose: HumanPose(rightArm: ArmPose(shoulderFlexion: 90, elbowFlexion: 90)),
      time: 0.5,
      curve: Curves.easeIn,
    ),
    AnimationKeyframe(
      pose: HumanPose(rightArm: ArmPose(shoulderFlexion: 90, elbowFlexion: 0)),
      time: 1.0,
      curve: Curves.easeOut,
    ),
  ],
));
```

---

## Public API

### Data models

| Type | Purpose |
|---|---|
| `HumanPose` | Full-body pose (root). Composes all body-part poses. |
| `ArmPose` | Shoulder, elbow, forearm, hand. |
| `LegPose` | Hip, knee, ankle, foot. |
| `HandPose` | Wrist + all five fingers. |
| `FingerPose` | MCP, PIP, DIP joints (or convenience `fingerCurl`). |
| `SpinePose` | Lower spine, mid spine, neck/head. |
| `HumanAnimation` | Timed keyframe sequence with easing. |
| `AnimationKeyframe` | A pose + normalized time + easing curve. |
| `JointLimits` | Anatomical min/max constants for every joint. |

### Widget & Controller

| Type | Purpose |
|---|---|
| `HumanModel` | Flutter widget that renders the character. |
| `HumanController` | Drives pose transitions and keyframe animations. |

### `HumanModel` parameters

| Parameter | Type | Description |
|---|---|---|
| `pose` | `HumanPose?` | Static pose (required if no controller). |
| `controller` | `HumanController?` | Animated controller. |
| `renderMode` | `RenderMode` | `dressed` (default 3D in dress), `dressedWithSkeleton`, or `skeleton`. |
| `dressStyle` | `DressStyle` | `aLineDress`, `sportyDress`, `eveningGown`, `tunicDress`. |
| `dressColor` | `Color` | Dress garment fabric colour. |
| `dressAccentColor`| `Color` | Belt, trim, and piping colour. |
| `skinColor` | `Color` | Mannequin / humanoid skin tone. |
| `hairColor` | `Color` | Stylized hair colour. |
| `primaryColor` | `Color` | Bone/line colour in skeleton mode. |
| `jointColor` | `Color` | Joint dot colour. |
| `showJoints` | `bool` | Toggle joint dots. |
| `showSilhouette`| `bool` | Toggle body silhouette capsules. |
| `strokeScale` | `double` | Scales line thickness. |
| `backgroundColor`| `Color` | Canvas background. |

---

## 3-Joint Finger Articulation System

Each finger (Thumb, Index, Middle, Ring, Pinky) has 3 independent anatomical articulation joints:
- **Joint 1: MCP (Metacarpophalangeal / Knuckle)**: 0° to 90°
- **Joint 2: PIP (Proximal Interphalangeal / Middle joint)**: 0° to 100°
- **Joint 3: DIP (Distal Interphalangeal / Fingertip joint)**: 0° to 80°

```dart
// Detailed control of all 3 joints on a finger
final indexFinger = FingerPose(
  mcpFlexion: 45, // Knuckle bent halfway
  pipFlexion: 70, // Middle segment curled
  dipFlexion: 35, // Tip bent
);

// Or convenience proportional curl (0 to 100)
final curled = FingerPose.fromCurl(80);
```

---

## Downloading External 3D Rigged Humanoids (GLB) from the Internet

If you want to load external photorealistic 3D human characters in dresses (.glb files):

1. **Where to get free rigged 3D models in dress**:
   - **Mixamo** (mixamo.com) — Free Adobe account. Choose characters like *Sporty Casual*, *Remy*, or *Michelle* wearing casual/athletic dresses. Export as FBX/GLB.
   - **Ready Player Me** (readyplayer.me) — Create custom 3D dressed avatars and export as `.glb`.
   - **Sketchfab** (sketchfab.com) — Search `"humanoid dress rigged glb"` with CC0 / Free license.

2. **Loading into Flutter**:
   Add `flutter_3d_controller` to `pubspec.yaml`:
   ```yaml
   dependencies:
     flutter_3d_controller: ^2.3.0
   ```
   Drop the downloaded `.glb` file into `assets/models/humanoid_dress.glb` and display:
   ```dart
   Flutter3DViewer(
     src: 'assets/models/humanoid_dress.glb',
   )
   ```

---

## 3D Humanoid Models & Universal Rig Engine

`predd3d` features a universal 3D kinematics engine supporting **any rigged humanoid `.glb` model** (Mixamo, ReadyPlayerMe, Blender Rigify, Unreal Engine, VRoid).

- 📖 **[Read the Full Custom Models Guide](CUSTOM_MODELS_GUIDE.md)** for step-by-step instructions.
- ⚙️ **Generate Rig Profiles**: Use `dart run bin/generate_rig_profile.dart <path/to/model.glb>` to generate an editable JSON profile for AI-assisted joint tuning.

---

## All angles are in degrees

Zero is the anatomical neutral position. Positive direction follows standard
biomechanical conventions (flexion +, extension −; abduction +, adduction −).

---

## Roadmap

- [x] Stage 1 — Procedural 3D skeleton & 3-joint finger articulation renderer
- [x] Stage 2 — HumanController + pose transitions & easing
- [x] Stage 3 — Keyframe animation system with loop cycles
- [x] Stage 4 — Procedural 3D Dressed Humanoid renderer with custom dress styles
- [ ] Stage 5 — Inverse kinematics (IK) for hand/foot targets
- [ ] Stage 6 — pub.dev publication

---

## License

MIT — see [LICENSE](LICENSE).
