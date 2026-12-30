import 'dart:async';

import 'package:flutter/foundation.dart'
    show kDebugMode, kIsWeb, defaultTargetPlatform, TargetPlatform;

import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:material_ui/material_ui.dart';
import 'screens/start_screen.dart';
import 'theme/app_theme.dart';

import 'database/database_helper.dart';
import 'firebase_options.dart';
import 'screens/auth_screen.dart';
import 'screens/start_screen.dart';
import 'theme/app_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (kIsWeb ||
      ![
        TargetPlatform.android,
        TargetPlatform.iOS,
      ].contains(defaultTargetPlatform)) {
    runApp(const MobileNotice());
    return;
  }
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  try {
    if (kDebugMode) {
      const androidToken = String.fromEnvironment('REWEAR_ANDROID_DEBUG');
      await FirebaseAppCheck.instance.activate(
        providerAndroid: AndroidDebugProvider(
          debugToken: androidToken.isEmpty ? null : androidToken,
        ),
        providerApple: const AppleDebugProvider(),
      );
    } else {
      await FirebaseAppCheck.instance.activate();
    }
  } on FirebaseException catch (error) {
    // Keep the local wardrobe available even if attestation fails.
    debugPrint('App Check: ${error.code}');
  }
  final auth = FirebaseAuth.instance;
  runApp(
    ReWearApp(
      accounts: auth.authStateChanges().map((user) => user?.uid),
      signOut: auth.signOut,
    ),
  );
}

class ReWearApp extends StatelessWidget {
  final Stream<String?> accounts;
  final Future<void> Function() signOut;
  const ReWearApp({super.key, required this.accounts, required this.signOut});

  @override
  Widget build(BuildContext context) => StreamBuilder<String?>(
    stream: accounts,
    builder: (context, snapshot) {
      final uid = snapshot.data;
      // Changing accounts also discards routes such as the previous history.
      return MaterialApp(
        key: ValueKey(uid),
        title: 'ReWear',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.lightTheme,
        home: snapshot.hasError
            ? const Scaffold(
                body: Center(child: Text('Nu am putut verifica sesiunea.')),
              )
            : snapshot.connectionState == ConnectionState.waiting
            ? const Scaffold(body: Center(child: CircularProgressIndicator()))
            : uid == null
            ? const AuthScreen()
            : _AccountHome(uid: uid, signOut: signOut),
      );
    },
  );
}

class _AccountHome extends StatefulWidget {
  final String uid;
  final Future<void> Function() signOut;
  const _AccountHome({required this.uid, required this.signOut});
  @override
  State<_AccountHome> createState() => _AccountHomeState();
}

class _AccountHomeState extends State<_AccountHome> {
  late final database = DatabaseHelper(uid: widget.uid);
  @override
  void dispose() {
    unawaited(database.close());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      StartScreen(database: database, signOut: widget.signOut);
}

class MobileNotice extends StatelessWidget {
  const MobileNotice({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: AppTheme.lightTheme,
    home: Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(28),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                children: [
                  Image.asset('assets/images/logo.jpg', width: 200),
                  const SizedBox(height: 20),
                  const Text(
                    'Deschide ReWear pe Android sau iOS',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 22),
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    'Această versiune folosește autentificarea și stocarea locală pentru mobil. În Android Studio, pornește un emulator din Device Manager, selectează-l ca dispozitiv și apasă Run.',
                    textAlign: TextAlign.center,
                    style: TextStyle(height: 1.5),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );
}
