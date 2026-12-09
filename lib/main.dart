import 'package:flutter/material.dart';

import 'api.dart';
import 'login_screen.dart';
import 'models.dart';
import 'parent_screen.dart';
import 'teacher_screen.dart';
import 'theme.dart';

final _navigator = GlobalKey<NavigatorState>();

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Api.instance.load();
  Api.instance.onSignedOut = () => _navigator.currentState?.pushAndRemoveUntil(
    MaterialPageRoute(
      builder: (_) =>
          const LoginScreen(message: 'You were logged out. Log in again.'),
    ),
    (_) => false,
  );
  runApp(const MyHadirApp());
}

/// One app for both roles: the account's role picks the home screen.
Widget homeFor(User? user) => switch (user?.role) {
  null => const LoginScreen(),
  'parent' => const ParentScreen(),
  _ => const TeacherScreen(),
};

class MyHadirApp extends StatelessWidget {
  const MyHadirApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'MyHadir',
      debugShowCheckedModeBanner: false,
      theme: buildTheme(),
      navigatorKey: _navigator,
      home: homeFor(Api.instance.user),
    );
  }
}
