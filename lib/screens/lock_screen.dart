import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../state/session_state.dart';
import '../theme.dart';

/// Écran de verrouillage : la session existe, l'empreinte la déverrouille.
class LockScreen extends StatefulWidget {
  const LockScreen({super.key});

  @override
  State<LockScreen> createState() => _LockScreenState();
}

class _LockScreenState extends State<LockScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _unlock());
  }

  Future<void> _unlock() => context.read<SessionState>().unlock();

  @override
  Widget build(BuildContext context) {
    final user = context.watch<SessionState>().user;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(32),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Image.asset('assets/icone.png', height: 80),
                const SizedBox(height: 20),
                Text(user == null ? 'Veldra' : 'Bonjour ${user.username}', style: Theme.of(context).textTheme.headlineSmall),
                const SizedBox(height: 8),
                const Text('Déverrouillez avec votre empreinte.', style: TextStyle(color: VeldraColors.textMuted)),
                const SizedBox(height: 28),
                FilledButton.icon(
                  onPressed: _unlock,
                  icon: const Icon(Icons.fingerprint, size: 28),
                  label: const Text('Déverrouiller'),
                  style: FilledButton.styleFrom(minimumSize: const Size(220, 52)),
                ),
                const SizedBox(height: 12),
                TextButton(onPressed: () => context.read<SessionState>().logout(), child: const Text('Se déconnecter')),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
