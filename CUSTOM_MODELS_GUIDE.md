# 3D Humanoid Models Guide (`predd3d`)

`predd3d` features a **Universal 3D Kinematics Engine** that allows you to drive **any rigged humanoid 3D model (`.glb`)** using the same high-level Flutter `HumanPose` and `HumanAnimation` API.

---

## Table of Contents

1. [Quick Workflow](#quick-workflow)
2. [Step 1: Add Your `.glb` Model to Assets](#step-1-add-your-glb-model-to-assets)
3. [Step 2: Generate the Rig Profile](#step-2-generate-the-rig-profile)
4. [Step 3: Load the Model in Your Flutter App](#step-3-load-the-model-in-your-flutter-app)
5. [Step 4: AI-Assisted Joint Tuning](#step-4-ai-assisted-joint-tuning)
6. [Supported Rig Standards](#supported-rig-standards)
7. [Troubleshooting & FAQ](#troubleshooting--faq)

---

## Quick Workflow

```
1. Download any rigged .glb model (Mixamo, ReadyPlayerMe, Blender, Sketchfab)
   │
2. Place it in: assets/models/my_character.glb
   │
2. Validate your rig is accepted:
   dart run predd3d check assets/models/my_character.glb
   │
3. Generate the rig profile (optional):
   dart run predd3d rig assets/models/my_character.glb
   │
4. (Optional) Tweak or paste my_character_rig.json to an AI if any limb needs adjustment
   │
5. Run your app — predd3d automatically links the model and profile!
```

---

## Step 1: Add Your `.glb` Model to Assets

1. Place your 3D model file (e.g. `athlete.glb`) into your Flutter assets folder:
   ```
   my_flutter_app/
   └── assets/
       └── models/
           └── athlete.glb
   ```

2. Register the folder in your `pubspec.yaml`:
   ```yaml
   flutter:
     uses-material-design: true
     assets:
       - assets/models/
   ```

---

## Step 2: Generate the Rig Profile

Different 3D software (Blender, Maya, Mixamo, Unreal) export bone rolls and rest poses differently (T-pose vs. A-pose). 

Generate an editable Rig Profile using the **`predd3d` CLI**:

### Method A: Direct Project Command (Recommended)
Inside any Flutter project that depends on `predd3d`:
```bash
dart run predd3d assets/models/athlete.glb
```

### Method B: Global CLI Tool (Run `predd3d` from anywhere)
Activate `predd3d` globally once:
```bash
# If using the local package:
dart pub global activate --source path /path/to/predd3d

# Or once published on pub.dev:
dart pub global activate predd3d
```
Then simply run anywhere:
```bash
predd3d assets/models/athlete.glb
```

### Inspecting Models Without Saving:
You can also inspect a model's bones and rest angles without creating files:
```bash
dart run predd3d inspect assets/models/athlete.glb
```

### What this command does:
1. Automatically parses the `.glb` bone hierarchy and skins.
2. Identifies all 16–19 humanoid anatomical bones.
3. Measures the rest-pose elevation angle of the arms (detects T-pose vs. A-pose).
4. Determines model facing direction (`+Z` or `-Z`).
5. Generates a clean, editable `athlete_rig.json` right next to your model:
   ```
   assets/models/
   ├── athlete.glb
   └── athlete_rig.json   <-- Auto-generated profile
   ```

> **Note:** If you skip this step, `predd3d` will automatically use its real-time probe engine to auto-detect axes on load. Creating the file is recommended because it lets you fine-tune or ask an AI to fix any quirk.

---

## Step 3: Load the Model in Your Flutter App

Pass your model path directly to `Human3DView` (exported by `package:predd3d/predd3d.dart`):

```dart
import 'package:flutter/material.dart';
import 'package:predd3d/predd3d.dart';

class CharacterScreen extends StatefulWidget {
  const CharacterScreen({super.key});

  @override
  State<CharacterScreen> createState() => _CharacterScreenState();
}

class _CharacterScreenState extends State<CharacterScreen> {
  late final HumanController _controller;

  @override
  void initState() {
    super.initState();
    _controller = HumanController(
      initialPose: const HumanPose(
        leftArm: ArmPose(shoulderFlexion: 10, elbowFlexion: 15),
        rightArm: ArmPose(shoulderFlexion: 10, elbowFlexion: 15),
      ),
    );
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
        modelPath: 'assets/models/athlete.glb', // <-- Your custom model path
        autoRotate: false,
      ),
    );
  }
}
```

The engine automatically looks for `assets/models/athlete_rig.json`. If found, it applies your custom configuration; if not, it falls back to dynamic auto-calibration.

---

## Step 4: AI-Assisted Joint Tuning

Inside `<model>_rig.json`, you have complete control over each joint:

```json
{
  "metadata": {
    "detectedRigType": "ReadyPlayerMe",
    "mappedBonesCount": 19
  },
  "modelOrientation": {
    "rotationYOffsetDeg": 0.0
  },
  "kinematics": {
    "leftArm": {
      "abductionAxis": "x",
      "abductionSign": -1,
      "flexionAxis": "z",
      "flexionSign": 1,
      "restElevationDeg": 33.2,
      "targetNeutralHangDeg": 10.0
    },
    "rightArm": {
      "abductionAxis": "x",
      "abductionSign": -1,
      "flexionAxis": "z",
      "flexionSign": -1,
      "restElevationDeg": 33.2,
      "targetNeutralHangDeg": 10.0
    },
    "leftElbow": { "axis": "z", "sign": 1 },
    "rightElbow": { "axis": "z", "sign": -1 },
    "leftKnee": { "axis": "x", "sign": -1 },
    "rightKnee": { "axis": "x", "sign": -1 }
  }
}
```

### Prompting AI to Fix Inverted or Quirky Limbs

If you test your model and notice a limb is moving in the wrong direction, you can copy the JSON content and ask an AI (ChatGPT, Claude, Gemini):

> **Copy-paste prompt example:**
> 
> *"Here is my predd3d rig configuration file for my custom 3D model. When I perform squats, the knees bend forward like an alien instead of backward. Also, the left arm abducts inward instead of outward. How should I update the axis or signs in this JSON?"*

The AI will output the exact corrected lines:
```json
"leftKnee": { "axis": "x", "sign": 1 }
```
Paste it back into `<model>_rig.json`, save, and hot-restart (`R`).

---

## Supported Rig Standards

`predd3d` ships with bone alias dictionaries for all major humanoid standards:

| Standard | Typical Bone Names | Arm Rest Pose |
| :--- | :--- | :--- |
| **Mixamo** | `mixamorig:Hips`, `mixamorig:LeftArm`, `mixamorig:LeftLeg` | T-Pose (90°) |
| **ReadyPlayerMe / Clean** | `Hips`, `LeftArm`, `LeftForeArm`, `LeftUpLeg` | A-Pose (33°–45°) |
| **Blender Rigify** | `pelvis`, `upper_arm.L`, `forearm.L`, `thigh.L`, `shin.L` | T-Pose or A-Pose |
| **Unreal Engine** | `pelvis`, `upperarm_l`, `lowerarm_l`, `thigh_l`, `calf_l` | A-Pose |
| **VRM / VRoid** | `J_Bip_C_Hips`, `J_Bip_L_UpperArm`, `J_Bip_L_LowerArm` | T-Pose (90°) |

### Required Humanoid Bones (16 Total)

To pass rig validation (`latestRigReport.passed == true`), the model must contain these standard humanoid bones:
- **Core:** `Hips`, `Spine`, `Neck`, `Head`
- **Left Arm:** `LeftArm`, `LeftForeArm`, `LeftHand`
- **Right Arm:** `RightArm`, `RightForeArm`, `RightHand`
- **Left Leg:** `LeftUpLeg`, `LeftLeg`, `LeftFoot`
- **Right Leg:** `RightUpLeg`, `RightLeg`, `RightFoot`

*(Optional bones like `LeftToeBase`, `Spine1`, `Spine2`, and fingers `Thumb`, `Index`, `Middle`, `Ring`, `Pinky` are mapped automatically if present).*

---

## Troubleshooting & FAQ

### Q1: The model is facing away from the camera.
- In `<model>_rig.json`, set `"rotationYOffsetDeg": 180.0` under `"modelOrientation"`.

### Q2: Arms are cutting into the torso when in casual standing pose.
- Check `"restElevationDeg"` in `<model>_rig.json`.
  - For **T-pose** models (Mixamo): typically `80.0` to `90.0`.
  - For **A-pose** models (ReadyPlayerMe): typically `30.0` to `45.0`.
  - For models exported with arms already hanging down: set to `10.0`.

### Q3: A knee or elbow bends backward.
- Flip the `"sign"` from `1` to `-1` (or from `-1` to `1`) in `"leftKnee"`, `"rightKnee"`, or `"leftElbow"`.

### Q4: My model has custom bone names not matching any standard.
- Open `<model>_rig.json` and map your custom bone names under `"boneNameMapping"`:
  ```json
  "boneNameMapping": {
    "LeftArm": "Bip01_L_UpperArm",
    "LeftForeArm": "Bip01_L_Forearm"
  }
  ```

---

## Programmatic Dart API (Production Usage)

`predd3d` is a headless, developer-first library. In your production Flutter app, there are **no dialogs, popups, or UI overlays** — everything is controlled **programmatically via Dart code**:

### Method 1: Automatic Asset Pairing (Zero Code Configuration)
Simply place your generated `<model>_rig.json` alongside your `.glb` file in your assets folder:
```
assets/models/
├── athlete.glb
└── athlete_rig.json
```
And pass the model path in Dart:
```dart
Web3DHumanViewport(
  controller: controller,
  modelPath: 'assets/models/athlete.glb',
)
```
The engine automatically detects and loads the paired JSON profile.

### Method 2: Strongly-Typed Dart `HumanRigProfile` Object
If you want to configure or override the rig dynamically in Dart code (without storing a JSON file):
```dart
import 'package:predd3d/predd3d.dart';

final myCustomRig = HumanRigProfile(
  rotationYOffsetDeg: 0.0,
  leftArm: ArmRigConfig(
    abductionAxis: Axis3D.x,
    abductionSign: -1,
    flexionAxis: Axis3D.z,
    flexionSign: 1,
    restElevationDeg: 35.0,
  ),
  leftKnee: JointRigConfig(axis: Axis3D.x, sign: -1),
  leftElbow: JointRigConfig(axis: Axis3D.z, sign: 1),
);

// Pass directly in code:
Web3DHumanViewport(
  controller: controller,
  modelPath: 'assets/models/athlete.glb',
  rigProfile: myCustomRig, // <-- Programmatic Dart configuration
)
```

---

## Example Demo App Only (Debug Inspector)

*(For testing during development)*

If you run the bundled demo app in `example/` (`flutter run -d chrome`), you will see a demo button labeled **`Rig Profile • View / Copy for AI`** in the sample screen's top overlay. 

This dialog is **not part of the core package** — it was included in the demo viewer solely as a convenience so you can inspect the live Three.js bone matrices and copy the JSON to clipboard without opening your terminal. In your own apps, you do not use this dialog.
