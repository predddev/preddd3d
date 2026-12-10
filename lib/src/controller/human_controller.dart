import 'dart:async';
import 'dart:convert';
import 'package:flutter/animation.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import '../models/human_pose.dart';
import '../models/human_animation.dart';

/// Controls [Human3DView] and [HumanModel] poses and animations programmatically
/// or from dynamic JSON payloads.
///
/// Attach a [HumanController] to a [Human3DView] or [HumanModel] widget via its
/// `controller` parameter. Then use [animateTo] for smooth pose transitions,
/// [playAnimation] for keyframe sequences, or [playJson] / [animateToJson] to
/// drive motions dynamically from JSON.
///
/// Remember to call [dispose] when the controller is no longer needed.
class HumanController implements Listenable {
  HumanPose _pose;
  HumanPose _startPose;
  HumanPose _targetPose;
  Curve _curve;
  Duration _duration;

  double _progress = 1.0; // 1.0 = idle (at target)
  bool _animating = false;
  Ticker? _ticker;

  HumanAnimation? _activeAnimation;
  double _animationTime = 0.0;
  double _playbackSpeed = 1.0;

  final List<VoidCallback> _listeners = [];

  HumanController({HumanPose initialPose = HumanPose.neutral})
      : _pose = initialPose,
        _startPose = initialPose,
        _targetPose = initialPose,
        _curve = Curves.easeInOutQuart,
        _duration = Duration.zero;

  /// The current resolved pose. Updated on every animation tick.
  HumanPose get pose => _pose;

  /// Returns true while a pose transition or animation is running.
  bool get isAnimating => _animating;

  /// The duration of the currently active transition.
  Duration get duration => _duration;

  /// The current transition progress (from 0.0 to 1.0).
  double get progress => _progress;

  /// The current normalized animation time (from 0.0 to 1.0).
  double get animationTime => _animationTime;

  /// Current playback speed multiplier for [playAnimation] (default 1.0).
  double get playbackSpeed => _playbackSpeed;

  /// The name of the active [HumanAnimation], if one is playing.
  String? get activeAnimationName => _activeAnimation?.name;

  // ── Listener management ──────────────────────────────────────────────────

  /// Adds a listener that is called whenever [pose] changes.
  @override
  void addListener(VoidCallback listener) => _listeners.add(listener);

  /// Removes a previously added listener.
  @override
  void removeListener(VoidCallback listener) => _listeners.remove(listener);

  void _notifyListeners() {
    for (final l in List<VoidCallback>.from(_listeners)) {
      l();
    }
  }

  // ── Pose transitions ─────────────────────────────────────────────────────

  /// Immediately jumps to [target] with no animation.
  void jumpTo(HumanPose target) {
    _stopTicker();
    _pose = target;
    _startPose = target;
    _targetPose = target;
    _progress = 1.0;
    _animating = false;
    _activeAnimation = null;
    _notifyListeners();
  }

  /// Smoothly transitions from the current pose to [target] over [duration].
  ///
  /// If called while already animating, the transition starts from the
  /// current interpolated position so there is no snap.
  Future<void> animateTo(
    HumanPose target, {
    Duration duration = const Duration(milliseconds: 500),
    Curve curve = Curves.easeInOutQuart,
  }) async {
    _activeAnimation = null;
    _startPose = _pose;
    _targetPose = target;
    _duration = duration;
    _curve = curve;
    _progress = 0.0;
    _animating = true;

    final completer = Completer<void>();
    _startTicker((elapsed) {
      final t = duration.inMicroseconds == 0
          ? 1.0
          : (elapsed.inMicroseconds / duration.inMicroseconds).clamp(0.0, 1.0);
      _progress = t;
      _pose = HumanPose.lerp(_startPose, _targetPose, _curve.transform(t));
      _notifyListeners();
      if (t >= 1.0) {
        _animating = false;
        _stopTicker();
        if (!completer.isCompleted) completer.complete();
      }
    });
    return completer.future;
  }

  // ── Keyframe animations ──────────────────────────────────────────────────

  /// Updates the playback speed multiplier (clamped to 0.1–4.0).
  void setPlaybackSpeed(double speed) {
    _playbackSpeed = speed.clamp(0.1, 4.0);
  }

