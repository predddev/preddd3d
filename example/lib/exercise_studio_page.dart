import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:predd3d/predd3d.dart';
import 'data/exercise_motions.dart';

/// Showcases how an app uses `predd3d` (`Human3DView` + `HumanController`)
/// to drive dynamic 3D workouts directly from JSON motion payloads.
class ExerciseStudioPage extends StatefulWidget {
  const ExerciseStudioPage({super.key});

  @override
  State<ExerciseStudioPage> createState() => _ExerciseStudioPageState();
}

class _ExerciseStudioPageState extends State<ExerciseStudioPage> {
  late final HumanController _controller;
  late final TextEditingController _jsonController;

  static const Map<String, String> _avatars = {
    'Athlete (ReadyPlayerMe)': 'assets/models/human_male.glb',
    'Tactical (Mixamo)': 'assets/models/man.glb',
  };

  String _selectedAvatar = 'Athlete (ReadyPlayerMe)';
  ExerciseMotion _selectedMotion = kExerciseMotions.first;
  bool _isPlaying = false;
  bool _autoRotate = false;
  double _speed = 1.0;
  int _activeTab = 0; // 0 = Workouts, 1 = Motion JSON

  @override
  void initState() {
    super.initState();
    _controller = HumanController(
      initialPose: HumanPose.fromJsonString(kNeutralStanceJson),
    );
    _jsonController = TextEditingController(text: _selectedMotion.jsonPayload);
  }

  @override
  void dispose() {
    _controller.dispose();
    _jsonController.dispose();
    super.dispose();
  }

  void _playExercise(ExerciseMotion motion) {
    setState(() {
      _selectedMotion = motion;
      _isPlaying = true;
      _jsonController.text = motion.jsonPayload;
    });
    _controller.playJson(motion.jsonPayload, speed: _speed);
  }

  void _stopExercise() {
    _controller.stop();
    setState(() => _isPlaying = false);
    _controller.animateToJson(
      kNeutralStanceJson,
      duration: const Duration(milliseconds: 450),
    );
  }

  void _setSpeed(double speed) {
    setState(() => _speed = speed);
    _controller.setPlaybackSpeed(speed);
  }

