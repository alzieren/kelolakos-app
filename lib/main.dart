import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'data/room_repository.dart';
import 'screens/room_list_screen.dart';

void main() {
  runApp(KelolaKosApp());
}

class KelolaKosApp extends StatelessWidget {
  final RoomRepository repository;

  KelolaKosApp({
    super.key,
    RoomRepository? repository,
  }) : repository = repository ?? RoomRepository();

  @override
  Widget build(BuildContext context) {
    const primaryColor = Color(0xFF4F46E5);
    const secondaryColor = Color(0xFF06B6D4);

    return MaterialApp(
      title: 'KelolaKos',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: primaryColor,
          primary: primaryColor,
          secondary: secondaryColor,
          surface: Colors.white,
          brightness: Brightness.light,
        ),
        scaffoldBackgroundColor: const Color(0xFFF8FAFC),
        fontFamily: GoogleFonts.plusJakartaSans().fontFamily,
        appBarTheme: const AppBarTheme(
          centerTitle: false,
          elevation: 0,
          backgroundColor: Colors.white,
          foregroundColor: Color(0xFF0F172A),
          titleTextStyle: TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.w700,
            color: Color(0xFF0F172A),
          ),
        ),
      ),
      home: RoomListScreen(repository: repository),
    );
  }
}

