import 'dart:convert';
import 'arm_pose.dart';
import 'leg_pose.dart';
import 'spine_pose.dart';

export 'arm_pose.dart';
export 'leg_pose.dart';
export 'spine_pose.dart';
export 'hand_pose.dart';
export 'finger_pose.dart';

/// Describes the full-body pose of the 3D human character.
///
/// All angles are in **degrees**. Omitted parts remain at their default
/// (anatomical neutral) position.
///
/// ## Example
/// ```dart
/// HumanModel(
///   pose: HumanPose(
///     leftArm: ArmPose(shoulderFlexion: 20, elbowFlexion: 90),
///     rightArm: ArmPose(shoulderFlexion: 20, elbowFlexion: 90),
///   ),
/// )
/// ```
class HumanPose {
  /// Left arm pose.
  final ArmPose leftArm;

  /// Right arm pose.
  final ArmPose rightArm;

  /// Left leg pose.
  final LegPose leftLeg;

  /// Right leg pose.
  final LegPose rightLeg;

  /// Spine and neck pose.
  final SpinePose spine;

  const HumanPose({
    this.leftArm = const ArmPose(),
    this.rightArm = const ArmPose(),
    this.leftLeg = const LegPose(),
    this.rightLeg = const LegPose(),
    this.spine = const SpinePose(),
  });

  /// The anatomical neutral pose — all joints at zero.
  static const HumanPose neutral = HumanPose();

  /// Linearly interpolates between two [HumanPose]s.
  static HumanPose lerp(HumanPose a, HumanPose b, double t) {
    return HumanPose(
      leftArm: ArmPose.lerp(a.leftArm, b.leftArm, t),
      rightArm: ArmPose.lerp(a.rightArm, b.rightArm, t),
      leftLeg: LegPose.lerp(a.leftLeg, b.leftLeg, t),
      rightLeg: LegPose.lerp(a.rightLeg, b.rightLeg, t),
      spine: SpinePose.lerp(a.spine, b.spine, t),
    );
  }

  /// Returns a copy with overridden fields.
  HumanPose copyWith({
    ArmPose? leftArm,
    ArmPose? rightArm,
    LegPose? leftLeg,
    LegPose? rightLeg,
    SpinePose? spine,
  }) {
    return HumanPose(
      leftArm: leftArm ?? this.leftArm,
      rightArm: rightArm ?? this.rightArm,
      leftLeg: leftLeg ?? this.leftLeg,
      rightLeg: rightLeg ?? this.rightLeg,
      spine: spine ?? this.spine,
    );
  }

  Map<String, dynamic> toMap() => {
        'leftArm': leftArm.toMap(),
        'rightArm': rightArm.toMap(),
        'leftLeg': leftLeg.toMap(),
        'rightLeg': rightLeg.toMap(),
        'spine': spine.toMap(),
      };

  /// Alias for [toMap].
  Map<String, dynamic> toJson() => toMap();

  /// Serializes this pose to a JSON string.
  String toJsonString({bool pretty = true}) => pretty
      ? const JsonEncoder.withIndent('  ').convert(toMap())
      : jsonEncode(toMap());

  factory HumanPose.fromMap(Map<String, dynamic> map) => HumanPose(
        leftArm: map['leftArm'] is Map<String, dynamic>
            ? ArmPose.fromMap(map['leftArm'] as Map<String, dynamic>)
            : const ArmPose(),
        rightArm: map['rightArm'] is Map<String, dynamic>
            ? ArmPose.fromMap(map['rightArm'] as Map<String, dynamic>)
            : const ArmPose(),
        leftLeg: map['leftLeg'] is Map<String, dynamic>
            ? LegPose.fromMap(map['leftLeg'] as Map<String, dynamic>)
            : const LegPose(),
        rightLeg: map['rightLeg'] is Map<String, dynamic>
            ? LegPose.fromMap(map['rightLeg'] as Map<String, dynamic>)
            : const LegPose(),
        spine: map['spine'] is Map<String, dynamic>
            ? SpinePose.fromMap(map['spine'] as Map<String, dynamic>)
            : const SpinePose(),
      );

  /// Parses a [HumanPose] from a JSON map.
  factory HumanPose.fromJson(Map<String, dynamic> json) => HumanPose.fromMap(json);

  /// Parses a [HumanPose] from a JSON string.
  factory HumanPose.fromJsonString(String jsonStr) {
    final decoded = jsonDecode(jsonStr);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('Expected a JSON object for HumanPose.');
    }
    return HumanPose.fromMap(decoded);
  }

  @override
  bool operator ==(Object other) =>
      other is HumanPose &&
      other.leftArm == leftArm &&
      other.rightArm == rightArm &&
      other.leftLeg == leftLeg &&
      other.rightLeg == rightLeg &&
      other.spine == spine;

  @override
  int get hashCode =>
      Object.hash(leftArm, rightArm, leftLeg, rightLeg, spine);
}
