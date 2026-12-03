import 'dart:async';
import 'dart:ui' show PlatformDispatcher;

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'api/admin_api.dart';
import 'api/api_client.dart';
import 'api/chat_api.dart';
import 'api/content_api.dart';
import 'api/games_api.dart';
import 'api/rewards_api.dart';
import 'navigation/site_links.dart';
import 'notifications/notification_checker.dart';
import 'screens/lock_screen.dart';
import 'screens/login_screen.dart';
import 'screens/shell.dart';
import 'state/appearance_state.dart';
import 'state/session_state.dart';
import 'support/app_log.dart';
import 'theme.dart';
import 'update/update_service.dart';

/// Messagerie globale : les succès s'annoncent quel que soit l'écran.
final messengerKey = GlobalKey<ScaffoldMessengerState>();

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final previous = FlutterError.onError;
  FlutterError.onError = (details) {
    AppLog.add(details.exception, details.stack);
    previous?.call(details);
  };
  PlatformDispatcher.instance.onError = (error, stack) {
    AppLog.add(error, stack);
    return false;
  };
  final client = ApiClient()
    ..onAchievements = (names) {
      for (final n in names) {
        messengerKey.currentState?.showSnackBar(SnackBar(content: Text('🏆 Succès débloqué : $n'), behavior: SnackBarBehavior.floating));
      }
    };
  await client.warmCache();
  unawaited(NotificationChecker.handleLaunch());
  final session = SessionState(client)..restore();
  final appearance = await AppearanceState.load();

  runApp(
    MultiProvider(
      providers: [
        Provider.value(value: client),
        Provider(create: (_) => ChatApi(client)),
        Provider(create: (_) => ContentApi(client)),
        Provider(create: (_) => GamesApi(client)),
        Provider(create: (_) => RewardsApi(client)),
        Provider(create: (_) => AdminApi(client)),
        Provider(create: (_) => UpdateService()),
        ChangeNotifierProvider.value(value: session),
        ChangeNotifierProvider.value(value: appearance),
      ],
      child: const VeldraApp(),
    ),
  );
}

class VeldraApp extends StatefulWidget {
  const VeldraApp({super.key});

  @override
  State<VeldraApp> createState() => _VeldraAppState();
}

class _VeldraAppState extends State<VeldraApp> {
  Brightness? _applied;

  /// Les couleurs de VeldraColors ne sont pas des dépendances que Flutter
  /// suit : au changement de thème, on redessine tout l'arbre, sans le
  /// reconstruire, pour rester sur l'écran en cours (les paramètres).
  void _repaintAll() {
    void mark(Element e) {
      e.markNeedsBuild();
      e.visitChildren(mark);
    }

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) (context as Element).visitChildren(mark);
    });
  }

  @override
  Widget build(BuildContext context) {
    final appearance = context.watch<AppearanceState>();
    final brightness = switch (appearance.theme) {
      'light' => Brightness.light,
      'system' => MediaQuery.platformBrightnessOf(context),
      _ => Brightness.dark,
    };

    final theme = buildTheme(brightness);
    if (_applied != null && _applied != brightness) _repaintAll();
    _applied = brightness;

    return MaterialApp(
      title: 'Veldra',
      debugShowCheckedModeBanner: false,
      scaffoldMessengerKey: messengerKey,
      navigatorKey: navigatorKey,
      theme: theme,
      builder: (context, child) {
        final mq = MediaQuery.of(context);
        return MediaQuery(
          data: mq.copyWith(textScaler: TextScaler.linear(appearance.textScale)),
          child: child!,
        );
      },
      home: Consumer<SessionState>(
        builder: (context, session, _) {
          if (!session.ready) {
            return const Scaffold(body: Center(child: CircularProgressIndicator()));
          }
          if (!session.loggedIn) return const LoginScreen();
          // Une clé par compte : après un « Switch », tout l'accueil repart de
          // zéro au lieu de garder les écrans chargés pour le compte précédent.
          return session.locked ? const LockScreen() : HomeShell(key: ValueKey(session.user?.id));
        },
      ),
    );
  }
}
