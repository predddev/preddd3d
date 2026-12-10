import 'dart:convert';
import 'animation_keyframe.dart';
import 'human_pose.dart';

/// Describes a timed sequence of [HumanPose]s to be played back by
/// [HumanController.playAnimation] or loaded dynamically from JSON via
/// [HumanAnimation.fromJsonString].
///
/// ## Example — a simple wave animation
/// ```dart
/// final wave = HumanAnimation(
///   name: 'wave',
///   duration: const Duration(milliseconds: 1000),
///   looping: true,
///   keyframes: [
///     AnimationKeyframe(
///       pose: HumanPose(rightArm: ArmPose(shoulderFlexion: 90, elbowFlexion: 0)),
///       time: 0.0,
///     ),
///     AnimationKeyframe(
///       pose: HumanPose(rightArm: ArmPose(shoulderFlexion: 90, elbowFlexion: 90)),
///       time: 0.5,
///     ),
///     AnimationKeyframe(
///       pose: HumanPose(rightArm: ArmPose(shoulderFlexion: 90, elbowFlexion: 0)),
///       time: 1.0,
///     ),
///   ],
/// );
/// ```
class HumanAnimation {
  /// Optional human-readable name, useful for debugging.
  final String? name;

  /// Total duration of one cycle of the animation.
  final Duration duration;

  /// Whether the animation should loop continuously.
  final bool looping;

  /// Ordered list of keyframes (sorted by [AnimationKeyframe.time]).
  final List<AnimationKeyframe> keyframes;

  HumanAnimation({
    this.name,
    required this.duration,
    this.looping = false,
    required List<AnimationKeyframe> keyframes,
  }) : keyframes = List.unmodifiable(
          (List<AnimationKeyframe>.from(keyframes))
            ..sort((a, b) => a.time.compareTo(b.time)),
        );

  /// Evaluates the interpolated [HumanPose] at [t] ∈ [0, 1].
  HumanPose evaluate(double t) {
    if (keyframes.isEmpty) return HumanPose.neutral;
    if (t <= keyframes.first.time) return keyframes.first.pose;
    if (t >= keyframes.last.time) return keyframes.last.pose;

    // Find the surrounding keyframe pair.
    for (int i = 0; i < keyframes.length - 1; i++) {
      final a = keyframes[i];
      final b = keyframes[i + 1];
      if (t >= a.time && t <= b.time) {
        final span = b.time - a.time;
        if (span == 0) return b.pose;
        final localT = (t - a.time) / span;
        final easedT = b.curve.transform(localT);
        return HumanPose.lerp(a.pose, b.pose, easedT);
      }
    }

    return keyframes.last.pose;
  }

  /// Parses a [HumanAnimation] from a JSON map.
  ///
  /// Expected schema:
  /// ```json
  /// {
  ///   "name": "Squats",
  ///   "durationMs": 1800,
  ///   "looping": true,
  ///   "keyframes": [
  ///     { "time": 0.0, "curve": "easeInOut", "pose": { ... } }
  ///   ]
  /// }
  /// ```
  factory HumanAnimation.fromJson(Map<String, dynamic> json) {
    final durationMs = (json['durationMs'] as num?)?.toInt() ??
        (json['duration'] as num?)?.toInt() ??
        1000;
    final rawKeyframes = json['keyframes'] as List<dynamic>? ?? const [];
    final parsedKeyframes = rawKeyframes
        .whereType<Map<String, dynamic>>()
        .map(AnimationKeyframe.fromJson)
        .toList();

    return HumanAnimation(
      name: json['name']?.toString(),
      duration: Duration(milliseconds: durationMs < 0 ? 0 : durationMs),
      looping: json['looping'] as bool? ?? false,
      keyframes: parsedKeyframes,
    );
  }

  /// Parses a [HumanAnimation] from a JSON string.
  factory HumanAnimation.fromJsonString(String jsonStr) {
    final decoded = jsonDecode(jsonStr);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('Expected a JSON object for HumanAnimation.');
    }
    return HumanAnimation.fromJson(decoded);
  }

  /// Serializes this animation to a JSON map.
  Map<String, dynamic> toJson() => {
        if (name != null) 'name': name,
        'durationMs': duration.inMilliseconds,
        'looping': looping,
        'keyframes': keyframes.map((k) => k.toJson()).toList(),
      };

  /// Serializes this animation to a JSON string.
  String toJsonString({bool pretty = true}) => pretty
      ? const JsonEncoder.withIndent('  ').convert(toJson())
      : jsonEncode(toJson());
}
