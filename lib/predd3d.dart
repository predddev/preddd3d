// GENERATED — do not edit by hand.
// This file re-exports the full public surface of the predd3d package.

/// Human Pose 3D — Flutter package for procedural 3D human animation.
///
/// ## Quick start
/// ```dart
/// HumanModel(
///   pose: HumanPose(
///     leftArm: ArmPose(shoulderFlexion: 20, elbowFlexion: 90),
///     rightArm: ArmPose(shoulderFlexion: 20, elbowFlexion: 90),
///   ),
/// )
/// ```
library;

// ── Models ──────────────────────────────────────────────────────────────────
export 'src/models/human_pose.dart';
export 'src/models/arm_pose.dart';
export 'src/models/leg_pose.dart';
export 'src/models/hand_pose.dart';
export 'src/models/finger_pose.dart';
export 'src/models/spine_pose.dart';
export 'src/models/joint_limits.dart';
export 'src/models/human_animation.dart';
export 'src/models/animation_keyframe.dart';
export 'src/models/rig_profile.dart';

// ── Controller ──────────────────────────────────────────────────────────────
export 'src/controller/human_controller.dart';

// ── Rendering & Painters ────────────────────────────────────────────────────
export 'src/rendering/skeleton_painter.dart';
export 'src/rendering/humanoid_mesh_painter.dart';
export 'src/rendering/skeleton_resolver.dart' show SkeletonBone, BoneType, SkeletonPoint;

// ── Widget ──────────────────────────────────────────────────────────────────
export 'src/widgets/human_model_widget.dart';
export 'src/widgets/human_3d_view.dart';
