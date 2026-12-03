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
import 'state/session_state.dart';
import 'theme.dart';
import 'update/update_service.dart';

void main() {
  final client = ApiClient();
  final session = SessionState(client)..restore();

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
      ],
      child: const VeldraApp(),
    ),
  );
}

class VeldraApp extends StatelessWidget {
  const VeldraApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Veldra',
      debugShowCheckedModeBanner: false,
      theme: buildTheme(),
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
