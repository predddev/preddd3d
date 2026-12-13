import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_scene/scene.dart';
import 'package:vector_math/vector_math.dart' as vm;

import '../controller/human_controller.dart';
import '../models/rig_profile.dart';
import 'human_model_widget.dart';
import 'native_human_rig.dart';

/// Embeddable 3D Humanoid Rig viewport driven by [HumanController].
///
/// Renders the same rigged `.glb` humanoid with the same scene
/// configuration on every platform:
///
/// * **Web** uses the bundled Three.js WebGL renderer
///   (see `human_3d_view_web.dart`).
/// * **iOS / Android / desktop** render natively with Flutter GPU /
///   Flutter Scene (Impeller) — no WebView. The same model, camera
///   (40° FOV at the web renderer's default framing), lighting, floor
///   grid + shadow catcher, orbit/pinch/scroll/right-drag controls,
///   auto-calibration, `*_rig.json` handling and foot grounding are
///   applied by [NativeHumanRig], the Dart port of
///   `assets/js/human_3d_renderer.js`.
///
/// Native rendering requires Flutter GPU to be enabled in the host app
/// (Flutter ≥ 3.47; see README). If the GPU scene cannot be created, or
/// `modelPath` is null, rendering falls back to [fallbackBuilder] when
/// supplied, otherwise the pure-Flutter [HumanModel] — the same fallback
/// precedence as web, where [fallbackBuilder] is ignored while the real
/// 3D renderer is running.
class Human3DView extends StatefulWidget {
  /// Drives pose updates and JSON/keyframe animations on the 3D character.
  final HumanController controller;

  /// Asset path, absolute/`file://` path, or URL to a rigged humanoid `.glb`.
  final String? modelPath;

  /// Optional programmatic rig calibration profile overriding `*_rig.json`.
  final HumanRigProfile? rigProfile;

  /// Enables continuous 360° turntable camera orbit.
  final bool autoRotate;

  /// Background color behind the 3D character.
  final Color backgroundColor;

  /// Called once the 3D renderer has mounted and initialized.
  final VoidCallback? onReady;

  /// Optional custom widget shown only if native GPU rendering cannot run.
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

  static void Function()? _activeResetCamera;

  /// Resets the 3D camera orbit to its default framing.
  ///
  /// Forwards to the most recently mounted [Human3DView], mirroring the
  /// single-canvas web behaviour.
  static void resetCamera() => _activeResetCamera?.call();

  @override
  State<Human3DView> createState() => _Human3DViewState();
}

// Camera defaults mirrored from human_3d_renderer.js (DEFAULT_CAM_POS /
// DEFAULT_CAM_TARGET, fov 40, near 0.1 far 50, distance clamp 0.8–6.5,
// maxPolarAngle π/2 + 0.15). Engine space is z-flipped vs glTF, so the
// web camera at glTF (0, 1.35, 3.45) becomes (0, 1.35, -3.45) here.
const double _defaultFovDeg = 40;
const double _defaultDistance = 3.463;
const double _defaultElevation = 0.0867; // rad above horizon
const double _minDistance = 0.8;
const double _maxDistance = 6.5;
const double _minElevation = -0.15;
const double _maxElevation = 1.55;
const double _autoRotateSpeed = 0.20944; // rad/s (JS autoRotateSpeed 2.0)

class _Human3DViewState extends State<Human3DView> {
  Scene? _scene;
  NativeHumanRig? _rig;
  bool _loading = false;
  bool _failed = false;
  int _loadToken = 0;
  void Function()? _resetHandler;

