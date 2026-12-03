import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../api/api_client.dart';
import '../api/api_exception.dart';
import '../navigation/site_links.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/format.dart';

/// Notifications du site, comme la cloche de la barre du haut.
class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  List<Map<String, dynamic>>? _items;
  String? _error;

  ApiClient get _client => context.read<ApiClient>();

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final d = await _client.get('/notifications');
      if (mounted) {
        setState(() {
          _items = [for (final n in (d['items'] as List? ?? const [])) Map<String, dynamic>.from(n as Map)];
          _error = null;
        });
      }
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  Future<void> _readAll() async {
    try {
      await _client.post('/notifications/tout-lu');
      await _load();
    } on ApiException catch (e) {
      if (mounted) toast(context, e.message);
    }
  }

  Future<void> _read(Map<String, dynamic> n) async {
    if (n['read'] == true) return;
    try {
      await _client.post('/notifications/${n['id']}/lu');
      setState(() => n['read'] = true);
    } on ApiException {
      // Sans gravité : elle restera non lue.
    }
  }

  IconData _icon(String type) => switch (type.split('.').first) {
    'forum' => Icons.forum_outlined,
    'chat' => Icons.chat_bubble_outline,
    'torrent' => Icons.download_outlined,
    'bonus' || 'shop' => Icons.toll,
    'report' || 'support' => Icons.flag_outlined,
    _ => Icons.notifications_none,
  };

  @override
  Widget build(BuildContext context) {
    final items = _items;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Notifications'),
        actions: [IconButton(tooltip: 'Tout marquer comme lu', icon: const Icon(Icons.done_all), onPressed: _readAll)],
      ),
      body: items == null
          ? (_error != null ? ErrorState(message: _error!, onRetry: _load) : const Center(child: CircularProgressIndicator()))
          : RefreshIndicator(
              onRefresh: _load,
              child: items.isEmpty
                  ? ListView(
                      children: const [
                        SizedBox(
                          height: 300,
                          child: EmptyState(icon: Icons.notifications_none, text: 'Aucune notification.'),
                        ),
                      ],
                    )
                  : ListView.separated(
                      itemCount: items.length,
                      separatorBuilder: (_, _) => Divider(height: 1, color: VeldraColors.border),
                      itemBuilder: (_, i) {
                        final n = items[i];
                        final unread = n['read'] != true;
                        return ListTile(
                          onTap: () {
                            _read(n);
                            openSiteLink(n['url']?.toString());
                          },
                          leading: Icon(_icon((n['type'] ?? '').toString()), color: unread ? VeldraColors.primary : VeldraColors.textMuted),
                          title: Text(
                            (n['title'] ?? '').toString(),
                            style: TextStyle(fontWeight: unread ? FontWeight.w700 : FontWeight.w400),
                          ),
                          subtitle: Text(
                            [if (n['actor'] != null) n['actor'].toString(), shortDateTime((n['created_at'] ?? '').toString())].join(' · '),
                          ),
                          trailing: (n['count'] as num? ?? 1) > 1 ? Badge(label: Text('${n['count']}')) : null,
                        );
                      },
                    ),
            ),
    );
  }
}
