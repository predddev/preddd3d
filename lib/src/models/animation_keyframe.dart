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

  @override
  String toString() => 'AnimationKeyframe(time: $time)';
}