  void _runCustomJson() {
    final raw = _jsonController.text.trim();
    if (raw.isEmpty) return;
    try {
      _controller.playJson(raw, speed: _speed);
      setState(() => _isPlaying = true);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Running custom JSON motion on 3D rig',
            style: TextStyle(color: Colors.white, fontWeight: FontWeight.w500),
          ),
          backgroundColor: Color(0xFF059669),
          duration: Duration(seconds: 2),
        ),
      );
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Invalid Motion JSON: $e',
            style: const TextStyle(color: Colors.white),
          ),
          backgroundColor: const Color(0xFFDC2626),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0A0E17),
      appBar: _buildAppBar(),
      body: LayoutBuilder(
        builder: (context, constraints) {
          final isWide = constraints.maxWidth >= 880;
          if (isWide) {
            return Row(
              children: [
                Expanded(child: _buildViewportStage()),
                SizedBox(width: 390, child: _buildSidePanel()),
              ],
            );
          }
          return Column(
            children: [
              Expanded(flex: 5, child: _buildViewportStage()),
              Expanded(flex: 6, child: _buildSidePanel()),
            ],
          );
        },
      ),
    );
  }

  PreferredSizeWidget _buildAppBar() {
    final accent = _selectedMotion.accentColor;
    return AppBar(
      backgroundColor: const Color(0xFF111827),
      elevation: 0,
      titleSpacing: 16,
      title: Row(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: accent.withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: accent.withValues(alpha: 0.7)),
            ),
            child: Text(
              'predd3d',
              style: TextStyle(
                color: accent,
                fontWeight: FontWeight.w800,
                fontSize: 13,
                letterSpacing: 0.4,
              ),
            ),
          ),
          const SizedBox(width: 12),
          const Expanded(
            child: Text(
              '3D Exercise Studio • JSON Motion Demo',
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: Colors.white,
                fontSize: 15,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              color: _isPlaying
                  ? accent.withValues(alpha: 0.18)
                  : const Color(0xFF1F2937),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: _isPlaying ? accent : const Color(0xFF374151),
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 7,
                  height: 7,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: _isPlaying ? accent : Colors.white38,
                  ),
                ),
                const SizedBox(width: 6),
                Text(
                  _isPlaying ? _selectedMotion.title : 'Ready',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildViewportStage() {
    final accent = _selectedMotion.accentColor;
    return Stack(
      children: [
        // Pure, menu-free Human3DView from package:predd3d/predd3d.dart
        Positioned.fill(
          child: Human3DView(
            controller: _controller,
            modelPath: _avatars[_selectedAvatar],
            autoRotate: _autoRotate,
            backgroundColor: const Color(0xFF0A0E17),
          ),
        ),

        // Top-left avatar switcher + camera actions
        Positioned(
          top: 16,
          left: 16,
          right: 16,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFF111827).withValues(alpha: 0.9),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFF374151)),
                ),
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<String>(
                    value: _selectedAvatar,
                    isDense: true,
                    dropdownColor: const Color(0xFF111827),
                    icon: Icon(
                      Icons.keyboard_arrow_down,
                      color: accent,
                      size: 18,
                    ),
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                    items: _avatars.keys.map((name) {
                      return DropdownMenuItem<String>(
                        value: name,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              name.contains('Athlete')
                                  ? Icons.accessibility_new
                                  : Icons.shield_outlined,
                              color: accent,
                              size: 16,
                            ),
                            const SizedBox(width: 8),
                            Text(
                              name,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      );
                    }).toList(),
                    onChanged: (val) {
                      if (val != null && val != _selectedAvatar) {
                        setState(() => _selectedAvatar = val);
                      }
                    },
                  ),
                ),
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _buildStageIconButton(
                    icon: Icons.threed_rotation,
                    tooltip: 'Auto-Rotate 360°',
                    active: _autoRotate,
                    accent: accent,
                    onTap: () => setState(() => _autoRotate = !_autoRotate),
                  ),
                  const SizedBox(width: 8),
                  _buildStageIconButton(
                    icon: Icons.center_focus_strong,
                    tooltip: 'Reset Camera',
                    active: false,
                    accent: accent,
                    onTap: Human3DView.resetCamera,
                  ),
                ],
              ),
            ],
          ),
        ),

        // Bottom floating playback & rep cycle HUD
        Positioned(
          bottom: 16,
          left: 16,
          right: 16,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFF111827).withValues(alpha: 0.92),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: const Color(0xFF374151)),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      children: [
                        InkWell(
                          onTap: _isPlaying
                              ? _stopExercise
                              : () => _playExercise(_selectedMotion),
                          borderRadius: BorderRadius.circular(10),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 7,
                            ),
                            decoration: BoxDecoration(
                              color: _isPlaying
                                  ? const Color(0xFFEF4444)
                                  : accent,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  _isPlaying ? Icons.stop : Icons.play_arrow,
                                  color: Colors.black,
                                  size: 16,
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  _isPlaying ? 'Stop' : 'Play',
                                  style: const TextStyle(
                                    color: Colors.black,
                                    fontSize: 12,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                _selectedMotion.title,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: 4),
                              AnimatedBuilder(
                                animation: _controller,
                                builder: (context, _) {
                                  final progress = _isPlaying
                                      ? _controller.animationTime
                                      : 0.0;
                                  return ClipRRect(
                                    borderRadius: BorderRadius.circular(4),
                                    child: LinearProgressIndicator(
                                      value: progress,
                                      minHeight: 4,
                                      backgroundColor: const Color(0xFF1F2937),
                                      valueColor: AlwaysStoppedAnimation<Color>(
                                        accent,
                                      ),
                                    ),
                                  );
                                },
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 12),
                        for (final spd in [0.5, 1.0, 1.5]) ...[
                          InkWell(
                            onTap: () => _setSpeed(spd),
                            borderRadius: BorderRadius.circular(8),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 7,
                                vertical: 5,
                              ),
                              decoration: BoxDecoration(
                                color: _speed == spd
                                    ? accent.withValues(alpha: 0.2)
                                    : Colors.transparent,
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(
                                  color: _speed == spd
                                      ? accent
                                      : const Color(0xFF374151),
                                ),
                              ),
                              child: Text(
                                '${spd}x',
                                style: TextStyle(
                                  color: _speed == spd
                                      ? accent
                                      : Colors.white60,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ),
                          if (spd != 1.5) const SizedBox(width: 4),
                        ],
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      // Same OrbitControls gestures on every platform; only
                      // the input words differ (touch vs mouse).
                      (defaultTargetPlatform == TargetPlatform.android ||
                              defaultTargetPlatform == TargetPlatform.iOS)
                          ? 'Drag to orbit 360° • Pinch to zoom • Two-finger drag to pan'
                          : 'Drag to orbit 360° • Scroll to zoom • Right-drag to pan',
                      style: const TextStyle(
                        color: Colors.white38,
                        fontSize: 10,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildStageIconButton({
    required IconData icon,
    required String tooltip,
    required bool active,
    required Color accent,
    required VoidCallback onTap,
  }) {
    return Tooltip(
      message: tooltip,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: Container(
          padding: const EdgeInsets.all(9),
          decoration: BoxDecoration(
            color: active
                ? accent.withValues(alpha: 0.22)
                : const Color(0xFF111827).withValues(alpha: 0.9),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: active ? accent : const Color(0xFF374151),
            ),
          ),
          child: Icon(icon, color: active ? accent : Colors.white70, size: 18),
        ),
      ),
    );
  }

  Widget _buildSidePanel() {
    final accent = _selectedMotion.accentColor;
    return Container(
      decoration: const BoxDecoration(
        color: Color(0xFF111827),
        border: Border(left: BorderSide(color: Color(0xFF1F2937))),
      ),
      child: Material(
        type: MaterialType.transparency,
        child: Column(
          children: [
            // Segmented tabs: Workouts | Motion JSON
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
              child: Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: const Color(0xFF0A0E17),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFF1F2937)),
                ),
                child: Row(
                  children: [
                    _buildTabButton(
                      label: 'Workouts',
                      icon: Icons.fitness_center,
                      selected: _activeTab == 0,
                      accent: accent,
                      onTap: () => setState(() => _activeTab = 0),
                    ),
                    _buildTabButton(
                      label: 'Motion JSON',
                      icon: Icons.data_object,
                      selected: _activeTab == 1,
                      accent: accent,
                      onTap: () => setState(() => _activeTab = 1),
                    ),
                  ],
                ),
              ),
            ),
            Expanded(
              child: _activeTab == 0
                  ? _buildWorkoutsList()
                  : _buildJsonEditor(),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTabButton({
    required String label,
    required IconData icon,
    required bool selected,
    required Color accent,
    required VoidCallback onTap,
  }) {
    return Expanded(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(9),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 9),
          decoration: BoxDecoration(
            color: selected ? const Color(0xFF1F2937) : Colors.transparent,
            borderRadius: BorderRadius.circular(9),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 15, color: selected ? accent : Colors.white54),
              const SizedBox(width: 6),
              Text(
                label,
                style: TextStyle(
                  color: selected ? Colors.white : Colors.white54,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildWorkoutsList() {
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
      itemCount: kExerciseMotions.length,
      separatorBuilder: (_, _) => const SizedBox(height: 10),
      itemBuilder: (context, index) {
        final motion = kExerciseMotions[index];
        final isActive = _isPlaying && _selectedMotion.id == motion.id;
        return InkWell(
          onTap: () => isActive ? _stopExercise() : _playExercise(motion),
          borderRadius: BorderRadius.circular(14),
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: isActive
                  ? motion.accentColor.withValues(alpha: 0.12)
                  : const Color(0xFF0A0E17),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: isActive ? motion.accentColor : const Color(0xFF1F2937),
              ),
            ),
            child: Row(
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: motion.accentColor.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(11),
                  ),
                  child: Icon(motion.icon, color: motion.accentColor, size: 20),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              motion.title,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xFF1F2937),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              motion.category,
                              style: const TextStyle(
                                color: Colors.white70,
                                fontSize: 10,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${motion.muscles} • ${motion.durationLabel}',
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white54,
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Icon(
                  isActive ? Icons.stop_circle : Icons.play_circle_fill,
                  color: isActive ? Colors.redAccent : motion.accentColor,
                  size: 26,
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildJsonEditor() {
    final accent = _selectedMotion.accentColor;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Edit or paste any HumanAnimation / HumanPose JSON payload and run it directly via controller.playJson(...):',
            style: TextStyle(color: Colors.white60, fontSize: 12),
          ),
          const SizedBox(height: 10),
          Expanded(
            child: Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFF0A0E17),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFF1F2937)),
              ),
              child: TextField(
                controller: _jsonController,
                maxLines: null,
                expands: true,
                style: const TextStyle(
                  color: Color(0xFF7EE787),
                  fontFamily: 'monospace',
                  fontSize: 11.5,
                  height: 1.4,
                ),
                decoration: const InputDecoration(
                  border: InputBorder.none,
                  isDense: true,
                  contentPadding: EdgeInsets.zero,
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: _runCustomJson,
                  icon: const Icon(Icons.play_arrow, size: 18),
                  label: const Text('Run JSON Motion'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: accent,
                    foregroundColor: Colors.black,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    textStyle: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.bold,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              IconButton(
                tooltip: 'Copy JSON',
                onPressed: () {
                  Clipboard.setData(ClipboardData(text: _jsonController.text));
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text(
                        'Motion JSON copied to clipboard!',
                        style: TextStyle(color: Colors.white),
                      ),
                      backgroundColor: Color(0xFF059669),
                      duration: Duration(seconds: 2),
                    ),
                  );
                },
                style: IconButton.styleFrom(
                  backgroundColor: const Color(0xFF1F2937),
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                icon: const Icon(Icons.copy, size: 18),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
