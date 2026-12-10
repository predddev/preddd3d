import 'dart:convert';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';
import 'dart:ui_web' as ui_web;
import 'package:flutter/widgets.dart';
import 'package:web/web.dart' as web;
import '../controller/human_controller.dart';
import '../models/rig_profile.dart';

/// Embeddable 3D Humanoid Rig viewport driven by [HumanController].
///
/// Renders any rigged `.glb` humanoid (ReadyPlayerMe, Mixamo, Blender, VRM)
/// inside a 360° interactive Three.js WebGL canvas with zero built-in menus or
/// UI chrome.
class Human3DView extends StatefulWidget {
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

  /// Unused on Web; provided for cross-platform API parity.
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
  static void resetCamera() {
    try {
      final win = web.window as JSObject;
      if (win.hasProperty('reset3DCamera'.toJS).toDart) {
        win.callMethod('reset3DCamera'.toJS);
      }
    } catch (_) {}
  }

  @override
  State<Human3DView> createState() => _Human3DViewState();
}

class _Human3DViewState extends State<Human3DView> {
  static const String _viewType = 'predd3d-three-canvas';
  static bool _registered = false;
  static const String _containerId = 'three-human-container';
  static bool _scriptsInjected = false;

  int _initRetryCount = 0;

  @override
  void initState() {
    super.initState();
    if (!_registered) {
      final bgHex = _toCssHex(widget.backgroundColor);
      ui_web.platformViewRegistry.registerViewFactory(_viewType, (int viewId) {
        final element =
            web.document.createElement('div') as web.HTMLDivElement;
        element.id = _containerId;
        element.style.width = '100%';
        element.style.height = '100%';
        element.style.overflow = 'hidden';
        element.style.background = bgHex;
        return element;
      });
      _registered = true;
    }

    widget.controller.addListener(_onPoseChanged);
    WidgetsBinding.instance.addPostFrameCallback((_) => _initRenderer());
  }

  String _toCssHex(Color c) {
    final argb = c.toARGB32();
    final rgb = argb & 0x00FFFFFF;
    return '#${rgb.toRadixString(16).padLeft(6, '0')}';
  }

  bool _isJsReady(String name) {
    try {
      final win = web.window as JSObject;
      return win.hasProperty(name.toJS).toDart;
    } catch (_) {
      return false;
    }
  }

  void _ensureScriptsLoaded() {
    if (_scriptsInjected) return;
    _scriptsInjected = true;
    final head = web.document.head;
    if (head == null) return;

    try {
      final win = web.window as JSObject;
      final hasThree = win.hasProperty('THREE'.toJS).toDart;
      const pkgPrefix = 'assets/packages/predd3d/assets/js/';

      if (!hasThree) {
        _injectScript('${pkgPrefix}three.min.js');
        _injectScript('${pkgPrefix}GLTFLoader.js');
        _injectScript('${pkgPrefix}OrbitControls.js');
      }
      _injectScript('${pkgPrefix}human_3d_renderer.js');
    } catch (e) {
      debugPrint('[predd3d] _ensureScriptsLoaded error: $e');
    }
  }

  void _injectScript(String src) {
    final script = web.document.createElement('script') as web.HTMLScriptElement;
    script.src = src;
    script.async = false;
    web.document.head?.appendChild(script);
  }

  void _initRenderer() {
    if (!_isJsReady('initHuman3DViewer')) {
      _initRetryCount++;
      if (_initRetryCount == 1) {
        _ensureScriptsLoaded();
      }
      Future.delayed(const Duration(milliseconds: 100), () {
        if (mounted) _initRenderer();
      });
      return;
    }

    try {
      final win = web.window as JSObject;
      if (widget.modelPath != null) {
        win.callMethod(
          'initHuman3DViewer'.toJS,
          _containerId.toJS,
          widget.modelPath!.toJS,
        );
      } else {
        win.callMethod('initHuman3DViewer'.toJS, _containerId.toJS);
      }
      if (widget.rigProfile != null) {
        _applyRigProfile(widget.rigProfile!);
      }
      _syncPose();
      _updateAutoRotate();
      widget.onReady?.call();
    } catch (e) {
      debugPrint('[predd3d] Human3DView init error: $e');
    }
  }

  void _loadModel(String path) {
    if (!_isJsReady('loadCustom3DModel')) return;
    try {
      final win = web.window as JSObject;
      win.callMethod('loadCustom3DModel'.toJS, path.toJS);
    } catch (e) {
      debugPrint('[predd3d] Human3DView loadModel error: $e');
    }
  }

  void _applyRigProfile(HumanRigProfile profile) {
    if (!_isJsReady('applyRigProfile')) return;
    try {
      final win = web.window as JSObject;
      win.callMethod('applyRigProfile'.toJS, profile.toJsonString().toJS);
    } catch (e) {
      debugPrint('[predd3d] Human3DView applyRigProfile error: $e');
    }
  }

  void _onPoseChanged() => _syncPose();

  void _syncPose() {
    if (!_isJsReady('updateHumanPose')) return;
    try {
      final jsonStr = jsonEncode(widget.controller.pose.toMap());
      final win = web.window as JSObject;
      win.callMethod('updateHumanPose'.toJS, jsonStr.toJS);
    } catch (e) {
      debugPrint('[predd3d] Human3DView sync error: $e');
    }
  }

  void _updateAutoRotate() {
    if (!_isJsReady('set3DAutoRotate')) return;
    try {
      final win = web.window as JSObject;
      win.callMethod('set3DAutoRotate'.toJS, widget.autoRotate.toJS);
    } catch (e) {
      debugPrint('[predd3d] Human3DView autoRotate error: $e');
    }
  }

  @override
  void didUpdateWidget(covariant Human3DView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_onPoseChanged);
      widget.controller.addListener(_onPoseChanged);
      _syncPose();
    }
    if (oldWidget.autoRotate != widget.autoRotate) {
      _updateAutoRotate();
    }
    if (oldWidget.modelPath != widget.modelPath && widget.modelPath != null) {
      _loadModel(widget.modelPath!);
    }
    if (oldWidget.rigProfile != widget.rigProfile && widget.rigProfile != null) {
      _applyRigProfile(widget.rigProfile!);
    }
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onPoseChanged);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: widget.backgroundColor,
      child: const HtmlElementView(viewType: _viewType),
    );
  }
}
