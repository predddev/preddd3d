import 'dart:convert';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';
import 'dart:ui_web' as ui_web;
import 'package:flutter/material.dart';
import 'package:predd3d/predd3d.dart';
import 'package:web/web.dart' as web;

class Web3DHumanViewport extends StatefulWidget {
  final HumanController controller;
  final bool autoRotate;
  final String? modelPath;
  final HumanRigProfile? rigProfile;

  const Web3DHumanViewport({
    super.key,
    required this.controller,
    this.autoRotate = false,
    this.modelPath,
    this.rigProfile,
  });

  @override
  State<Web3DHumanViewport> createState() => _Web3DHumanViewportState();
}

class _Web3DHumanViewportState extends State<Web3DHumanViewport> {
  static const String _viewType = 'predd3d-three-canvas';
  static bool _registered = false;
  static const String _containerId = 'three-human-container';

  @override
  void initState() {
    super.initState();
    if (!_registered) {
      ui_web.platformViewRegistry.registerViewFactory(_viewType, (int viewId) {
        final element = web.document.createElement('div') as web.HTMLDivElement;
        element.id = _containerId;
        element.style.width = '100%';
        element.style.height = '100%';
        element.style.overflow = 'hidden';
        element.style.background = '#161B22';
        debugPrint('[predd3d] Web3DHumanViewport: Platform view element created (#$_containerId)');
        return element;
      });
      _registered = true;
    }

    widget.controller.addListener(_onPoseChanged);

    // Initialize Three.js after DOM element is attached
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _initRenderer();
    });
  }

  bool _isJsFunctionReady(String name) {
    try {
      final win = web.window as JSObject;
      return win.hasProperty(name.toJS).toDart;
    } catch (e) {
      debugPrint('[predd3d] _isJsFunctionReady($name) error: $e');
      return false;
    }
  }

  void _ensureScriptsLoaded() {
    debugPrint('[predd3d] Dynamically injecting 3D WebGL scripts into document head...');
    final head = web.document.head;
    if (head == null) return;

    try {
      final win = web.window as JSObject;
      final hasThree = win.hasProperty('THREE'.toJS).toDart;

      if (!hasThree) {
        _injectScript('three.min.js');
        _injectScript('GLTFLoader.js');
        _injectScript('OrbitControls.js');
      }
      _injectScript('human_3d_renderer.js?v=${DateTime.now().millisecondsSinceEpoch}');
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

  int _initRetryCount = 0;

  void _initRenderer() {
    if (!_isJsFunctionReady('initHuman3DViewer')) {
      _initRetryCount++;
      if (_initRetryCount == 1 || _initRetryCount % 10 == 0) {
        debugPrint('[predd3d] Waiting for 3D engine scripts to mount (attempt $_initRetryCount)...');
      }
      if (_initRetryCount == 2) {
        _ensureScriptsLoaded();
      }
      Future.delayed(const Duration(milliseconds: 150), () {
        if (mounted) _initRenderer();
      });
      return;
    }

    try {
      debugPrint('[predd3d] 3D WebGL Engine found! Initializing #$_containerId...');
      final win = web.window as JSObject;
      win.callMethod('initHuman3DViewer'.toJS, _containerId.toJS);
      if (widget.modelPath != null) {
        _loadModel(widget.modelPath!);
      }
      if (widget.rigProfile != null) {
        _applyRigProfile(widget.rigProfile!);
      }
      _syncPose();
      _updateAutoRotate();
      debugPrint('[predd3d] 3D Humanoid Model & Kinematics successfully linked.');
    } catch (e) {
      debugPrint('[predd3d] Web3DHumanViewport init error: $e');
    }
  }

  void _loadModel(String path) {
    if (!_isJsFunctionReady('loadCustom3DModel')) return;
    try {
      final win = web.window as JSObject;
      win.callMethod('loadCustom3DModel'.toJS, path.toJS);
    } catch (e) {
      debugPrint('[predd3d] Web3DHumanViewport loadModel error: $e');
    }
  }

  void _applyRigProfile(HumanRigProfile profile) {
    if (!_isJsFunctionReady('applyRigProfile')) return;
    try {
      final win = web.window as JSObject;
      win.callMethod('applyRigProfile'.toJS, profile.toJsonString().toJS);
    } catch (e) {
      debugPrint('[predd3d] Web3DHumanViewport applyRigProfile error: $e');
    }
  }

  void _onPoseChanged() {
    _syncPose();
  }

  void _syncPose() {
    if (!_isJsFunctionReady('updateHumanPose')) return;
    try {
      final jsonStr = jsonEncode(widget.controller.pose.toMap());
      final win = web.window as JSObject;
      win.callMethod('updateHumanPose'.toJS, jsonStr.toJS);
    } catch (e) {
      debugPrint('[predd3d] Web3DHumanViewport sync error: $e');
    }
  }

  void _updateAutoRotate() {
    if (!_isJsFunctionReady('set3DAutoRotate')) return;
    try {
      final win = web.window as JSObject;
      win.callMethod('set3DAutoRotate'.toJS, widget.autoRotate.toJS);
    } catch (e) {
      debugPrint('[predd3d] Web3DHumanViewport autoRotate error: $e');
    }
  }

  @override
  void didUpdateWidget(covariant Web3DHumanViewport oldWidget) {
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
    return const HtmlElementView(viewType: _viewType);
  }
}

String getCurrentRigProfileJson() {
  try {
    final win = web.window as JSObject;
    if (win.hasProperty('getCurrentRigProfile'.toJS).toDart) {
      final res = win.callMethod('getCurrentRigProfile'.toJS);
      return (res as JSString).toDart;
    }
  } catch (e) {
    debugPrint('[predd3d] getCurrentRigProfileJson error: $e');
  }
  return '{}';
}
