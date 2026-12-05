import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:oro_drip_irrigation/Constants/notifications_service.dart';
import 'package:oro_drip_irrigation/utils/Theme/agritel_theme.dart';
import '../Screens/login_screenOTP/login_screenotp.dart';
import '../flavors.dart';
import '../utils/Theme/smart_comm_theme.dart';
import '../utils/Theme/oro_theme.dart';
import '../utils/routes.dart';
import '../utils/shared_preferences_helper.dart';
import '../views/common/login/login_screen.dart';
import '../views/screen_controller.dart';
import '../views/splash_screen.dart';

final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();

class MyApp extends StatefulWidget {
  const MyApp({super.key});

  @override
  _MyAppState createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> {
  bool _splashCompleted = false;
  String _initialRoute = Routes.login;

  @override
  void initState() {
    super.initState();
    if (!kIsWeb) {
      NotificationServiceCall().initialize();
      NotificationServiceCall().configureFirebaseMessaging();
    }
    _determineInitialRoute();
  }

  Future<void> _determineInitialRoute() async {
    try {
      final token = await PreferenceHelper.getToken();
      if (token != null && token.trim().isNotEmpty) {
        _initialRoute = Routes.dashboard;
      } else {
        _initialRoute = Routes.login;
      }
    } catch (e) {
      debugPrint("Error in getInitialRoute: $e");
      _initialRoute = Routes.login;
    }
  }

  @override
  Widget build(BuildContext context) {
    debugPrint('Flavor is: ${F.appFlavor}');
    SystemChrome.setPreferredOrientations([
      DeviceOrientation.portraitUp,
      DeviceOrientation.portraitDown,
    ]);

    var isOro = F.appFlavor?.name.contains('oro') ?? false;
    var isATel = F.appFlavor?.name.contains('agritel') ?? false;

    return MaterialApp(
      navigatorKey: navigatorKey,
      debugShowCheckedModeBanner: false,
      theme: isOro ? OroTheme.lightTheme : isATel ? ATelTheme.lightTheme : SmartCommTheme.lightTheme,
      darkTheme: isOro ? OroTheme.darkTheme : isATel ? ATelTheme.darkTheme : SmartCommTheme.darkTheme,
      themeMode: ThemeMode.light,
      home: !_splashCompleted
          ? SplashScreen(
              onComplete: () {
                if (mounted) {
                  setState(() {
                    _splashCompleted = true;
                  });
                }
              },
            )
          : navigateToInitialScreen(_initialRoute),
      onGenerateRoute: Routes.generateRoute,
    );
  }
}

/// Helper function to navigate to the appropriate screen
Widget navigateToInitialScreen(String route) {
  final isOro = F.appFlavor?.name.contains('oro') ?? false;

  switch (route) {
    case Routes.login:
      return kIsWeb ? const LoginScreen() : isOro ? LoginScreenOTP() : const LoginScreen();
    case Routes.dashboard:
      return const ScreenController();
    default:
      return const SplashScreen();
  }
}
