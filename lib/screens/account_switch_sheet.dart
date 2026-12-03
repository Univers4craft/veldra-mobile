import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../state/saved_accounts.dart';
import '../state/session_state.dart';
import '../theme.dart';

/// Liste des comptes connectés sur ce téléphone (bouton « Switch »).
///
/// La feuille ne fait que choisir : elle renvoie l'action à mener, et l'écran
/// appelant l'exécute une fois la feuille fermée, pour pouvoir revenir à
/// l'accueil du nouveau compte.
class AccountSwitchSheet extends StatelessWidget {
  const AccountSwitchSheet({super.key});

  @override
  Widget build(BuildContext context) {
    final session = context.watch<SessionState>();
    final user = session.user;
    final others = session.accounts.items;

    return SafeArea(
      child: ListView(
        shrinkWrap: true,
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        children: [
          Text('Comptes connectés', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          if (user != null)
            ListTile(
              leading: _Initial(user.username),
              title: Text(user.username),
              subtitle: const Text('Compte actif'),
              trailing: const Icon(Icons.check_circle, color: VeldraColors.primary),
            ),
          for (final account in others) _OtherAccount(account),
          const Divider(height: 24),
          if (session.accounts.canAdd)
            ListTile(
              leading: const Icon(Icons.person_add_alt_1_outlined),
              title: const Text('Ajouter un compte'),
              subtitle: const Text('Pseudo, mot de passe et code secret de l’autre compte.'),
              onTap: () => Navigator.pop(context, (SessionState s) => s.beginAddAccount()),
            )
          else
            Padding(
              padding: const EdgeInsets.all(12),
              child: Text(
                '${SavedAccounts.maxAccounts} comptes au plus : retirez-en un pour en ajouter un autre.',
                style: TextStyle(color: VeldraColors.textMuted),
              ),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 4, 12, 0),
            child: Text(
              '« Se déconnecter » ferme tous les comptes de ce téléphone.',
              style: TextStyle(color: VeldraColors.textMuted, fontSize: 12),
            ),
          ),
        ],
      ),
    );
  }
}

class _OtherAccount extends StatelessWidget {
  const _OtherAccount(this.account);
  final SavedAccount account;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: _Initial(account.username),
      title: Text(account.username),
      subtitle: const Text('Toucher pour utiliser ce compte'),
      onTap: () => Navigator.pop(context, (SessionState s) => s.switchTo(account.id)),
      trailing: IconButton(
        tooltip: 'Retirer ce compte',
        icon: const Icon(Icons.close),
        onPressed: () => context.read<SessionState>().removeAccount(account.id),
      ),
    );
  }
}

class _Initial extends StatelessWidget {
  const _Initial(this.username);
  final String username;

  @override
  Widget build(BuildContext context) {
    return CircleAvatar(
      backgroundColor: VeldraColors.primary,
      child: Text(username.isEmpty ? '?' : username[0].toUpperCase(), style: const TextStyle(color: Colors.white)),
    );
  }
}
