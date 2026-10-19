import 'package:flutter/material.dart';
import '../models/human_pose.dart';
import '../controller/human_controller.dart';
import '../rendering/skeleton_painter.dart';
import '../rendering/humanoid_mesh_painter.dart';

export '../rendering/humanoid_mesh_painter.dart' show DressStyle, RenderMode;

/// The primary Flutter widget of the **predd3d** package.
///
/// Displays a procedural 3D-like human character that mirrors a [HumanPose].
/// The character can be driven statically via [pose] or dynamically via a
/// [HumanController] for smooth animations.
///
/// ## Static pose example
/// ```dart
/// HumanModel(
///   pose: HumanPose(
///     leftArm: ArmPose(shoulderFlexion: 45, elbowFlexion: 90),
///   ),
/// )
/// ```
///
/// ## Animated example
/// ```dart
/// HumanModel(
///   controller: myController,
///   primaryColor: Colors.cyan,
/// )
/// ```
class HumanModel extends StatefulWidget {
  /// Static pose to display. Ignored if [controller] is supplied.
  final HumanPose? pose;

  /// Optional controller for animated pose changes.
  final HumanController? controller;

  /// Background colour of the canvas. Defaults to transparent.
  final Color backgroundColor;

  /// Primary skeleton line colour. Defaults to [Colors.lightBlue].
  final Color primaryColor;

  /// Joint dot colour. Defaults to white.
  final Color jointColor;

  /// Stroke width multiplier (default 1.0).
  final double strokeScale;

  /// Whether to render joint dots.
  final bool showJoints;

  /// Whether to render a body silhouette behind the skeleton.
  final bool showSilhouette;

  /// Rendering mode: [RenderMode.dressed] (default 3D humanoid in dress),
  /// [RenderMode.skeleton] (pure wireframe), or [RenderMode.dressedWithSkeleton].
  final RenderMode renderMode;

  /// Style of dress to render when [renderMode] is dressed or dressedWithSkeleton.
  final DressStyle dressStyle;

  /// Primary colour for the dress / clothing garment.
  final Color dressColor;

  /// Accent colour for dress trim, waistband, and details.
  final Color dressAccentColor;

  /// Skin tone colour for humanoid body parts.
  final Color skinColor;

  /// Hair colour for the stylized head.
  final Color hairColor;

  /// Aspect ratio of the widget (width / height). Defaults to 0.55 (portrait).
  final double aspectRatio;

  const HumanModel({
    super.key,
    this.pose,
    this.controller,
    this.backgroundColor = Colors.transparent,
    this.primaryColor = const Color(0xFF4FC3F7),
    this.jointColor = Colors.white,
    this.strokeScale = 1.0,
    this.showJoints = true,
    this.showSilhouette = true,
    this.renderMode = RenderMode.dressed,
    this.dressStyle = DressStyle.aLineDress,
    this.dressColor = const Color(0xFFE91E63),
    this.dressAccentColor = const Color(0xFFFF80AB),
    this.skinColor = const Color(0xFFF7D2BA),
    this.hairColor = const Color(0xFF2C1E1A),
    this.aspectRatio = 0.55,
  }) : assert(
          pose != null || controller != null,
          'Provide either a pose or a controller.',
        );

  @override
  State<HumanModel> createState() => _HumanModelState();
}

class _HumanModelState extends State<HumanModel> {
  HumanController? _internalController;
  HumanController get _ctrl =>
      widget.controller ?? _internalController!;

  @override
  void initState() {
    super.initState();
    if (widget.controller == null) {
      _internalController = HumanController(
        initialPose: widget.pose ?? HumanPose.neutral,
      );
    }
    _ctrl.addListener(_onPoseChanged);
  }

  @override
  void didUpdateWidget(HumanModel old) {
    super.didUpdateWidget(old);

    // Handle controller swap.
    if (old.controller != widget.controller) {
      old.controller?.removeListener(_onPoseChanged);
      _internalController?.dispose();
      _internalController = null;
      if (widget.controller == null) {
        _internalController = HumanController(
          initialPose: widget.pose ?? HumanPose.neutral,
        );
      }
      _ctrl.addListener(_onPoseChanged);
    }

    // If no controller, sync static pose updates.
    if (widget.controller == null && widget.pose != null) {
      _internalController!.jumpTo(widget.pose!);
    }
  }

  void _onPoseChanged() => setState(() {});

  @override
  void dispose() {
    _ctrl.removeListener(_onPoseChanged);
    _internalController?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AspectRatio(
      aspectRatio: widget.aspectRatio,
      child: CustomPaint(
        painter: _HumanModelPainter(
          pose: _ctrl.pose,
          backgroundColor: widget.backgroundColor,
          renderMode: widget.renderMode,
          humanoidMeshPainter: HumanoidMeshPainter(
            dressStyle: widget.dressStyle,
            dressColor: widget.dressColor,
            dressAccentColor: widget.dressAccentColor,
            skinColor: widget.skinColor,
            hairColor: widget.hairColor,
          ),
          skeletonPainter: SkeletonPainter(
            primaryColor: widget.primaryColor,
            jointColor: widget.jointColor,
            strokeScale: widget.strokeScale,
            showJoints: widget.showJoints,
            showSilhouette: widget.showSilhouette,
            silhouetteColor: widget.primaryColor.withValues(alpha: 0.12),
          ),
        ),
      ),
    );
  }
}

// ── Internal CustomPainter ──────────────────────────────────────────────────

class _HumanModelPainter extends CustomPainter {
  final HumanPose pose;
  final Color backgroundColor;
  final RenderMode renderMode;
  final HumanoidMeshPainter humanoidMeshPainter;
  final SkeletonPainter skeletonPainter;

  const _HumanModelPainter({
    required this.pose,
    required this.backgroundColor,
    required this.renderMode,
    required this.humanoidMeshPainter,
    required this.skeletonPainter,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (backgroundColor != Colors.transparent) {
      canvas.drawRect(
        Rect.fromLTWH(0, 0, size.width, size.height),
        Paint()..color = backgroundColor,
      );
    }

    if (renderMode == RenderMode.dressed ||
        renderMode == RenderMode.dressedWithSkeleton) {
      humanoidMeshPainter.paint(canvas, size, pose);
    }

    if (renderMode == RenderMode.skeleton ||
        renderMode == RenderMode.dressedWithSkeleton) {
      skeletonPainter.paint(canvas, size, pose);
    }
  }

  @override
  bool shouldRepaint(_HumanModelPainter old) =>
      old.pose != pose ||
      old.backgroundColor != backgroundColor ||
      old.renderMode != renderMode ||
      old.humanoidMeshPainter.dressColor != humanoidMeshPainter.dressColor ||
      old.humanoidMeshPainter.dressStyle != humanoidMeshPainter.dressStyle ||
      old.skeletonPainter.primaryColor != skeletonPainter.primaryColor;
}
