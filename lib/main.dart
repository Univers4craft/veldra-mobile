import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'api/admin_api.dart';
import 'api/api_client.dart';
import 'api/chat_api.dart';
import 'api/content_api.dart';
import 'api/games_api.dart';
import 'screens/lock_screen.dart';
import 'screens/login_screen.dart';
import 'screens/shell.dart';
import 'state/appearance_state.dart';
import 'state/session_state.dart';
import 'theme.dart';
import 'update/update_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final client = ApiClient();
  final session = SessionState(client)..restore();
  final appearance = await AppearanceState.load();

  runApp(
    MultiProvider(
      providers: [
        Provider.value(value: client),
        Provider(create: (_) => ChatApi(client)),
        Provider(create: (_) => ContentApi(client)),
        Provider(create: (_) => GamesApi(client)),
        Provider(create: (_) => AdminApi(client)),
        Provider(create: (_) => UpdateService()),
        ChangeNotifierProvider.value(value: session),
        ChangeNotifierProvider.value(value: appearance),
      ],
      child: const VeldraApp(),
    ),
  );
}

class VeldraApp extends StatelessWidget {
  const VeldraApp({super.key});

  @override
  Widget build(BuildContext context) {
    final appearance = context.watch<AppearanceState>();
    final brightness = switch (appearance.theme) {
      'light' => Brightness.light,
      'system' => MediaQuery.platformBrightnessOf(context),
      _ => Brightness.dark,
    };

    // La clé reconstruit toute l'application au changement de thème : les
    // couleurs de VeldraColors sont relues partout.
    return MaterialApp(
      key: ValueKey(brightness),
      title: 'Veldra',
      debugShowCheckedModeBanner: false,
      theme: buildTheme(brightness),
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
          return session.locked ? const LockScreen() : const HomeShell();
        },
      ),
    );
  }
}
