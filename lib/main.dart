import 'dart:async';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:oro_drip_irrigation/modules/PumpController/state_management/pump_controller_provider.dart';
import 'package:oro_drip_irrigation/modules/bluetooth_low_energy/state_management/ble_service.dart';
import 'package:oro_drip_irrigation/providers/button_loading_provider.dart';
import 'package:oro_drip_irrigation/providers/special_day_wish_provider.dart';
import 'package:oro_drip_irrigation/providers/user_provider.dart';
import 'package:oro_drip_irrigation/repository/repository.dart';
import 'package:oro_drip_irrigation/services/bluetooth/bluetooth_ble_service.dart';
import 'package:oro_drip_irrigation/services/bluetooth/bluetooth_classic_service.dart';
import 'package:oro_drip_irrigation/services/communication_service.dart';
import 'package:oro_drip_irrigation/services/http_service.dart';
import 'package:oro_drip_irrigation/services/mqtt_service.dart';
import 'package:oro_drip_irrigation/utils/network_utils.dart';
import 'package:oro_drip_irrigation/view_models/admin_dealer/customer_search_view_model.dart';
import 'package:oro_drip_irrigation/view_models/customer/current_program_view_model.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:provider/provider.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest.dart' as tz;
import 'Constants/notifi_service.dart';
import 'StateManagement/search_provider.dart';
import 'app/app.dart';
import 'StateManagement/customer_provider.dart';
import 'firebase_options.dart';
import 'modules/IrrigationProgram/state_management/irrigation_program_provider.dart';
import 'modules/Preferences/state_management/preference_provider.dart';
import 'modules/SystemDefinitions/state_management/system_definition_provider.dart';
import 'modules/config_maker/state_management/config_maker_provider.dart';
import 'StateManagement/mqtt_payload_provider.dart';
import 'StateManagement/overall_use.dart';
import 'modules/constant/state_management/constant_provider.dart';

// Initialize local notifications plugin
final FlutterLocalNotificationsPlugin flutterLocalNotificationsPlugin = FlutterLocalNotificationsPlugin();
final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();

// Background message handler for Firebase
Future<void> _firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  await Firebase.initializeApp();
  if (kDebugMode) {
    debugPrint("Handling a background message: ${message.messageId}");
  }
}

// Permissions request
Future<void> requestAppPermissions() async {
  debugPrint("Requesting permissions...");

  final notifStatus = await Permission.notification.request();
  debugPrint("Notification permission: $notifStatus");

  if (Platform.isAndroid) {
    final statuses = await [
      Permission.bluetoothScan,
      Permission.bluetoothConnect,
      Permission.locationWhenInUse,
    ].request();

    debugPrint("BLE + Location permissions: $statuses");

    if (notifStatus.isPermanentlyDenied ||
        statuses.values.any((s) => s.isPermanentlyDenied)) {
      await openAppSettings();
    }
  }
}

Future<void> main() async {
  runZonedGuarded(() async {
    // CRITICAL: Initialize binding inside the same Zone as runApp to prevent Zone Mismatch
    WidgetsFlutterBinding.ensureInitialized();

    FlutterError.onError = (FlutterErrorDetails details) {
      debugPrint('Flutter Error: ${details.exception}');
      debugPrint('Stack trace: ${details.stack}');
    };

    tz.initializeTimeZones();
    await NetworkUtils.initialize();

    if (!kIsWeb) {
      await Firebase.initializeApp(
        options: DefaultFirebaseOptions.currentPlatform,
      );
    }

    // Run the app immediately so the first frame renders without blocking for permission dialogs
    runApp(
      MultiProvider(
        providers: [
          ChangeNotifierProvider(create: (_) => UserProvider()),
          ChangeNotifierProvider(create: (_) => SpecialDayWishProvider()),
          ChangeNotifierProvider(create: (_) => CustomerProvider()),
          ChangeNotifierProvider(create: (_) => CustomerSearchViewModel()),
          ChangeNotifierProvider(create: (_) => ConfigMakerProvider()),
          ChangeNotifierProvider(create: (_) => IrrigationProgramMainProvider()),
          ChangeNotifierProvider(create: (_) => MqttPayloadProvider()),
          ChangeNotifierProvider(create: (_) => OverAllUse()),
          ChangeNotifierProvider(create: (_) => PreferenceProvider()),
          ChangeNotifierProvider(create: (_) => SystemDefinitionProvider()),
          ChangeNotifierProvider(create: (_) => ConstantProvider()),
          ChangeNotifierProvider(create: (_) => PumpControllerProvider()),
          ChangeNotifierProvider(create: (_) => BleProvider()),
          ChangeNotifierProvider(create: (_) => SearchProvider()),
          ChangeNotifierProvider(create: (_) => ButtonLoadingProvider()),
          ProxyProvider2<MqttPayloadProvider, CustomerProvider, CommunicationService>(
            update: (BuildContext context, MqttPayloadProvider mqttProvider,
                CustomerProvider customer, CommunicationService? previous) {
              return CommunicationService(
                mqttService: MqttService(),
                blueService: BluetoothClassicService(),
                bleService: BluetoothBleService(),
                customerProvider: customer,
              );
            },
          ),
          Provider<HttpService>(create: (_) => HttpService()),
          Provider<ApiRepository>(create: (context) =>
              RepositoryImpl(context.read<HttpService>()),
          ),
          ChangeNotifierProvider(
            create: (context) => CurrentProgramViewModel(context, 0),
          ),
        ],
        child: const MyApp(),
      ),
    );

    // Non-critical background permissions & messaging setup AFTER runApp
    if (!kIsWeb) {
      _initNonCriticalServices();
    }
  }, (error, stack) {
    debugPrint('Zone Error: $error');
    debugPrint('Stack: $stack');
  });
}

Future<void> _initNonCriticalServices() async {
  try {
    if (Platform.isAndroid) {
      await requestAppPermissions();
    }

    FirebaseMessaging messaging = FirebaseMessaging.instance;
    await messaging.requestPermission(
      alert: true,
      badge: true,
      sound: true,
    );

    const initializationSettingsIOS = DarwinInitializationSettings(
      requestAlertPermission: true,
      requestBadgePermission: true,
      requestSoundPermission: true,
    );

    const androidInit = AndroidInitializationSettings('@mipmap/ic_launcher');
    const initSettings = InitializationSettings(
      android: androidInit,
      iOS: initializationSettingsIOS,
    );

    await flutterLocalNotificationsPlugin.initialize(
      initSettings,
      onDidReceiveNotificationResponse: (details) {
        debugPrint("Notification tapped: ${details.payload}");
      },
    );

    FirebaseMessaging.onBackgroundMessage(_firebaseMessagingBackgroundHandler);

    FirebaseMessaging.onMessage.listen((RemoteMessage message) {
      if (message.notification != null) {
        NotificationService().showNotification(
          title: message.notification!.title,
          body: message.notification!.body,
        );
      }
    });

    FirebaseMessaging.onMessageOpenedApp.listen((RemoteMessage message) {
      debugPrint("Message clicked: ${message.messageId}");
    });
  } catch (e) {
    debugPrint("Background services init error: $e");
  }
}
