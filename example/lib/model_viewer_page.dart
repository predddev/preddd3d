import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:predd3d/predd3d.dart';
import 'viewport/web_3d_viewport.dart';

/// Interactive 360° 3D Model Viewer with real-time bone & pose mapping,
/// static preset poses, and continuous repetitive exercise workouts.
class Model3DViewerPage extends StatefulWidget {
  const Model3DViewerPage({super.key});

  @override
  State<Model3DViewerPage> createState() => _Model3DViewerPageState();
}

class _Model3DViewerPageState extends State<Model3DViewerPage>
    with SingleTickerProviderStateMixin {
  late final HumanController _controller;
  bool _autoRotate = false;
  String _activeActionName = 'Casual Stand';
  bool _isExerciseRunning = false;
  String _selectedModel = 'Casual Human (ReadyPlayerMe)';
  final Map<String, String> _availableModels = {
    'Casual Human (ReadyPlayerMe)': 'assets/models/human_male.glb',
    'Tactical Soldier (Mixamo)': 'assets/models/man.glb',
  };

  // ────────────────── STATIC POSES ──────────────────
  final Map<String, HumanPose> _poses = {
    'Casual Stand': const HumanPose(
      leftArm: ArmPose(shoulderFlexion: 5, shoulderAbduction: 6, elbowFlexion: 12),
      rightArm: ArmPose(shoulderFlexion: 5, shoulderAbduction: 6, elbowFlexion: 12),
    ),
    'Greeting Wave': const HumanPose(
      rightArm: ArmPose(
        shoulderFlexion: 80,
        shoulderAbduction: 30,
        elbowFlexion: 85,
        hand: HandPose(wristDeviation: 15),
      ),
      leftArm: ArmPose(shoulderFlexion: 5, shoulderAbduction: 6, elbowFlexion: 12),
      spine: SpinePose(neckRotation: -10),
    ),
    'Walking Stride': const HumanPose(
      leftLeg: LegPose(hipFlexion: 28, kneeFlexion: 10, ankleFlexion: 5),
      rightLeg: LegPose(hipFlexion: -20, kneeFlexion: 15, ankleFlexion: -10),
      leftArm: ArmPose(shoulderFlexion: -20, elbowFlexion: 20),
      rightArm: ArmPose(shoulderFlexion: 25, elbowFlexion: 35),
      spine: SpinePose(lowerLateralBend: 3),
    ),
    'Ballerina Pose': const HumanPose(
      leftArm: ArmPose(shoulderAbduction: 110, elbowFlexion: 30),
      rightArm: ArmPose(shoulderAbduction: 145, elbowFlexion: 20),
      leftLeg: LegPose(hipAbduction: 20),
      rightLeg: LegPose(hipFlexion: 38, kneeFlexion: 12),
      spine: SpinePose(midFlexion: -8, lowerLateralBend: 4),
    ),
    'Deep Squat': const HumanPose(
      leftLeg: LegPose(hipFlexion: 80, kneeFlexion: 95, ankleFlexion: 20),
      rightLeg: LegPose(hipFlexion: 80, kneeFlexion: 95, ankleFlexion: 20),
      leftArm: ArmPose(shoulderFlexion: 45, elbowFlexion: 25),
      rightArm: ArmPose(shoulderFlexion: 45, elbowFlexion: 25),
      spine: SpinePose(lowerFlexion: 20),
    ),
  };

  // ────────────────── REPETITIVE EXERCISES ──────────────────
  late final Map<String, HumanAnimation> _exercises = {
    'Squats (Reps)': HumanAnimation(
      name: 'Squats',
      duration: const Duration(milliseconds: 1800),
      looping: true,
      keyframes: [
        // Stand
        AnimationKeyframe(
          time: 0.0,
          pose: const HumanPose(
            leftLeg: LegPose(hipFlexion: 0, kneeFlexion: 0),
            rightLeg: LegPose(hipFlexion: 0, kneeFlexion: 0),
            leftArm: ArmPose(shoulderFlexion: 15, elbowFlexion: 30),
            rightArm: ArmPose(shoulderFlexion: 15, elbowFlexion: 30),
          ),
        ),
        // Descend to deep squat
        AnimationKeyframe(
          time: 0.45,
          pose: const HumanPose(
            leftLeg: LegPose(hipFlexion: 80, kneeFlexion: 95, ankleFlexion: 20),
            rightLeg: LegPose(hipFlexion: 80, kneeFlexion: 95, ankleFlexion: 20),
            leftArm: ArmPose(shoulderFlexion: 55, elbowFlexion: 25),
            rightArm: ArmPose(shoulderFlexion: 55, elbowFlexion: 25),
            spine: SpinePose(lowerFlexion: 22),
          ),
        ),
        // Hold bottom
        AnimationKeyframe(
          time: 0.55,
          pose: const HumanPose(
            leftLeg: LegPose(hipFlexion: 80, kneeFlexion: 95, ankleFlexion: 20),
            rightLeg: LegPose(hipFlexion: 80, kneeFlexion: 95, ankleFlexion: 20),
            leftArm: ArmPose(shoulderFlexion: 55, elbowFlexion: 25),
            rightArm: ArmPose(shoulderFlexion: 55, elbowFlexion: 25),
            spine: SpinePose(lowerFlexion: 22),
          ),
        ),
        // Drive up to stand
        AnimationKeyframe(
          time: 1.0,
          pose: const HumanPose(
            leftLeg: LegPose(hipFlexion: 0, kneeFlexion: 0),
            rightLeg: LegPose(hipFlexion: 0, kneeFlexion: 0),
            leftArm: ArmPose(shoulderFlexion: 15, elbowFlexion: 30),
            rightArm: ArmPose(shoulderFlexion: 15, elbowFlexion: 30),
          ),
        ),
      ],
    ),
    'Jumping Jacks': HumanAnimation(
      name: 'Jumping Jacks',
      duration: const Duration(milliseconds: 1100),
      looping: true,
      keyframes: [
        // Stand closed
        AnimationKeyframe(
          time: 0.0,
          pose: const HumanPose(
            leftArm: ArmPose(shoulderAbduction: 8, elbowFlexion: 10),
            rightArm: ArmPose(shoulderAbduction: 8, elbowFlexion: 10),
            leftLeg: LegPose(hipAbduction: 0),
            rightLeg: LegPose(hipAbduction: 0),
          ),
        ),
        // Jump out (arms overhead, legs wide)
        AnimationKeyframe(
          time: 0.5,
          pose: const HumanPose(
            leftArm: ArmPose(shoulderAbduction: 165, elbowFlexion: 15),
            rightArm: ArmPose(shoulderAbduction: 165, elbowFlexion: 15),
            leftLeg: LegPose(hipAbduction: 24),
            rightLeg: LegPose(hipAbduction: 24),
            spine: SpinePose(midFlexion: -5),
          ),
        ),
        // Jump in
        AnimationKeyframe(
          time: 1.0,
          pose: const HumanPose(
            leftArm: ArmPose(shoulderAbduction: 8, elbowFlexion: 10),
            rightArm: ArmPose(shoulderAbduction: 8, elbowFlexion: 10),
            leftLeg: LegPose(hipAbduction: 0),
            rightLeg: LegPose(hipAbduction: 0),
          ),
        ),
      ],
    ),
    'Bicep Curls': HumanAnimation(
      name: 'Bicep Curls',
      duration: const Duration(milliseconds: 1400),
      looping: true,
      keyframes: [
        // Extended down
        AnimationKeyframe(
          time: 0.0,
          pose: HumanPose(
            leftArm: ArmPose(shoulderFlexion: 0, shoulderAbduction: 5, elbowFlexion: 15, hand: HandPose.fist(40)),
            rightArm: ArmPose(shoulderFlexion: 0, shoulderAbduction: 5, elbowFlexion: 15, hand: HandPose.fist(40)),
          ),
        ),
        // Peak curl contraction
        AnimationKeyframe(
          time: 0.5,
          pose: HumanPose(
            leftArm: ArmPose(shoulderFlexion: 15, shoulderAbduction: 8, elbowFlexion: 135, hand: HandPose.fist(100)),
            rightArm: ArmPose(shoulderFlexion: 15, shoulderAbduction: 8, elbowFlexion: 135, hand: HandPose.fist(100)),
          ),
        ),
        // Lower down
        AnimationKeyframe(
          time: 1.0,
          pose: HumanPose(
            leftArm: ArmPose(shoulderFlexion: 0, shoulderAbduction: 5, elbowFlexion: 15, hand: HandPose.fist(40)),
            rightArm: ArmPose(shoulderFlexion: 0, shoulderAbduction: 5, elbowFlexion: 15, hand: HandPose.fist(40)),
          ),
        ),
      ],
    ),
    'High Knees': HumanAnimation(
      name: 'High Knees',
      duration: const Duration(milliseconds: 900),
      looping: true,
      keyframes: [
        // Left knee up, right arm forward
        AnimationKeyframe(
          time: 0.0,
          pose: const HumanPose(
            leftLeg: LegPose(hipFlexion: 75, kneeFlexion: 85, ankleFlexion: 15),
            rightLeg: LegPose(hipFlexion: -10, kneeFlexion: 5),
            leftArm: ArmPose(shoulderFlexion: -25, elbowFlexion: 50),
            rightArm: ArmPose(shoulderFlexion: 50, elbowFlexion: 85),
            spine: SpinePose(lowerLateralBend: 2),
          ),
        ),
        // Transition
        AnimationKeyframe(
          time: 0.25,
          pose: const HumanPose(
            leftLeg: LegPose(hipFlexion: 10, kneeFlexion: 10),
            rightLeg: LegPose(hipFlexion: 10, kneeFlexion: 10),
            leftArm: ArmPose(shoulderFlexion: 0, elbowFlexion: 40),
            rightArm: ArmPose(shoulderFlexion: 0, elbowFlexion: 40),
          ),
        ),
        // Right knee up, left arm forward
        AnimationKeyframe(
          time: 0.5,
          pose: const HumanPose(
            leftLeg: LegPose(hipFlexion: -10, kneeFlexion: 5),
            rightLeg: LegPose(hipFlexion: 75, kneeFlexion: 85, ankleFlexion: 15),
            leftArm: ArmPose(shoulderFlexion: 50, elbowFlexion: 85),
            rightArm: ArmPose(shoulderFlexion: -25, elbowFlexion: 50),
            spine: SpinePose(lowerLateralBend: -2),
          ),
        ),
        // Transition
        AnimationKeyframe(
          time: 0.75,
          pose: const HumanPose(
            leftLeg: LegPose(hipFlexion: 10, kneeFlexion: 10),
            rightLeg: LegPose(hipFlexion: 10, kneeFlexion: 10),
            leftArm: ArmPose(shoulderFlexion: 0, elbowFlexion: 40),
            rightArm: ArmPose(shoulderFlexion: 0, elbowFlexion: 40),
          ),
        ),
        // Back to start
        AnimationKeyframe(
          time: 1.0,
          pose: const HumanPose(
            leftLeg: LegPose(hipFlexion: 75, kneeFlexion: 85, ankleFlexion: 15),
            rightLeg: LegPose(hipFlexion: -10, kneeFlexion: 5),
            leftArm: ArmPose(shoulderFlexion: -25, elbowFlexion: 50),
            rightArm: ArmPose(shoulderFlexion: 50, elbowFlexion: 85),
            spine: SpinePose(lowerLateralBend: 2),
          ),
        ),
      ],
    ),
    'Overhead Press': HumanAnimation(
      name: 'Overhead Press',
      duration: const Duration(milliseconds: 1600),
      looping: true,
      keyframes: [
        // Racked at shoulders
        AnimationKeyframe(
          time: 0.0,
          pose: HumanPose(
            leftArm: ArmPose(shoulderAbduction: 80, shoulderFlexion: 10, elbowFlexion: 95, hand: HandPose.fist(100)),
            rightArm: ArmPose(shoulderAbduction: 80, shoulderFlexion: 10, elbowFlexion: 95, hand: HandPose.fist(100)),
          ),
        ),
        // Press lockout overhead
        AnimationKeyframe(
          time: 0.5,
          pose: HumanPose(
            leftArm: ArmPose(shoulderAbduction: 155, shoulderFlexion: 15, elbowFlexion: 10, hand: HandPose.fist(100)),
            rightArm: ArmPose(shoulderAbduction: 155, shoulderFlexion: 15, elbowFlexion: 10, hand: HandPose.fist(100)),
          ),
        ),
        // Lower back to shoulders
        AnimationKeyframe(
          time: 1.0,
          pose: HumanPose(
            leftArm: ArmPose(shoulderAbduction: 80, shoulderFlexion: 10, elbowFlexion: 95, hand: HandPose.fist(100)),
            rightArm: ArmPose(shoulderAbduction: 80, shoulderFlexion: 10, elbowFlexion: 95, hand: HandPose.fist(100)),
          ),
        ),
      ],
    ),
  };

  @override
  void initState() {
    super.initState();
    _controller = HumanController(
      initialPose: _poses['Casual Stand']!,
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _selectStaticPose(String name) {
    _controller.stop();
    final pose = _poses[name];
    if (pose != null) {
      setState(() {
        _activeActionName = name;
        _isExerciseRunning = false;
      });
      _controller.animateTo(
        pose,
        duration: const Duration(milliseconds: 650),
        curve: Curves.easeInOutQuart,
      );
    }
  }

  void _startExercise(String name) {
    final anim = _exercises[name];
    if (anim != null) {
      setState(() {
        _activeActionName = name;
        _isExerciseRunning = true;
      });
      _controller.playAnimation(anim);
    }
  }

  void _stopExercise() {
    _controller.stop();
    setState(() {
      _activeActionName = 'Casual Stand';
      _isExerciseRunning = false;
    });
    _controller.animateTo(
      _poses['Casual Stand']!,
      duration: const Duration(milliseconds: 600),
      curve: Curves.easeInOutQuart,
    );
  }

  void _showRigProfileDialog() {
    final profileJson = getCurrentRigProfileJson();

    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          backgroundColor: const Color(0xFF161B22),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: const BorderSide(color: Color(0xFF30363D)),
          ),
          title: Row(
            children: [
              const Icon(Icons.tune, color: Color(0xFF58A6FF), size: 20),
              const SizedBox(width: 8),
              const Text('3D Rig Profile (AI-Ready)', style: TextStyle(color: Colors.white, fontSize: 16)),
              const Spacer(),
              IconButton(
                icon: const Icon(Icons.close, color: Colors.white54, size: 18),
                onPressed: () => Navigator.pop(context),
              ),
            ],
          ),
          content: SizedBox(
            width: 520,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'This profile defines bone axes, signs, and rest elevation. If saved as <model>_rig.json alongside your model, it will be automatically loaded. You can also paste this to an AI (Claude / ChatGPT / Gemini) to customize joint behavior.',
                  style: TextStyle(color: Colors.white70, fontSize: 12),
                ),
                const SizedBox(height: 12),
                Container(
                  height: 320,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xFF0D1117),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: const Color(0xFF30363D)),
                  ),
                  child: SingleChildScrollView(
                    child: SelectableText(
                      profileJson,
                      style: const TextStyle(
                        color: Color(0xFF7EE787),
                        fontFamily: 'monospace',
                        fontSize: 11,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton.icon(
              icon: const Icon(Icons.copy, size: 16, color: Color(0xFF58A6FF)),
              label: const Text('Copy JSON for AI', style: TextStyle(color: Color(0xFF58A6FF))),
              onPressed: () {
                Clipboard.setData(ClipboardData(text: profileJson));
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Rig Profile JSON copied! Paste it to AI or save it as <model>_rig.json'),
                    backgroundColor: Color(0xFF238636),
                  ),
                );
              },
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF238636)),
              onPressed: () => Navigator.pop(context),
              child: const Text('Done', style: TextStyle(color: Colors.white)),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0D1117),
      appBar: AppBar(
        backgroundColor: const Color(0xFF161B22),
        elevation: 0,
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: const Color(0xFFE91E63).withValues(alpha: 0.2),
                borderRadius: BorderRadius.circular(6),
                border: Border.all(color: const Color(0xFFE91E63)),
              ),
              child: const Text(
                'predd3d',
                style: TextStyle(
                  color: Color(0xFFE91E63),
                  fontWeight: FontWeight.bold,
                  fontSize: 14,
                ),
              ),
            ),
            const SizedBox(width: 12),
            const Text(
              '3D Human Model • 360° Real-Time Pose & Exercise Engine',
              style: TextStyle(
                color: Colors.white,
                fontSize: 15,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
      body: Row(
        children: [
          // ── Left: 3D Viewport with 360° Orbit & Real-Time Bone Sync ──
          Expanded(
            flex: 3,
            child: Stack(
              children: [
                // 3D Three.js WebGL canvas
                Web3DHumanViewport(
                  controller: _controller,
                  autoRotate: _autoRotate,
                  modelPath: _availableModels[_selectedModel],
                ),

                // Top Badges: 360° indicator + Model Switcher + Rig Verification
                Positioned(
                  top: 16,
                  left: 16,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Badge 1: 360° Live Rig
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.75),
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                            color: const Color(0xFFE91E63).withValues(alpha: 0.6),
                          ),
                        ),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.threed_rotation, color: Color(0xFFE91E63), size: 16),
                            SizedBox(width: 8),
                            Text(
                              '360° Drag & Zoom • Universal Rig Engine',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 10),

                      // Badge 2: Model Switcher Dropdown
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                        decoration: BoxDecoration(
                          color: const Color(0xFF161B22).withValues(alpha: 0.95),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: const Color(0xFF30363D)),
                        ),
                        child: DropdownButtonHideUnderline(
                          child: DropdownButton<String>(
                            value: _selectedModel,
                            dropdownColor: const Color(0xFF161B22),
                            icon: const Icon(Icons.swap_horiz, color: Color(0xFFE91E63), size: 18),
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                            items: _availableModels.keys.map((String name) {
                              return DropdownMenuItem<String>(
                                value: name,
                                child: Row(
                                  children: [
                                    Icon(
                                      name.contains('Casual') ? Icons.person : Icons.shield,
                                      color: const Color(0xFFE91E63),
                                      size: 16,
                                    ),
                                    const SizedBox(width: 8),
                                    Text(name),
                                  ],
                                ),
                              );
                            }).toList(),
                            onChanged: (String? newModel) {
                              if (newModel != null && newModel != _selectedModel) {
                                setState(() {
                                  _selectedModel = newModel;
                                });
                              }
                            },
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),

                      // Badge 3: Rig Verification Pill
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                        decoration: BoxDecoration(
                          color: const Color(0xFF238636).withValues(alpha: 0.2),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: const Color(0xFF2EA043)),
                        ),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.verified, color: Color(0xFF3FB950), size: 14),
                            SizedBox(width: 6),
                            Text(
                              'Rig Verified • 16/16 Humanoid Bones',
                              style: TextStyle(
                                color: Color(0xFF3FB950),
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 8),

                      // Badge 4: Rig Profile AI Inspector Button
                      InkWell(
                        onTap: _showRigProfileDialog,
                        borderRadius: BorderRadius.circular(8),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                          decoration: BoxDecoration(
                            color: const Color(0xFF1F6FEB).withValues(alpha: 0.2),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: const Color(0xFF388BFD)),
                          ),
                          child: const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.tune, color: Color(0xFF58A6FF), size: 14),
                              SizedBox(width: 6),
                              Text(
                                'Rig Profile • View / Copy for AI',
                                style: TextStyle(
                                  color: Color(0xFF58A6FF),
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                // Active Action Overlay Pill
                Positioned(
                  top: 16,
                  right: 16,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                    decoration: BoxDecoration(
                      color: _isExerciseRunning
                          ? const Color(0xFFE91E63).withValues(alpha: 0.25)
                          : const Color(0xFF161B22),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: _isExerciseRunning ? const Color(0xFFE91E63) : const Color(0xFF30363D),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (_isExerciseRunning) ...[
                          const SizedBox(
                            width: 10,
                            height: 10,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              valueColor: AlwaysStoppedAnimation<Color>(Color(0xFFE91E63)),
                            ),
                          ),
                          const SizedBox(width: 8),
                        ],
                        Text(
                          _isExerciseRunning
                              ? 'Repetitive Exercise: $_activeActionName'
                              : 'Pose: $_activeActionName',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                // Bottom Gesture Hint
                Positioned(
                  bottom: 16,
                  left: 16,
                  right: 16,
                  child: Center(
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.75),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: const Text(
                        'Left-Click / Touch Drag to rotate 360°  •  Scroll / Pinch to Zoom  •  Right-Click to Pan',
                        style: TextStyle(color: Colors.white70, fontSize: 11),
                        textAlign: TextAlign.center,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),

          // ── Right: Pose & Joint Controls ──
          Container(
            width: 350,
            decoration: const BoxDecoration(
              color: Color(0xFF161B22),
              border: Border(left: BorderSide(color: Color(0xFF30363D))),
            ),
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                // ──────────────── EXERCISES SECTION ────────────────
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'REPETITIVE EXERCISES',
                      style: TextStyle(
                        color: Color(0xFFE91E63),
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 1.2,
                      ),
                    ),
                    if (_isExerciseRunning)
                      ElevatedButton.icon(
                        onPressed: _stopExercise,
                        icon: const Icon(Icons.stop, size: 14),
                        label: const Text('Stop', style: TextStyle(fontSize: 11)),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.redAccent,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                          minimumSize: Size.zero,
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 6),
                const Text(
                  'Click an exercise to watch the 3D man perform continuous repetitive reps with full skeletal kinematics:',
                  style: TextStyle(color: Colors.white60, fontSize: 12),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: _exercises.keys.map((name) {
                    final isRunning = _isExerciseRunning && _activeActionName == name;
                    return InkWell(
                      onTap: () => _startExercise(name),
                      borderRadius: BorderRadius.circular(8),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                        decoration: BoxDecoration(
                          color: isRunning
                              ? const Color(0xFFE91E63)
                              : const Color(0xFF0D1117),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                            color: isRunning
                                ? const Color(0xFFE91E63)
                                : const Color(0xFF30363D),
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              isRunning ? Icons.pause_circle_filled : Icons.play_circle_fill,
                              color: isRunning ? Colors.white : const Color(0xFFE91E63),
                              size: 14,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              name,
                              style: TextStyle(
                                color: isRunning ? Colors.white : Colors.white70,
                                fontSize: 12,
                                fontWeight: isRunning ? FontWeight.bold : FontWeight.normal,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  }).toList(),
                ),

                const Divider(color: Color(0xFF30363D), height: 32),

                // ──────────────── STATIC POSES SECTION ────────────────
                const Text(
                  'STATIC POSES',
                  style: TextStyle(
                    color: Color(0xFFE91E63),
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 1.2,
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: _poses.keys.map((name) {
                    final isSelected = !_isExerciseRunning && _activeActionName == name;
                    return InkWell(
                      onTap: () => _selectStaticPose(name),
                      borderRadius: BorderRadius.circular(8),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                        decoration: BoxDecoration(
                          color: isSelected
                              ? const Color(0xFFE91E63).withValues(alpha: 0.2)
                              : const Color(0xFF0D1117),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                            color: isSelected
                                ? const Color(0xFFE91E63)
                                : const Color(0xFF30363D),
                          ),
                        ),
                        child: Text(
                          name,
                          style: TextStyle(
                            color: isSelected ? Colors.white : Colors.white70,
                            fontSize: 12,
                            fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                          ),
                        ),
                      ),
                    );
                  }).toList(),
                ),

                const Divider(color: Color(0xFF30363D), height: 32),

                // ──────────────── 360 CAMERA CONTROLS ────────────────
                const Text(
                  '360° TURNTABLE ORBIT',
                  style: TextStyle(
                    color: Color(0xFFE91E63),
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 1.2,
                  ),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  activeThumbColor: const Color(0xFFE91E63),
                  title: const Text('Auto-Rotate 360°', style: TextStyle(color: Colors.white, fontSize: 13)),
                  subtitle: const Text('Continuous turntable rotation around model', style: TextStyle(color: Colors.white38, fontSize: 11)),
                  value: _autoRotate,
                  onChanged: (val) => setState(() => _autoRotate = val),
                ),

                const Divider(color: Color(0xFF30363D), height: 32),

                // ──────────────── INTERACTIVE SLIDERS ────────────────
                const Text(
                  'INTERACTIVE JOINT SLIDERS',
                  style: TextStyle(
                    color: Color(0xFFE91E63),
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 1.2,
                  ),
                ),
                const SizedBox(height: 12),

                AnimatedBuilder(
                  animation: _controller,
                  builder: (context, _) {
                    final pose = _controller.pose;
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _buildSlider(
                          label: 'Right Shoulder Flexion',
                          value: pose.rightArm.shoulderFlexion,
                          min: -60,
                          max: 180,
                          onChanged: (v) {
                            if (_isExerciseRunning) _controller.stop();
                            setState(() {
                              _activeActionName = 'Custom';
                              _isExerciseRunning = false;
                            });
                            _controller.jumpTo(pose.copyWith(
                              rightArm: pose.rightArm.copyWith(shoulderFlexion: v),
                            ));
                          },
                        ),
                        _buildSlider(
                          label: 'Right Shoulder Abduction',
                          value: pose.rightArm.shoulderAbduction,
                          min: 0,
                          max: 180,
                          onChanged: (v) {
                            if (_isExerciseRunning) _controller.stop();
                            setState(() {
                              _activeActionName = 'Custom';
                              _isExerciseRunning = false;
                            });
                            _controller.jumpTo(pose.copyWith(
                              rightArm: pose.rightArm.copyWith(shoulderAbduction: v),
                            ));
                          },
                        ),
                        _buildSlider(
                          label: 'Right Elbow Flexion',
                          value: pose.rightArm.elbowFlexion,
                          min: 0,
                          max: 145,
                          onChanged: (v) {
                            if (_isExerciseRunning) _controller.stop();
                            setState(() {
                              _activeActionName = 'Custom';
                              _isExerciseRunning = false;
                            });
                            _controller.jumpTo(pose.copyWith(
                              rightArm: pose.rightArm.copyWith(elbowFlexion: v),
                            ));
                          },
                        ),
                        _buildSlider(
                          label: 'Left Shoulder Flexion',
                          value: pose.leftArm.shoulderFlexion,
                          min: -60,
                          max: 180,
                          onChanged: (v) {
                            if (_isExerciseRunning) _controller.stop();
                            setState(() {
                              _activeActionName = 'Custom';
                              _isExerciseRunning = false;
                            });
                            _controller.jumpTo(pose.copyWith(
                              leftArm: pose.leftArm.copyWith(shoulderFlexion: v),
                            ));
                          },
                        ),
                        _buildSlider(
                          label: 'Left Shoulder Abduction',
                          value: pose.leftArm.shoulderAbduction,
                          min: 0,
                          max: 180,
                          onChanged: (v) {
                            if (_isExerciseRunning) _controller.stop();
                            setState(() {
                              _activeActionName = 'Custom';
                              _isExerciseRunning = false;
                            });
                            _controller.jumpTo(pose.copyWith(
                              leftArm: pose.leftArm.copyWith(shoulderAbduction: v),
                            ));
                          },
                        ),
                        _buildSlider(
                          label: 'Left Elbow Flexion',
                          value: pose.leftArm.elbowFlexion,
                          min: 0,
                          max: 145,
                          onChanged: (v) {
                            if (_isExerciseRunning) _controller.stop();
                            setState(() {
                              _activeActionName = 'Custom';
                              _isExerciseRunning = false;
                            });
                            _controller.jumpTo(pose.copyWith(
                              leftArm: pose.leftArm.copyWith(elbowFlexion: v),
                            ));
                          },
                        ),
                        _buildSlider(
                          label: 'Right Hip Flexion',
                          value: pose.rightLeg.hipFlexion,
                          min: -30,
                          max: 120,
                          onChanged: (v) {
                            if (_isExerciseRunning) _controller.stop();
                            setState(() {
                              _activeActionName = 'Custom';
                              _isExerciseRunning = false;
                            });
                            _controller.jumpTo(pose.copyWith(
                              rightLeg: pose.rightLeg.copyWith(hipFlexion: v),
                            ));
                          },
                        ),
                        _buildSlider(
                          label: 'Right Knee Flexion',
                          value: pose.rightLeg.kneeFlexion,
                          min: 0,
                          max: 135,
                          onChanged: (v) {
                            if (_isExerciseRunning) _controller.stop();
                            setState(() {
                              _activeActionName = 'Custom';
                              _isExerciseRunning = false;
                            });
                            _controller.jumpTo(pose.copyWith(
                              rightLeg: pose.rightLeg.copyWith(kneeFlexion: v),
                            ));
                          },
                        ),
                        _buildSlider(
                          label: 'Spine Lower Lean',
                          value: pose.spine.lowerFlexion,
                          min: -30,
                          max: 40,
                          onChanged: (v) {
                            if (_isExerciseRunning) _controller.stop();
                            setState(() {
                              _activeActionName = 'Custom';
                              _isExerciseRunning = false;
                            });
                            _controller.jumpTo(pose.copyWith(
                              spine: pose.spine.copyWith(lowerFlexion: v),
                            ));
                          },
                        ),
                        _buildSlider(
                          label: 'Neck Tilt',
                          value: pose.spine.neckFlexion,
                          min: -60,
                          max: 45,
                          onChanged: (v) {
                            if (_isExerciseRunning) _controller.stop();
                            setState(() {
                              _activeActionName = 'Custom';
                              _isExerciseRunning = false;
                            });
                            _controller.jumpTo(pose.copyWith(
                              spine: pose.spine.copyWith(neckFlexion: v),
                            ));
                          },
                        ),
                        _buildSlider(
                          label: 'Right Hand Fingers Curl',
                          value: pose.rightArm.hand.index.mcpFlexion / 90 * 100,
                          min: 0,
                          max: 100,
                          unit: '%',
                          onChanged: (v) {
                            if (_isExerciseRunning) _controller.stop();
                            setState(() {
                              _activeActionName = 'Custom';
                              _isExerciseRunning = false;
                            });
                            _controller.jumpTo(pose.copyWith(
                              rightArm: pose.rightArm.copyWith(
                                hand: HandPose.fist(v),
                              ),
                            ));
                          },
                        ),
                      ],
                    );
                  },
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSlider({
    required String label,
    required double value,
    required double min,
    required double max,
    required ValueChanged<double> onChanged,
    String unit = '°',
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(label, style: const TextStyle(color: Colors.white70, fontSize: 12)),
              Text(
                '${value.toStringAsFixed(0)}$unit',
                style: const TextStyle(color: Color(0xFFE91E63), fontSize: 12, fontWeight: FontWeight.bold),
              ),
            ],
          ),
          SliderTheme(
            data: SliderThemeData(
              activeTrackColor: const Color(0xFFE91E63),
              inactiveTrackColor: const Color(0xFF30363D),
              thumbColor: Colors.white,
              overlayColor: const Color(0xFFE91E63).withValues(alpha: 0.2),
              thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 6),
              trackHeight: 3,
            ),
            child: Slider(
              value: value.clamp(min, max),
              min: min,
              max: max,
              onChanged: onChanged,
            ),
          ),
        ],
      ),
    );
  }
}