  // Orbit camera state (goal = input target, current = damped value).
  double _azimuth = 0;
  double _azimuthGoal = 0;
  double _elevation = _defaultElevation;
  double _elevationGoal = _defaultElevation;
  double _distance = _defaultDistance;
  double _distanceGoal = _defaultDistance;
  final vm.Vector3 _target = vm.Vector3(0, 1.05, 0);
  final vm.Vector3 _targetGoal = vm.Vector3(0, 1.05, 0);
  final PerspectiveCamera _camera = PerspectiveCamera(
    fovRadiansY: _defaultFovDeg * math.pi / 180,
    position: vm.Vector3(0, 1.35, -3.45),
    target: vm.Vector3(0, 1.05, 0),
    fovNear: 0.1,
    fovFar: 50,
  );
  Size _viewportSize = const Size(1, 1);
  double _lastScale = 1;
  int? _secondaryPointer;

  static bool get _inTestEnvironment =>
      Platform.environment['FLUTTER_TEST'] == 'true';

  bool get _supported => !_inTestEnvironment;

  @override
  void initState() {
    super.initState();
    _resetHandler = _resetCamera;
    Human3DView._activeResetCamera = _resetHandler;
    widget.controller.addListener(_onPoseChanged);
    if (widget.modelPath != null && _supported) {
      unawaited(_loadModel(widget.modelPath!));
    }
  }

  // ── Model loading ─────────────────────────────────────────────────────────

  bool _isNetworkUrl(String path) =>
      path.startsWith('http://') || path.startsWith('https://');

  bool _isFilePath(String path) =>
      path.startsWith('file://') ||
      path.startsWith('/') ||
      RegExp(r'^[a-zA-Z]:[\\/]').hasMatch(path);

  Future<Uint8List> _loadModelBytes(String path) async {
    if (_isNetworkUrl(path)) {
      return _fetchBytes(Uri.parse(path));
    }
    if (_isFilePath(path)) {
      final filePath = path.startsWith('file://')
          ? Uri.parse(path).toFilePath()
          : path;
      return File(filePath).readAsBytes();
    }
    final data = await rootBundle.load(path);
    return data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
  }

  Future<Uint8List> _fetchBytes(Uri uri) async {
    final client = HttpClient();
    try {
      final request = await client.getUrl(uri);
      final response = await request.close();
      if (response.statusCode != HttpStatus.ok) {
        throw HttpException(
          'Failed to load $uri (HTTP ${response.statusCode})',
          uri: uri,
        );
      }
      return await response
          .fold<BytesBuilder>(
            BytesBuilder(copy: false),
            (builder, data) => builder..add(data),
          )
          .then((builder) => builder.takeBytes());
    } finally {
      client.close(force: true);
    }
  }

  Future<HumanRigProfile?> _tryLoadRigProfile(String path) async {
    final rigPath = path.replaceFirst(
      RegExp(r'\.glb$', caseSensitive: false),
      '_rig.json',
    );
    try {
      final String text;
      if (_isNetworkUrl(rigPath)) {
        text = utf8.decode(await _fetchBytes(Uri.parse(rigPath)));
      } else if (_isFilePath(rigPath)) {
        final filePath = rigPath.startsWith('file://')
            ? Uri.parse(rigPath).toFilePath()
            : rigPath;
        final file = File(filePath);
        if (!await file.exists()) return null;
        text = await file.readAsString();
      } else {
        text = await rootBundle.loadString(rigPath);
      }
      return HumanRigProfile.fromJsonString(text);
    } catch (_) {
      return null; // No companion rig: auto-calibration is used (as on web).
    }
  }

