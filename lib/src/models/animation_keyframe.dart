import 'package:flutter/animation.dart';
import 'human_pose.dart';

/// A single pose snapshot at a specific time in a [HumanAnimation].
class AnimationKeyframe {
  /// The pose at this keyframe.
  final HumanPose pose;

  /// Position in the animation timeline, from 0.0 (start) to 1.0 (end).
  final double time;

  /// Easing curve applied for the transition *into* this keyframe.
  /// Defaults to [Curves.easeInOut].
  final Curve curve;

  const AnimationKeyframe({
    required this.pose,
    required this.time,
    this.curve = Curves.easeInOut,
  });

  /// Parses a keyframe from JSON.
  factory AnimationKeyframe.fromJson(Map<String, dynamic> json) {
    final poseMap = json['pose'];
    return AnimationKeyframe(
      time: ((json['time'] as num?)?.toDouble() ?? 0.0).clamp(0.0, 1.0),
      pose: poseMap is Map<String, dynamic>
          ? HumanPose.fromMap(poseMap)
          : const HumanPose(),
      curve: parseCurve(json['curve']?.toString()),
    );
  }

  /// Serializes this keyframe to JSON.
  Map<String, dynamic> toJson() => {
        'time': time,
        'curve': curveName(curve),
        'pose': pose.toMap(),
      };

  /// Parses a [Curve] from a string name (e.g. `'easeInOut'`, `'linear'`).
  static Curve parseCurve(String? name) {
    switch (name) {
      case 'linear':
        return Curves.linear;
      case 'easeIn':
        return Curves.easeIn;
      case 'easeOut':
        return Curves.easeOut;
      case 'easeInOutCubic':
        return Curves.easeInOutCubic;
      case 'easeInOutQuart':
        return Curves.easeInOutQuart;
      case 'decelerate':
        return Curves.decelerate;
      case 'fastOutSlowIn':
        return Curves.fastOutSlowIn;
      case 'bounceOut':
        return Curves.bounceOut;
      case 'easeInOut':
      default:
        return Curves.easeInOut;
    }
  }

  /// Returns a canonical string name for [curve].
  static String curveName(Curve curve) {
    if (curve == Curves.linear) return 'linear';
    if (curve == Curves.easeIn) return 'easeIn';
    if (curve == Curves.easeOut) return 'easeOut';
    if (curve == Curves.easeInOutCubic) return 'easeInOutCubic';
    if (curve == Curves.easeInOutQuart) return 'easeInOutQuart';
    if (curve == Curves.decelerate) return 'decelerate';
    if (curve == Curves.fastOutSlowIn) return 'fastOutSlowIn';
    if (curve == Curves.bounceOut) return 'bounceOut';
    return 'easeInOut';
  }

  @override
  String toString() => 'AnimationKeyframe(time: $time)';
}
