import 'hand_pose.dart';

/// Describes the pose of one arm (shoulder → elbow → wrist → hand).
///
/// All angles are in **degrees**. Zero is the anatomical neutral position
/// (arm hanging straight down by the side).
class ArmPose {
  /// Shoulder flexion/extension (forward/backward raise).
  /// Range: –60° (extension/behind body) to 180° (fully raised forward).
  final double shoulderFlexion;

  /// Shoulder abduction (sideways raise).
  /// Range: 0° (neutral) to 180° (fully raised to the side).
  final double shoulderAbduction;

  /// Internal/external rotation of the shoulder.
  /// Range: –90° (external) to 70° (internal).
  final double shoulderRotation;

  /// Elbow flexion. Zero is fully extended, 145° is fully flexed.
  final double elbowFlexion;

  /// Forearm pronation/supination.
  /// Positive = pronation (palm facing down), Negative = supination (palm facing up).
  /// Range: –90° to 90°.
  final double forearmRotation;

  /// Hand pose (wrist + fingers).
  final HandPose hand;

  const ArmPose({
    this.shoulderFlexion = 0,
    this.shoulderAbduction = 0,
    this.shoulderRotation = 0,
    this.elbowFlexion = 0,
    this.forearmRotation = 0,
    this.hand = const HandPose(),
  });

  /// Linearly interpolates between two [ArmPose]s.
  static ArmPose lerp(ArmPose a, ArmPose b, double t) {
    return ArmPose(
      shoulderFlexion:
          a.shoulderFlexion + (b.shoulderFlexion - a.shoulderFlexion) * t,
      shoulderAbduction:
          a.shoulderAbduction + (b.shoulderAbduction - a.shoulderAbduction) * t,
      shoulderRotation:
          a.shoulderRotation + (b.shoulderRotation - a.shoulderRotation) * t,
      elbowFlexion: a.elbowFlexion + (b.elbowFlexion - a.elbowFlexion) * t,
      forearmRotation:
          a.forearmRotation + (b.forearmRotation - a.forearmRotation) * t,
      hand: HandPose.lerp(a.hand, b.hand, t),
    );
  }

  /// Returns a copy with overridden fields.
  ArmPose copyWith({
    double? shoulderFlexion,
    double? shoulderAbduction,
    double? shoulderRotation,
    double? elbowFlexion,
    double? forearmRotation,
    HandPose? hand,
  }) {
    return ArmPose(
      shoulderFlexion: shoulderFlexion ?? this.shoulderFlexion,
      shoulderAbduction: shoulderAbduction ?? this.shoulderAbduction,
      shoulderRotation: shoulderRotation ?? this.shoulderRotation,
      elbowFlexion: elbowFlexion ?? this.elbowFlexion,
      forearmRotation: forearmRotation ?? this.forearmRotation,
      hand: hand ?? this.hand,
    );
  }

  Map<String, dynamic> toMap() => {
        'shoulderFlexion': shoulderFlexion,
        'shoulderAbduction': shoulderAbduction,
        'shoulderRotation': shoulderRotation,
        'elbowFlexion': elbowFlexion,
        'forearmRotation': forearmRotation,
        'hand': hand.toMap(),
      };

  factory ArmPose.fromMap(Map<String, dynamic> map) => ArmPose(
        shoulderFlexion: (map['shoulderFlexion'] as num?)?.toDouble() ?? 0.0,
        shoulderAbduction: (map['shoulderAbduction'] as num?)?.toDouble() ?? 0.0,
        shoulderRotation: (map['shoulderRotation'] as num?)?.toDouble() ?? 0.0,
        elbowFlexion: (map['elbowFlexion'] as num?)?.toDouble() ?? 0.0,
        forearmRotation: (map['forearmRotation'] as num?)?.toDouble() ?? 0.0,
        hand: map['hand'] is Map<String, dynamic>
            ? HandPose.fromMap(map['hand'] as Map<String, dynamic>)
            : const HandPose(),
      );

  @override
  bool operator ==(Object other) =>
      other is ArmPose &&
      other.shoulderFlexion == shoulderFlexion &&
      other.shoulderAbduction == shoulderAbduction &&
      other.shoulderRotation == shoulderRotation &&
      other.elbowFlexion == elbowFlexion &&
      other.forearmRotation == forearmRotation &&
      other.hand == hand;

  @override
  int get hashCode => Object.hash(
        shoulderFlexion,
        shoulderAbduction,
        shoulderRotation,
        elbowFlexion,
        forearmRotation,
        hand,
      );

  @override
  String toString() =>
      'ArmPose(shoulderFlexion: $shoulderFlexion°, elbowFlexion: $elbowFlexion°)';
}
