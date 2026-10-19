import 'package:flutter/material.dart';
import 'model_viewer_page.dart';

void main() => runApp(const Predd3dExampleApp());

class Predd3dExampleApp extends StatelessWidget {
  const Predd3dExampleApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'predd3d — 3D Human Pose & Movement Engine',
      debugShowCheckedModeBanner: false,
      theme: ThemeData.dark(useMaterial3: true).copyWith(
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFFE91E63),
          brightness: Brightness.dark,
        ),
      ),
      home: const Model3DViewerPage(),
    );
  }
}