  Future<void> _loadModel(String path) async {
    final token = ++_loadToken;
    if (mounted) {
      setState(() => _loading = true);
    }
    try {
      // Let the loading indicator paint before the (synchronous) parse.
      await Future<void>.delayed(const Duration(milliseconds: 30));
      // Flutter Scene requires its base shader bundle before any
      // geometry/material is constructed, and its physical-material
      // bundle before importing PBR/skinned content. Awaiting preload
      // here also surfaces a disabled Flutter GPU as an error instead
      // of a blank view.
      await Scene.initializeStaticResources();
      if (!mounted || token != _loadToken) return;
      final scene = _scene ??= _createScene();
      await Scene.preload();
      if (!mounted || token != _loadToken) return;
      final bytes = await _loadModelBytes(path);
      final fileProfile = await _tryLoadRigProfile(path);
      final rig = await NativeHumanRig.load(
        bytes,
        fileProfile: fileProfile,
        programmaticProfile: widget.rigProfile,
      );
      if (!mounted || token != _loadToken) return;
      final oldRig = _rig;
      if (oldRig != null && identical(oldRig.holder.parent, scene.root)) {
        scene.root.remove(oldRig.holder);
      }
      scene.root.add(rig.holder);
      _rig = rig;
      rig.applyPose(widget.controller.pose);
      if (mounted) {
        setState(() {
          _loading = false;
          _failed = false;
        });
      }
      widget.onReady?.call();
    } catch (e) {
      debugPrint('[predd3d] Human3DView native load failed for $path: $e');
      if (!mounted || token != _loadToken) return;
      // A failed switch keeps the previous model (as on web); a failed
      // first load falls back.
      setState(() {
        _loading = false;
        if (_rig == null) _failed = true;
      });
    }
  }

  // ── Scene setup: lighting, floor shadow catcher, grid (mirrors JS) ───────

  static vm.Vector3 _linearColor(int hex) {
    double channel(int shift) =>
        math.pow(((hex >> shift) & 0xFF) / 255, 2.2).toDouble();
    return vm.Vector3(channel(16), channel(8), channel(0));
  }

  vm.Vector3 _displayColor(int hex) => vm.Vector3(
    ((hex >> 16) & 0xFF) / 255,
    ((hex >> 8) & 0xFF) / 255,
    (hex & 0xFF) / 255,
  );

  Scene _createScene() {
    final scene = Scene();
    scene.exposure = 1.1;
    scene.toneMapping = ToneMappingMode.aces;
    scene.environmentIntensity = 0.85;

    // Key light (JS DirectionalLight 0xffffff @1.8 from glTF (2,4,3),
    // shadows on; engine direction is the z-mirror of travel direction).
    scene.directionalLight = DirectionalLight(
      direction: vm.Vector3(-2, -4, 3),
      color: vm.Vector3.all(1),
      intensity: 2.2,
      castsShadow: true,
      shadowMapResolution: 1024,
      shadowSoftness: 0.08,
      shadowCascadeCount: 1,
      shadowMaxDistance: 12,
    );

    // Fill + rim lights (no shadows), aimed along their travel direction.
    Node aimedLight(vm.Vector3 direction, int hex, double intensity) {
      final node = Node();
      node.addComponent(
        DirectionalLightComponent.aimed(
          DirectionalLight(
            color: _linearColor(hex),
            intensity: intensity,
            castsShadow: false,
          ),
          direction,
        ),
      );
      return node;
    }

    scene.root.add(aimedLight(vm.Vector3(2, -2, 2), 0x90CAF9, 0.9));
    scene.root.add(aimedLight(vm.Vector3(0, -3, -3), 0xFF80AB, 1.0));

    // Floor: invisible shadow catcher (JS ShadowMaterial plane, 10×10).
    final floorMesh = Mesh(
      PlaneGeometry(width: 10, depth: 10),
      ShadowCatcherMaterial(shadowIntensity: 0.5),
    )..primitives.first.castsShadow = false;
    scene.root.add(Node(mesh: floorMesh));

    // Grid floor (JS GridHelper(4, 16, 0xe91e63, 0x21262d) at y=0.001).
    scene.root.add(_gridNode(y: 0.001));
    return scene;
  }

