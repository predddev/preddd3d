import 'package:flutter/widgets.dart';
import '../controller/human_controller.dart';
import '../models/rig_profile.dart';
import 'human_model_widget.dart';

/// Embeddable 3D Humanoid Rig viewport driven by [HumanController].
///
/// On Flutter Web, renders the interactive 360° WebGL character (`.glb`) via
/// Three.js. On mobile and desktop platforms where WebGL is unavailable,
/// automatically renders [fallbackBuilder] or the pure-Flutter [HumanModel].
class Human3DView extends StatelessWidget {
  /// Drives pose updates and JSON/keyframe animations on the 3D character.
  final HumanController controller;

  /// Asset path or URL to a rigged humanoid `.glb` model.
  final String? modelPath;

  /// Optional programmatic rig calibration profile overriding `*_rig.json`.
  final HumanRigProfile? rigProfile;

  /// Enables continuous 360° turntable camera orbit.
  final bool autoRotate;

  /// Background color behind the 3D character.
  final Color backgroundColor;

  /// Called once the 3D renderer has mounted and initialized.
  final VoidCallback? onReady;

  /// Optional custom widget builder when running on non-Web platforms.
  final WidgetBuilder? fallbackBuilder;

  const Human3DView({
    super.key,
    required this.controller,
    this.modelPath,
    this.rigProfile,
    this.autoRotate = false,
    this.backgroundColor = const Color(0xFF0D1117),
    this.onReady,
    this.fallbackBuilder,
  });

  /// Resets the 3D camera orbit to its default framing.
  static void resetCamera() {}

  @override
  Widget build(BuildContext context) {
    if (fallbackBuilder != null) {
      return fallbackBuilder!(context);
    }
    return HumanModel(
      controller: controller,
      backgroundColor: backgroundColor,
    );
  }
}
