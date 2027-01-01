import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'data/room_repository.dart';
import 'screens/auth_screen.dart';
import 'screens/room_list_screen.dart';
import 'services/device_services.dart';

void main() {
  runApp(KelolaKosApp());
}

class KelolaKosApp extends StatefulWidget {
  final RoomRepository repository;
  final bool autoInitialize;

  KelolaKosApp({
    super.key,
    RoomRepository? repository,
    this.autoInitialize = true,
  }) : repository = repository ??
            RoomRepository(connectivityWatcher: PlusConnectivityWatcher());

  @override
  State<KelolaKosApp> createState() => _KelolaKosAppState();
}

class _KelolaKosAppState extends State<KelolaKosApp> {
  @override
  void initState() {
    super.initState();
    if (widget.autoInitialize) {
      widget.repository.initialize();
    }
  }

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
      home: ListenableBuilder(
        listenable: widget.repository,
        builder: (context, _) {
          if (widget.repository.isInitializing) {
            return const Scaffold(
              body: Center(child: CircularProgressIndicator()),
            );
          }
          if (!widget.repository.isAuthenticated) {
            return AuthScreen(repository: widget.repository);
          }
          return RoomListScreen(repository: widget.repository);
        },
      ),
    );
  }
}