  Node _gridNode({required double y}) {
    const size = 4.0;
    const divisions = 16;
    final regular = <double>[];
    final center = <double>[];
    final half = size / 2;
    final step = size / divisions;
    for (var i = 0; i <= divisions; i++) {
      final v = -half + i * step;
      final bucket = v == 0 ? center : regular;
      bucket.addAll([-half, 0, v, half, 0, v]); // line along Z at x=v
      bucket.addAll([v, 0, -half, v, 0, half]); // line along X at z=v
    }

    Node lines(List<double> positions, int hex) {
      final data = LineSegmentData(positions: Float32List.fromList(positions));
      final geo = LineSegmentsGeometry(data, width: 0.0025);
      final mat = UnlitMaterial()
        ..displayReferred = true
        ..vertexColorWeight = 0
        ..baseColorFactor = vm.Vector4(
          _displayColor(hex).x,
          _displayColor(hex).y,
          _displayColor(hex).z,
          1,
        );
      final mesh = Mesh(geo, mat)..primitives.first.castsShadow = false;
      return Node(
        mesh: mesh,
        localTransform: vm.Matrix4.translation(vm.Vector3(0, y, 0)),
      );
    }

    final group = Node();
    group.add(lines(Float32List.fromList(regular).toList(), 0x21262D));
    group.add(lines(Float32List.fromList(center).toList(), 0xE91E63));
    return group;
  }

  // ── Pose / camera forwarding ──────────────────────────────────────────────

  void _onPoseChanged() {
    _rig?.applyPose(widget.controller.pose);
  }

  void _resetCamera() {
    _azimuth = _azimuthGoal = 0;
    _elevation = _elevationGoal = _defaultElevation;
    _distance = _distanceGoal = _defaultDistance;
    _target.setValues(0, 1.05, 0);
    _targetGoal.setValues(0, 1.05, 0);
    _applyCamera();
  }

  vm.Vector3 _eyeFor(
    double azimuth,
    double elevation,
    double distance,
    vm.Vector3 target,
  ) {
    final horizontal = math.cos(elevation) * distance;
    return target +
        vm.Vector3(
          -math.sin(azimuth) * horizontal,
          math.sin(elevation) * distance,
          -math.cos(azimuth) * horizontal,
        );
  }

  void _applyCamera() {
    _camera.position.setFrom(_eyeFor(_azimuth, _elevation, _distance, _target));
    _camera.target.setFrom(_target);
  }

  void _onTick(Duration elapsed, double deltaSeconds) {
    final dt = deltaSeconds.clamp(0.0, 0.1);
    if (widget.autoRotate) {
      _azimuthGoal += dt * _autoRotateSpeed;
    }
    final f = dt <= 0 ? 0.0 : 1 - math.exp(-dt / 0.055);
    _azimuth += (_azimuthGoal - _azimuth) * f;
    _elevation += (_elevationGoal - _elevation) * f;
    _distance += (_distanceGoal - _distance) * f;
    _target.setFrom(_target + (_targetGoal - _target) * f);
    _applyCamera();
  }

  void _orbitBy(Offset delta) {
    final k = 2 * math.pi / math.max(_viewportSize.height, 1);
    _azimuthGoal -= delta.dx * k;
    _elevationGoal = (_elevationGoal - delta.dy * k).clamp(
      _minElevation,
      _maxElevation,
    );
  }

  void _panBy(Offset delta) {
    final eye = _eyeFor(
      _azimuthGoal,
      _elevationGoal,
      _distanceGoal,
      _targetGoal,
    );
    final forward = (_targetGoal - eye).normalized();
    var right = vm.Vector3(0, 1, 0).cross(forward);
    if (right.length2 < 1e-8) return;
    right.normalize();
    final up = forward.cross(right).normalized();
    final fraction = Offset(
      delta.dx / math.max(_viewportSize.height, 1),
      delta.dy / math.max(_viewportSize.height, 1),
    );
    final shift = (right * -fraction.dx + up * fraction.dy) * _distanceGoal;
    _targetGoal.setFrom(_targetGoal + shift);
  }

  void _dollyTo(double distance) {
    _distanceGoal = distance.clamp(_minDistance, _maxDistance);
  }

  // ── Lifecycle ─────────────────────────────────────────────────────────────