  /// Plays a [HumanAnimation] (keyframe sequence).
  ///
  /// Returns a [Future] that completes when the animation finishes (or runs
  /// forever if [HumanAnimation.looping] is true, in which case use [stop]).
  Future<void> playAnimation(
    HumanAnimation animation, {
    double? speed,
  }) async {
    _stopTicker();
    if (speed != null) {
      _playbackSpeed = speed.clamp(0.1, 4.0);
    }

    final totalMs = animation.duration.inMilliseconds;
    if (totalMs <= 0) {
      _activeAnimation = animation;
      _animationTime = 1.0;
      _pose = animation.evaluate(1.0);
      _animating = false;
      _notifyListeners();
      return;
    }

    _activeAnimation = animation;
    _animationTime = 0.0;
    _animating = true;

    final completer = Completer<void>();
    double accumulatedMs = 0.0;
    int lastMs = 0;

    _startTicker((elapsed) {
      if (_activeAnimation == null) {
        if (!completer.isCompleted) completer.complete();
        return;
      }

      final nowMs = elapsed.inMilliseconds;
      final dtMs = (nowMs - lastMs).clamp(0, 100);
      lastMs = nowMs;
      accumulatedMs += dtMs * _playbackSpeed;

      double t = accumulatedMs / totalMs;
      if (animation.looping) {
        t = t % 1.0;
      } else {
        t = t.clamp(0.0, 1.0);
      }
      _animationTime = t;
      _pose = animation.evaluate(t);
      _notifyListeners();

      if (!animation.looping && t >= 1.0) {
        _animating = false;
        _stopTicker();
        if (!completer.isCompleted) completer.complete();
      }
    });
    return completer.future;
  }

  // ── JSON Motion & Pose Control ───────────────────────────────────────────

  /// Immediately jumps to a [HumanPose] decoded from a JSON string.
  void jumpToJson(String poseJson) {
    jumpTo(HumanPose.fromJsonString(poseJson));
  }

  /// Smoothly animates to a [HumanPose] decoded from a JSON string.
  Future<void> animateToJson(
    String poseJson, {
    Duration duration = const Duration(milliseconds: 500),
    Curve curve = Curves.easeInOutQuart,
  }) {
    return animateTo(
      HumanPose.fromJsonString(poseJson),
      duration: duration,
      curve: curve,
    );
  }

  /// Dynamically plays a motion from a JSON string.
  ///
  /// Supports either:
  /// - A [HumanAnimation] JSON object (containing `"keyframes"`), or
  /// - A single [HumanPose] JSON object (smoothly transitioned via [animateTo]).
  Future<void> playJson(
    String jsonStr, {
    double? speed,
    Duration poseTransitionDuration = const Duration(milliseconds: 500),
  }) {
    final decoded = jsonDecode(jsonStr);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('Expected a JSON object for motion control.');
    }
    return playJsonMap(
      decoded,
      speed: speed,
      poseTransitionDuration: poseTransitionDuration,
    );
  }

  /// Dynamically plays a motion from an already-decoded JSON map.
  Future<void> playJsonMap(
    Map<String, dynamic> json, {
    double? speed,
    Duration poseTransitionDuration = const Duration(milliseconds: 500),
  }) {
    if (json.containsKey('keyframes')) {
      return playAnimation(HumanAnimation.fromJson(json), speed: speed);
    }
    return animateTo(
      HumanPose.fromMap(json),
      duration: poseTransitionDuration,
    );
  }

  /// Stops any running animation and stays at the current pose.
  void stop() {
    _stopTicker();
    _animating = false;
    _activeAnimation = null;
  }

  // ── Ticker management ────────────────────────────────────────────────────

  void _startTicker(void Function(Duration elapsed) onTick) {
    _stopTicker();
    final start = DateTime.now();
    _ticker = Ticker((elapsed) {
      onTick(DateTime.now().difference(start));
    });
    _ticker!.start();
  }

  void _stopTicker() {
    _ticker?.stop();
    _ticker?.dispose();
    _ticker = null;
  }

  /// Releases all resources. Call this in [State.dispose].
  void dispose() {
    _stopTicker();
    _listeners.clear();
  }
}
