import 'package:flutter/material.dart';
import 'screens/document_filter_screen.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const DocumentFilterApp());
}

class DocumentFilterApp extends StatelessWidget {
  const DocumentFilterApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Android Document Filter',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        brightness: Brightness.dark,
        primaryColor: Colors.indigo.shade600,
        colorScheme: ColorScheme.fromSeed(
          seedColor: Colors.indigo,
          brightness: Brightness.dark,
          background: const Color(0xFF0F0E17),
          surface: const Color(0xFF1A1924),
        ),
        scaffoldBackgroundColor: const Color(0xFF0F0E17),
        appBarTheme: const AppBarTheme(
          backgroundColor: Color(0xFF0F0E17),
          foregroundColor: Colors.white,
          elevation: 0,
        ),
      ),
      home: const DocumentFilterScreen(),
    );
  }
}
