import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../api/admin_api.dart';
import '../../api/api_exception.dart';
import '../../widgets/common.dart';

/// Écran d'administration générique : charge, gère la ressaisie du code
/// secret, affiche les erreurs du serveur et se recharge après une action.
class AdminPage extends StatefulWidget {
  const AdminPage({super.key, required this.title, required this.load, required this.builder, this.actions, this.floating});

  final String title;
  final Future<Map<String, dynamic>> Function(AdminApi api) load;
  final Widget Function(BuildContext context, Map<String, dynamic> data, AdminActions actions) builder;
  final List<Widget> Function(BuildContext context, AdminActions actions)? actions;
  final Widget Function(BuildContext context, AdminActions actions)? floating;

  @override
  State<AdminPage> createState() => AdminPageState();
}

/// Ce qu'un écran peut faire : lancer une action serveur puis recharger.
class AdminActions {
  AdminActions(this._state);
  final AdminPageState _state;

  AdminApi get api => _state._api;

  Future<void> reload() => _state._load();

  /// Lance une action ; affiche `done` si elle réussit, l'erreur sinon.
  Future<bool> run(Future<void> Function(AdminApi api) action, {String? done}) async {
    final context = _state.context;
    try {
      await adminCall(context, api, () => action(api));
      if (done != null && context.mounted) toast(context, done);
      await reload();
      return true;
    } on ApiException catch (e) {
      if (context.mounted) toast(context, e.message);
      return false;
    }
  }
}

class AdminPageState extends State<AdminPage> {
  Map<String, dynamic>? _data;
  String? _error;
  late final AdminActions _actions = AdminActions(this);

  AdminApi get _api => context.read<AdminApi>();

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final data = await adminCall(context, _api, () => widget.load(_api));
      if (!mounted) return;
      if (data == null) {
        Navigator.of(context).maybePop();
        return;
      }
      setState(() {
        _data = data;
        _error = null;
      });
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final data = _data;
    return Scaffold(
      appBar: AppBar(title: Text(widget.title), actions: widget.actions?.call(context, _actions)),
      floatingActionButton: data == null ? null : widget.floating?.call(context, _actions),
      body: data == null
          ? (_error != null ? ErrorState(message: _error!, onRetry: _load) : const Center(child: CircularProgressIndicator()))
          : RefreshIndicator(onRefresh: _load, child: widget.builder(context, data, _actions)),
    );
  }
}

List<Map<String, dynamic>> listOf(Object? v) => [for (final e in (v as List? ?? const [])) Map<String, dynamic>.from(e as Map)];

String str(Object? v) => (v ?? '').toString();
