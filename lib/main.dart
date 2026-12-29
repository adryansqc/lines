import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'screens/notification_post_screen.dart';
import 'screens/splash_screen.dart';
import 'services/news_notification_service.dart';
import 'theme.dart';

final GlobalKey<NavigatorState> appNavigatorKey = GlobalKey<NavigatorState>();

void _openPostFromNotification(int postId) {
  final navigator = appNavigatorKey.currentState;
  if (navigator == null) return;
  navigator.push(
    MaterialPageRoute<void>(
      builder: (_) => NotificationPostScreen(postId: postId),
    ),
  );
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      systemNavigationBarColor: Colors.transparent,
    ),
  );
  try {
    await NewsNotificationService.instance.initialize(
      onOpenPost: _openPostFromNotification,
    );
  } catch (error) {
    debugPrint('Notifikasi gagal disiapkan: $error');
  }
  runApp(const LdiiJambiApp());
  unawaited(NewsNotificationService.instance.initializeBackgroundCheck());
}

class LdiiJambiApp extends StatelessWidget {
  const LdiiJambiApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'LDII Jambi',
      navigatorKey: appNavigatorKey,
      debugShowCheckedModeBanner: false,
      theme: buildAppTheme(Brightness.light),
      darkTheme: buildAppTheme(Brightness.dark),
      themeMode: ThemeMode.system,
      home: const SplashScreen(),
    );
  }
}
