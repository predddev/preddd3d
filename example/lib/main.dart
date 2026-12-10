import 'package:flutter/material.dart';
import 'exercise_studio_page.dart';

void main() => runApp(const Predd3dExampleApp());

class Predd3dExampleApp extends StatelessWidget {
  const Predd3dExampleApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'predd3d — 3D Exercise Studio',
      debugShowCheckedModeBanner: false,
      theme: ThemeData.dark(useMaterial3: true).copyWith(
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF00E5A3),
          brightness: Brightness.dark,
        ),
      ),
      home: const ExerciseStudioPage(),
    );
  }
}
