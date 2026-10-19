import 'package:flutter/material.dart';
import 'package:predd3d/predd3d.dart';

class Web3DHumanViewport extends StatelessWidget {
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
  Widget build(BuildContext context) {
    return Container(
      color: const Color(0xFF161B22),
      alignment: Alignment.center,
      child: const Text(
        'WebGL 3D Viewport is supported on Web browsers.',
        style: TextStyle(color: Colors.white60),
      ),
    );
  }
}

String getCurrentRigProfileJson() => '{}';
