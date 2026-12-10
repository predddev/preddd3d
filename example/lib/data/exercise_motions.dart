import 'package:flutter/material.dart';

/// Represents an exercise or motion preset stored as a dynamic JSON payload.
class ExerciseMotion {
  final String id;
  final String title;
  final String category;
  final String muscles;
  final String durationLabel;
  final IconData icon;
  final Color accentColor;
  final String jsonPayload;

  const ExerciseMotion({
    required this.id,
    required this.title,
    required this.category,
    required this.muscles,
    required this.durationLabel,
    required this.icon,
    required this.accentColor,
    required this.jsonPayload,
  });
}

/// Neutral ready stance pose.
const String kNeutralStanceJson = '''
{
  "leftArm": { "shoulderFlexion": 5, "shoulderAbduction": 6, "elbowFlexion": 12 },
  "rightArm": { "shoulderFlexion": 5, "shoulderAbduction": 6, "elbowFlexion": 12 }
}
''';

/// JSON-driven workout & motion presets passed directly into
/// `HumanController.playJson(...)`.
const List<ExerciseMotion> kExerciseMotions = [
  ExerciseMotion(
    id: 'squats',
    title: 'Bodyweight Squats',
    category: 'Lower Body',
    muscles: 'Quads • Glutes • Core',
    durationLabel: '1.8s / rep',
    icon: Icons.fitness_center,
    accentColor: Color(0xFF00E5A3),
    jsonPayload: '''{
  "name": "Bodyweight Squats",
  "durationMs": 1800,
  "looping": true,
  "keyframes": [
    {
      "time": 0.0,
      "curve": "easeInOut",
      "pose": {
        "leftLeg": { "hipFlexion": 0, "kneeFlexion": 0 },
        "rightLeg": { "hipFlexion": 0, "kneeFlexion": 0 },
        "leftArm": { "shoulderFlexion": 15, "elbowFlexion": 30 },
        "rightArm": { "shoulderFlexion": 15, "elbowFlexion": 30 }
      }
    },
    {
      "time": 0.45,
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
      "time": 0.55,
      "curve": "linear",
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
        "rightLeg": { "hipFlexion": 0, "kneeFlexion": 0 },
        "leftArm": { "shoulderFlexion": 15, "elbowFlexion": 30 },
        "rightArm": { "shoulderFlexion": 15, "elbowFlexion": 30 }
      }
    }
  ]
}''',
  ),
  ExerciseMotion(
    id: 'jumping_jacks',
    title: 'Jumping Jacks',
    category: 'Cardio',
    muscles: 'Full Body • Shoulders',
    durationLabel: '1.1s / rep',
    icon: Icons.directions_run,
    accentColor: Color(0xFF38BDF8),
    jsonPayload: '''{
  "name": "Jumping Jacks",
  "durationMs": 1100,
  "looping": true,
  "keyframes": [
    {
      "time": 0.0,
      "curve": "easeInOut",
      "pose": {
        "leftArm": { "shoulderAbduction": 8, "elbowFlexion": 10 },
        "rightArm": { "shoulderAbduction": 8, "elbowFlexion": 10 },
        "leftLeg": { "hipAbduction": 0 },
        "rightLeg": { "hipAbduction": 0 }
      }
    },
    {
      "time": 0.5,
      "curve": "easeOut",
      "pose": {
        "leftArm": { "shoulderAbduction": 160, "elbowFlexion": 15 },
        "rightArm": { "shoulderAbduction": 160, "elbowFlexion": 15 },
        "leftLeg": { "hipAbduction": 24 },
        "rightLeg": { "hipAbduction": 24 },
        "spine": { "midFlexion": -5 }
      }
    },
    {
      "time": 1.0,
      "curve": "easeIn",
      "pose": {
        "leftArm": { "shoulderAbduction": 8, "elbowFlexion": 10 },
        "rightArm": { "shoulderAbduction": 8, "elbowFlexion": 10 },
        "leftLeg": { "hipAbduction": 0 },
        "rightLeg": { "hipAbduction": 0 }
      }
    }
  ]
}''',
  ),
  ExerciseMotion(
    id: 'bicep_curls',
    title: 'Bicep Curls',
    category: 'Upper Body',
    muscles: 'Biceps • Forearms • Grip',
    durationLabel: '1.4s / rep',
    icon: Icons.sports_gymnastics,
    accentColor: Color(0xFFF43F5E),
    jsonPayload: '''{
  "name": "Bicep Curls",
  "durationMs": 1400,
  "looping": true,
  "keyframes": [
    {
      "time": 0.0,
      "curve": "easeInOut",
      "pose": {
        "leftArm": {
          "shoulderFlexion": 0,
          "shoulderAbduction": 5,
          "elbowFlexion": 15,
          "hand": { "index": { "mcpFlexion": 54, "pipFlexion": 60, "dipFlexion": 48 } }
        },
        "rightArm": {
          "shoulderFlexion": 0,
          "shoulderAbduction": 5,
          "elbowFlexion": 15,
          "hand": { "index": { "mcpFlexion": 54, "pipFlexion": 60, "dipFlexion": 48 } }
        }
      }
    },
    {
      "time": 0.5,
      "curve": "easeInOutCubic",
      "pose": {
        "leftArm": {
          "shoulderFlexion": 15,
          "shoulderAbduction": 8,
          "elbowFlexion": 135,
          "hand": {
            "thumb": { "mcpFlexion": 72, "pipFlexion": 80, "dipFlexion": 64 },
            "index": { "mcpFlexion": 90, "pipFlexion": 100, "dipFlexion": 80 },
            "middle": { "mcpFlexion": 90, "pipFlexion": 100, "dipFlexion": 80 },
            "ring": { "mcpFlexion": 90, "pipFlexion": 100, "dipFlexion": 80 },
            "pinky": { "mcpFlexion": 90, "pipFlexion": 100, "dipFlexion": 80 }
          }
        },
        "rightArm": {
          "shoulderFlexion": 15,
          "shoulderAbduction": 8,
          "elbowFlexion": 135,
          "hand": {
            "thumb": { "mcpFlexion": 72, "pipFlexion": 80, "dipFlexion": 64 },
            "index": { "mcpFlexion": 90, "pipFlexion": 100, "dipFlexion": 80 },
            "middle": { "mcpFlexion": 90, "pipFlexion": 100, "dipFlexion": 80 },
            "ring": { "mcpFlexion": 90, "pipFlexion": 100, "dipFlexion": 80 },
            "pinky": { "mcpFlexion": 90, "pipFlexion": 100, "dipFlexion": 80 }
          }
        }
      }
    },
    {
      "time": 1.0,
      "curve": "easeOut",
      "pose": {
        "leftArm": { "shoulderFlexion": 0, "shoulderAbduction": 5, "elbowFlexion": 15 },
        "rightArm": { "shoulderFlexion": 0, "shoulderAbduction": 5, "elbowFlexion": 15 }
      }
    }
  ]
}''',
  ),
  ExerciseMotion(
    id: 'high_knees',
    title: 'High Knees Sprint',
    category: 'HIIT',
    muscles: 'Hip Flexors • Core • Cardio',
    durationLabel: '0.9s / cycle',
    icon: Icons.bolt,
    accentColor: Color(0xFFF59E0B),
    jsonPayload: '''{
  "name": "High Knees Sprint",
  "durationMs": 900,
  "looping": true,
  "keyframes": [
    {
      "time": 0.0,
      "curve": "easeInOut",
      "pose": {
        "leftLeg": { "hipFlexion": 75, "kneeFlexion": 85, "ankleFlexion": 15 },
        "rightLeg": { "hipFlexion": -10, "kneeFlexion": 5 },
        "leftArm": { "shoulderFlexion": -25, "elbowFlexion": 50 },
        "rightArm": { "shoulderFlexion": 50, "elbowFlexion": 85 },
        "spine": { "lowerLateralBend": 2 }
      }
    },
    {
      "time": 0.25,
      "curve": "linear",
      "pose": {
        "leftLeg": { "hipFlexion": 10, "kneeFlexion": 10 },
        "rightLeg": { "hipFlexion": 10, "kneeFlexion": 10 },
        "leftArm": { "shoulderFlexion": 0, "elbowFlexion": 40 },
        "rightArm": { "shoulderFlexion": 0, "elbowFlexion": 40 }
      }
    },
    {
      "time": 0.5,
      "curve": "easeInOut",
      "pose": {
        "leftLeg": { "hipFlexion": -10, "kneeFlexion": 5 },
        "rightLeg": { "hipFlexion": 75, "kneeFlexion": 85, "ankleFlexion": 15 },
        "leftArm": { "shoulderFlexion": 50, "elbowFlexion": 85 },
        "rightArm": { "shoulderFlexion": -25, "elbowFlexion": 50 },
        "spine": { "lowerLateralBend": -2 }
      }
    },
    {
      "time": 0.75,
      "curve": "linear",
      "pose": {
        "leftLeg": { "hipFlexion": 10, "kneeFlexion": 10 },
        "rightLeg": { "hipFlexion": 10, "kneeFlexion": 10 },
        "leftArm": { "shoulderFlexion": 0, "elbowFlexion": 40 },
        "rightArm": { "shoulderFlexion": 0, "elbowFlexion": 40 }
      }
    },
    {
      "time": 1.0,
      "curve": "easeInOut",
      "pose": {
        "leftLeg": { "hipFlexion": 75, "kneeFlexion": 85, "ankleFlexion": 15 },
        "rightLeg": { "hipFlexion": -10, "kneeFlexion": 5 },
        "leftArm": { "shoulderFlexion": -25, "elbowFlexion": 50 },
        "rightArm": { "shoulderFlexion": 50, "elbowFlexion": 85 },
        "spine": { "lowerLateralBend": 2 }
      }
    }
  ]
}''',
  ),
  ExerciseMotion(
    id: 'overhead_press',
    title: 'Overhead Shoulder Press',
    category: 'Strength',
    muscles: 'Deltoids • Triceps • Traps',
    durationLabel: '1.6s / rep',
    icon: Icons.keyboard_double_arrow_up,
    accentColor: Color(0xFFA855F7),
    jsonPayload: '''{
  "name": "Overhead Shoulder Press",
  "durationMs": 1600,
  "looping": true,
  "keyframes": [
    {
      "time": 0.0,
      "curve": "easeInOut",
      "pose": {
        "leftArm": { "shoulderAbduction": 80, "shoulderFlexion": 10, "elbowFlexion": 95 },
        "rightArm": { "shoulderAbduction": 80, "shoulderFlexion": 10, "elbowFlexion": 95 }
      }
    },
    {
      "time": 0.5,
      "curve": "easeOut",
      "pose": {
        "leftArm": { "shoulderAbduction": 155, "shoulderFlexion": 15, "elbowFlexion": 10 },
        "rightArm": { "shoulderAbduction": 155, "shoulderFlexion": 15, "elbowFlexion": 10 }
      }
    },
    {
      "time": 1.0,
      "curve": "easeInOut",
      "pose": {
        "leftArm": { "shoulderAbduction": 80, "shoulderFlexion": 10, "elbowFlexion": 95 },
        "rightArm": { "shoulderAbduction": 80, "shoulderFlexion": 10, "elbowFlexion": 95 }
      }
    }
  ]
}''',
  ),
  ExerciseMotion(
    id: 'greeting_wave',
    title: 'Trainer Greeting Wave',
    category: 'Gesture / NPC',
    muscles: 'Right Shoulder • Elbow • Wrist',
    durationLabel: '1.2s / cycle',
    icon: Icons.waving_hand,
    accentColor: Color(0xFF2DD4BF),
    jsonPayload: '''{
  "name": "Trainer Greeting Wave",
  "durationMs": 1200,
  "looping": true,
  "keyframes": [
    {
      "time": 0.0,
      "curve": "easeInOut",
      "pose": {
        "rightArm": { "shoulderFlexion": 80, "shoulderAbduction": 25, "elbowFlexion": 90 },
        "leftArm": { "shoulderFlexion": 5, "shoulderAbduction": 6, "elbowFlexion": 12 },
        "spine": { "neckRotation": -8 }
      }
    },
    {
      "time": 0.5,
      "curve": "easeInOut",
      "pose": {
        "rightArm": { "shoulderFlexion": 80, "shoulderAbduction": 42, "elbowFlexion": 68 },
        "leftArm": { "shoulderFlexion": 5, "shoulderAbduction": 6, "elbowFlexion": 12 },
        "spine": { "neckRotation": -8 }
      }
    },
    {
      "time": 1.0,
      "curve": "easeInOut",
      "pose": {
        "rightArm": { "shoulderFlexion": 80, "shoulderAbduction": 25, "elbowFlexion": 90 },
        "leftArm": { "shoulderFlexion": 5, "shoulderAbduction": 6, "elbowFlexion": 12 },
        "spine": { "neckRotation": -8 }
      }
    }
  ]
}''',
  ),
];
