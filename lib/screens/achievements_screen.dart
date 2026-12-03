import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../api/api_exception.dart';
import '../api/rewards_api.dart';
import '../theme.dart';
import '../widgets/common.dart';

/// Succès exclusifs à l'application. Ils apparaissent aussi sur le profil
/// du site, avec les autres badges.
class AchievementsScreen extends StatefulWidget {
  const AchievementsScreen({super.key});

  @override
  State<AchievementsScreen> createState() => _AchievementsScreenState();
}

class _AchievementsScreenState extends State<AchievementsScreen> {
  List<Achievement>? _list;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final l = await context.read<RewardsApi>().achievements();
      if (mounted) setState(() => _list = l);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  static Color _color(String hex) {
    final v = int.tryParse(hex.replaceFirst('#', ''), radix: 16);
    return v == null ? VeldraColors.primary : Color(0xFF000000 | v);
  }

  @override
  Widget build(BuildContext context) {
    final list = _list;
    final owned = list?.where((a) => a.owned).length ?? 0;
    return Scaffold(
      appBar: AppBar(title: const Text('Succès')),
      body: list == null
          ? (_error != null ? ErrorState(message: _error!, onRetry: _load) : const Center(child: CircularProgressIndicator()))
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  Text(
                    '$owned sur ${list.length} obtenus',
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Ces succès ne s’obtiennent que dans l’application. Ils s’affichent sur votre profil du site.',
                    style: TextStyle(color: VeldraColors.textMuted),
                  ),
                  const SizedBox(height: 12),
                  for (final a in list)
                    Card(
                      child: ListTile(
                        leading: CircleAvatar(
                          backgroundColor: a.owned ? _color(a.color) : VeldraColors.surfaceRaised,
                          child: Text(a.owned ? '🏆' : '🔒'),
                        ),
                        title: Text(
                          a.name,
                          style: TextStyle(fontWeight: FontWeight.w700, color: a.owned ? null : VeldraColors.textMuted),
                        ),
                        subtitle: Text(a.description),
                        trailing: a.owned && a.awardedAt != null
                            ? Text(_day(a.awardedAt!), style: TextStyle(color: VeldraColors.textMuted, fontSize: 12))
                            : null,
                      ),
                    ),
                ],
              ),
            ),
    );
  }

  static String _day(String date) {
    final d = DateTime.tryParse(date.replaceFirst(' ', 'T'));
    if (d == null) return '';
    String two(int v) => v.toString().padLeft(2, '0');
    return '${two(d.day)}/${two(d.month)}/${d.year}';
  }
}
