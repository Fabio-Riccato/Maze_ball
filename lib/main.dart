import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'maze_game_screen.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  // Blocca l'orientamento in portrait
  SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  runApp(const MazeBallApp());
}

class MazeBallApp extends StatelessWidget {
  const MazeBallApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Maze Ball',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.deepPurple),
        useMaterial3: true,
      ),
      home: const MazeGameScreen(),
    );
  }
}
