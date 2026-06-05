import 'package:flutter/material.dart';

import 'screens/camera_screen.dart';
import 'screens/capture_guide_screen.dart';
import 'screens/consent_screen.dart';
import 'screens/create_session_screen.dart';
import 'screens/home_screen.dart';
import 'screens/image_preview_screen.dart';
import 'screens/login_screen.dart';
import 'screens/quality_result_screen.dart';
import 'screens/upload_status_screen.dart';
import 'state/app_scope.dart';
import 'state/app_state.dart';

void main() {
  runApp(const TongueCollectApp());
}

class TongueCollectApp extends StatelessWidget {
  const TongueCollectApp({super.key, AppState? state}) : _providedState = state;

  static final AppState _defaultState = AppState();

  final AppState? _providedState;

  @override
  Widget build(BuildContext context) {
    return AppScope(
      state: _providedState ?? _defaultState,
      child: MaterialApp(
        title: 'TongueCollect',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          useMaterial3: true,
          colorScheme: ColorScheme.fromSeed(
            seedColor: const Color(0xFF00796B),
            brightness: Brightness.light,
          ),
          scaffoldBackgroundColor: const Color(0xFFF7FAF9),
          appBarTheme: const AppBarTheme(
            centerTitle: false,
            elevation: 0,
            scrolledUnderElevation: 0,
            backgroundColor: Color(0xFFF7FAF9),
            foregroundColor: Color(0xFF1F2933),
            titleTextStyle: TextStyle(
              color: Color(0xFF1F2933),
              fontSize: 22,
              fontWeight: FontWeight.w800,
            ),
          ),
          cardTheme: CardThemeData(
            color: Colors.white,
            elevation: 0,
            margin: EdgeInsets.zero,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(18),
              side: const BorderSide(color: Color(0xFFE0E7E5)),
            ),
          ),
          inputDecorationTheme: InputDecorationTheme(
            filled: true,
            fillColor: Colors.white,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: const BorderSide(color: Color(0xFFE0E7E5)),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: const BorderSide(color: Color(0xFFE0E7E5)),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: const BorderSide(color: Color(0xFF00796B), width: 2),
            ),
            errorBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: const BorderSide(color: Color(0xFFC62828)),
            ),
          ),
          filledButtonTheme: FilledButtonThemeData(
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFF00796B),
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(18),
              ),
            ),
          ),
          outlinedButtonTheme: OutlinedButtonThemeData(
            style: OutlinedButton.styleFrom(
              foregroundColor: const Color(0xFF00796B),
              side: const BorderSide(color: Color(0xFF8FC8BF)),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(18),
              ),
            ),
          ),
          snackBarTheme: SnackBarThemeData(
            behavior: SnackBarBehavior.floating,
            backgroundColor: const Color(0xFF1F2933),
            contentTextStyle: const TextStyle(color: Colors.white),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
          ),
        ),
        initialRoute: LoginScreen.routeName,
        routes: {
          LoginScreen.routeName: (_) => const LoginScreen(),
          HomeScreen.routeName: (_) => const HomeScreen(),
          CreateSessionScreen.routeName: (_) => const CreateSessionScreen(),
          ConsentScreen.routeName: (_) => const ConsentScreen(),
          CaptureGuideScreen.routeName: (_) => const CaptureGuideScreen(),
          CameraScreen.routeName: (_) => const CameraScreen(),
          ImagePreviewScreen.routeName: (_) => const ImagePreviewScreen(),
          QualityResultScreen.routeName: (_) => const QualityResultScreen(),
          UploadStatusScreen.routeName: (_) => const UploadStatusScreen(),
        },
      ),
    );
  }
}
