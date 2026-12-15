import 'dart:async';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'features/page/SettingsPage/settings_text.dart';
import 'features/auth/device_lock.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'data/repositories/services/CategoryService.dart';
import 'data/repositories/services/PermissionService.dart';
import 'data/repositories/services/notification.dart';
import 'features/intro/splashscreen.dart';
import 'firebase_options.dart'; // file được gen bởi flutterfire configure

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);

  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      systemNavigationBarColor: Colors.transparent,
      systemNavigationBarDividerColor: Colors.transparent,
      statusBarIconBrightness: Brightness.light,
      systemNavigationBarIconBrightness: Brightness.light,
    ),
  );

  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  unawaited(CategoryService.ready);
  if (!kIsWeb) {
    await PermissionService.requestAllPermissions();

    FirebaseMessaging.onBackgroundMessage(_firebaseMessagingBackgroundHandler);
    await NotificationService().init();
  }
  await DeviceLock.init();
  appLanguage.value = DeviceLock.prefs.getString('ui.language') ?? 'vi';
  runApp(const ProtectedSession(child: MyApp()));
}

Future<void> _firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  await Firebase.initializeApp();
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ScreenUtilInit(
      designSize: const Size(360, 740),
      minTextAdapt: true,
      splitScreenMode: true,
      builder: (context, child) {
        return ValueListenableBuilder<String>(
          valueListenable: appLanguage,
          builder: (context, lang, _) => MaterialApp(
            locale: Locale(lang),
            supportedLocales: languages.keys.map((code) => Locale(code)),
            localizationsDelegates: GlobalMaterialLocalizations.delegates,
            title: 'DoctorĐồng',
            debugShowCheckedModeBanner: false,
            theme: ThemeData(
              scaffoldBackgroundColor: const Color(0xFF07070D),
              fontFamily: 'SF Pro Display', // hoặc font bạn đang dùng
            ),
            home: const SplashScreen(),
          ),
        );
      },
    );
  }
}
