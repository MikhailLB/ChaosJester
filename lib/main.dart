import 'package:flutter/material.dart';

import 'screens/loading_screen.dart';
import 'theme.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const ChaosJesterApp());
}

class ChaosJesterApp extends StatelessWidget {
  const ChaosJesterApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Chaos Jester',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        scaffoldBackgroundColor: JesterColors.deepPurple,
        colorScheme: ColorScheme.fromSeed(
          seedColor: JesterColors.violet,
          brightness: Brightness.dark,
        ),
        fontFamily: 'Serif',
      ),
      home: const LoadingScreen(),
    );
  }
}