  @override
  void didUpdateWidget(covariant Human3DView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_onPoseChanged);
      widget.controller.addListener(_onPoseChanged);
      _onPoseChanged();
    }
    if (oldWidget.modelPath != widget.modelPath &&
        widget.modelPath != null &&
        _supported) {
      unawaited(_loadModel(widget.modelPath!));
    }
    if (oldWidget.rigProfile != widget.rigProfile &&
        widget.rigProfile != null &&
        _rig != null) {
      _rig!.applyProgrammaticProfile(widget.rigProfile!);
      _rig!.applyPose(widget.controller.pose);
    }
  }

  @override
  void dispose() {
    _loadToken++;
    widget.controller.removeListener(_onPoseChanged);
    if (identical(Human3DView._activeResetCamera, _resetHandler)) {
      Human3DView._activeResetCamera = null;
    }
    _scene?.dispose();
    _scene = null;
    super.dispose();
  }

  Widget _buildFallback(BuildContext context) {
    if (widget.fallbackBuilder != null) {
      return widget.fallbackBuilder!(context);
    }
    return HumanModel(
      controller: widget.controller,
      backgroundColor: widget.backgroundColor,
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!_supported || widget.modelPath == null || _failed) {
      return _buildFallback(context);
    }
    final scene = _scene;
    return ColoredBox(
      color: widget.backgroundColor,
      child: Stack(
        children: [
          if (scene != null)
            Positioned.fill(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  if (constraints.biggest.isFinite) {
                    _viewportSize = constraints.biggest;
                  }
                  return Listener(
                    behavior: HitTestBehavior.translucent,
                    onPointerDown: (event) {
                      // Bit 2 of PointerEvent.buttons is the secondary
                      // (right) mouse button.
                      if (event.kind == PointerDeviceKind.mouse &&
                          event.buttons & 2 != 0) {
                        _secondaryPointer = event.pointer;
                      }
                    },
                    onPointerMove: (event) {
                      if (event.pointer == _secondaryPointer) {
                        _panBy(event.delta);
                      }
                    },
                    onPointerUp: (event) {
                      if (event.pointer == _secondaryPointer) {
                        _secondaryPointer = null;
                      }
                    },
                    onPointerCancel: (event) {
                      if (event.pointer == _secondaryPointer) {
                        _secondaryPointer = null;
                      }
                    },
                    onPointerSignal: (event) {
                      if (event is PointerScrollEvent) {
                        _dollyTo(
                          _distanceGoal *
                              math.exp(event.scrollDelta.dy * 0.00125),
                        );
                      }
                    },
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onScaleStart: (details) => _lastScale = 1,
                      onScaleUpdate: (details) {
                        if (details.pointerCount <= 1) {
                          _orbitBy(details.focalPointDelta);
                          return;
                        }
                        final incremental = _lastScale == 0
                            ? 1.0
                            : details.scale / _lastScale;
                        _lastScale = details.scale;
                        if (incremental > 0) {
                          _dollyTo(_distanceGoal / incremental);
                        }
                        if (details.focalPointDelta != Offset.zero) {
                          _panBy(details.focalPointDelta);
                        }
                      },
                      child: SceneView(
                        scene,
                        cameraBuilder: (_) => _camera,
                        onTick: _onTick,
                        loadingBuilder: (context, progress) => const Center(
                          child: CircularProgressIndicator(
                            color: Colors.white54,
                          ),
                        ),
                        errorBuilder: (context, error, retry) {
                          debugPrint(
                            '[predd3d] Human3DView GPU scene unavailable: $error',
                          );
                          return _buildFallback(context);
                        },
                      ),
                    ),
                  );
                },
              ),
            ),
          if (_loading || scene == null)
            const Positioned.fill(
              child: Center(
                child: CircularProgressIndicator(color: Colors.white54),
              ),
            ),
        ],
      ),
    );
  }
}
