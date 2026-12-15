import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_native_splash/flutter_native_splash.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'services/language_preference_service.dart';
import 'screens/home_screen.dart';
import 'screens/video_call_screen.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'firebase_options.dart';
import 'services/fcm_service.dart';
import 'theme/app_theme.dart';


void main() async {
  WidgetsBinding widgetsBinding = WidgetsFlutterBinding.ensureInitialized();
  FlutterNativeSplash.preserve(widgetsBinding: widgetsBinding);

  try {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    ).timeout(const Duration(seconds: 6));

    // Register background message handler (must be top-level function)
    FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);

    // Initialise FCM (permissions, token, foreground listener) without blocking the UI
    FcmService().init().catchError((e) {
      debugPrint('FCM Init error: $e');
    });
  } catch (e) {
    debugPrint('Firebase startup error: $e');
  }

  // Immersive system UI for premium feel
  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: Brightness.light,
    systemNavigationBarColor: AppTheme.bg,
    systemNavigationBarIconBrightness: Brightness.light,
  ));

  runApp(const MyApp(homeTitle: 'Tisra Netra'));
}

class MyApp extends StatefulWidget {
  final String homeTitle;
  const MyApp({super.key, required this.homeTitle});

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> {
  late String _homeTitle = widget.homeTitle;

  @override
  void initState() {
    super.initState();
    FlutterNativeSplash.remove();
    _loadUserStartupData();
  }

  Future<void> _loadUserStartupData() async {
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) return;

      final doc = await FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .get()
          .timeout(const Duration(seconds: 4));

      final data = doc.data();
      if (data == null) return;

      final lang = data['preferredLanguage'] as String?;
      if (lang != null) {
        LanguagePreferenceService().setPreference(lang);
      }

      final userType = data['userType'] as String?;
      final name = data['name'] as String?;
      final resolvedTitle = (userType != null && userType.toLowerCase() == 'volunteer')
          ? ' $userType'
          : (name != null && name.isNotEmpty ? ' $name' : null);

      if (resolvedTitle != null && mounted) {
        setState(() => _homeTitle = resolvedTitle);
      }
    } catch (e) {
      debugPrint('Startup user data load error: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      navigatorKey: FcmService.navigatorKey,
      title: 'Tisra Netra',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.darkTheme,
      home: HomeScreen(title: _homeTitle),
      // Named route used by FcmService to navigate volunteers to video call
      onGenerateRoute: (settings) {
        if (settings.name == '/video_call') {
          final args = settings.arguments as Map<String, dynamic>? ?? {};
          return MaterialPageRoute(
            builder: (_) => VideoCallScreen(
              role: args['role'] ?? 'volunteer',
              requestId: args['requestId'] ?? '',
            ),
          );
        }
        return null;
      },
    );
  }
}
