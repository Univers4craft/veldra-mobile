import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../api/api_exception.dart';
import '../api/rewards_api.dart';
import '../state/session_state.dart';
import '../theme.dart';
import '../widgets/common.dart';

/// Roue de la fortune quotidienne, exclusive à l'application.
///
/// Le site tire la case et verse le gain ; l'application ne fait que tourner
/// jusqu'à la case annoncée.
class WheelScreen extends StatefulWidget {
  const WheelScreen({super.key});

  @override
  State<WheelScreen> createState() => _WheelScreenState();
}

class _WheelScreenState extends State<WheelScreen> with SingleTickerProviderStateMixin {
  static const _colors = [
    Color(0xFF4F7CFF),
    Color(0xFF00D2B8),
    Color(0xFF8E6CFF),
    Color(0xFFFF8A4C),
    Color(0xFF2ECC71),
    Color(0xFFFF5C8A),
    Color(0xFF3FA9F5),
    Color(0xFFFFC34D),
  ];

  late final AnimationController _anim = AnimationController(vsync: this, duration: const Duration(milliseconds: 4200));
  late Animation<double> _turn = const AlwaysStoppedAnimation(0);
  double _angle = 0;

  WheelState? _state;
  String? _error;
  String? _message;
  bool _spinning = false;
  Timer? _tick;
  int _left = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _anim.dispose();
    _tick?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final s = await context.read<RewardsApi>().wheel();
      if (!mounted) return;
      setState(() {
        _state = s;
        _error = null;
      });
      _countdown(s.secondsLeft);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  void _countdown(int seconds) {
    _tick?.cancel();
    _left = seconds;
    if (seconds <= 0) return;
    _tick = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) return t.cancel();
      setState(() => _left--);
      if (_left <= 0) {
        t.cancel();
        _load();
      }
    });
  }

  Future<void> _spin() async {
    final s = _state;
    if (s == null || !s.available || _spinning) return;
    setState(() {
      _spinning = true;
      _message = null;
    });
    HapticFeedback.mediumImpact();

    // Lancement immédiat, pendant que le site tire la case.
    _anim
      ..duration = const Duration(milliseconds: 900)
      ..repeat();
    _turn = Tween<double>(begin: _angle, end: _angle + 2 * math.pi).animate(_anim);

    try {
      final r = await context.read<RewardsApi>().spin();
      if (!mounted) return;
      final n = s.prizes.length;
      final slice = 2 * math.pi / n;
      // Le pointeur est en haut : la case i doit finir centrée sous lui.
      final target = -(r.index + 0.5) * slice;
      final base = _angle + 2 * math.pi * 5;
      final end = base + ((target - base) % (2 * math.pi));
      _anim
        ..stop()
        ..duration = const Duration(milliseconds: 3800);
      _turn = Tween<double>(begin: _angle, end: end).animate(CurvedAnimation(parent: _anim, curve: Curves.easeOutQuart));
      await _anim.forward(from: 0);
      _angle = end % (2 * math.pi);
      HapticFeedback.heavyImpact();
      if (!mounted) return;
      context.read<SessionState>().refreshProfile();
      setState(() {
        _message = r.message;
        _state = r.wheel;
      });
      _countdown(r.wheel.secondsLeft);
    } on ApiException catch (e) {
      _anim.stop();
      if (mounted) {
        toast(context, e.message);
        _load();
      }
    } finally {
      if (mounted) setState(() => _spinning = false);
    }
  }

  String _formatLeft(int s) {
    final h = s ~/ 3600, m = (s % 3600) ~/ 60, sec = s % 60;
    String two(int v) => v.toString().padLeft(2, '0');
    return '${two(h)}:${two(m)}:${two(sec)}';
  }

  @override
  Widget build(BuildContext context) {
    final s = _state;
    return Scaffold(
      appBar: AppBar(title: const Text('Roue de la fortune')),
      body: s == null
          ? (_error != null ? ErrorState(message: _error!, onRetry: _load) : const Center(child: CircularProgressIndicator()))
          : !s.enabled
          ? const EmptyState(icon: Icons.casino_outlined, text: 'La roue est fermée pour le moment.')
          : LayoutBuilder(
              builder: (context, box) {
                final wide = box.maxWidth >= 720;
                final size = math.min(wide ? box.maxHeight - 48 : box.maxWidth - 48, 420.0);
                final wheel = _wheel(s, size);
                final info = _info(s);
                return wide
                    ? Row(
                        children: [
                          Expanded(child: Center(child: wheel)),
                          Expanded(
                            child: SingleChildScrollView(padding: const EdgeInsets.all(24), child: info),
                          ),
                        ],
                      )
                    : ListView(
                        padding: const EdgeInsets.all(24),
                        children: [
                          Center(child: wheel),
                          const SizedBox(height: 20),
                          info,
                        ],
                      );
              },
            ),
    );
  }

  Widget _wheel(WheelState s, double size) {
    return SizedBox(
      width: size,
      height: size + 16,
      child: Stack(
        alignment: Alignment.topCenter,
        children: [
          Positioned(
            top: 16,
            child: AnimatedBuilder(
              animation: _anim,
              builder: (_, _) => Transform.rotate(
                angle: _anim.isAnimating || _spinning ? _turn.value : _angle,
                child: CustomPaint(
                  size: Size.square(size),
                  painter: _WheelPainter(labels: [for (final p in s.prizes) p.label], colors: _colors, border: VeldraColors.background),
                ),
              ),
            ),
          ),
          Positioned(
            top: 16 + size / 2 - 34,
            child: GestureDetector(
              onTap: _spin,
              child: Container(
                width: 68,
                height: 68,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: VeldraColors.surface,
                  border: Border.all(color: VeldraColors.gold, width: 3),
                  boxShadow: const [BoxShadow(blurRadius: 12, color: Colors.black38)],
                ),
                child: Text(s.available ? 'GO' : '🔒', style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 18)),
              ),
            ),
          ),
          CustomPaint(
            size: const Size(34, 30),
            painter: _PointerPainter(border: VeldraColors.background),
          ),
        ],
      ),
    );
  }

  Widget _info(WheelState s) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_message != null)
          Card(
            color: VeldraColors.success.withValues(alpha: 0.15),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Text(
                _message!,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
              ),
            ),
          ),
        const SizedBox(height: 8),
        FilledButton.icon(
          onPressed: s.available && !_spinning ? _spin : null,
          icon: const Icon(Icons.casino_rounded),
          label: Text(
            _spinning
                ? 'La roue tourne…'
                : s.available
                ? 'Tourner la roue (gratuit)'
                : 'Prochain tour dans ${_formatLeft(_left)}',
          ),
          style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(54)),
        ),
        const SizedBox(height: 12),
        Text(
          s.streak > 0
              ? '🔥 Série : ${s.streak} jour${s.streak > 1 ? 's' : ''} d’affilée'
              : 'Un tour gratuit par jour, dans l’application.',
          textAlign: TextAlign.center,
          style: TextStyle(color: VeldraColors.textMuted),
        ),
        const SizedBox(height: 20),
        Text('Gains possibles', style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 6),
        for (var i = 0; i < s.prizes.length; i++)
          ListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            leading: CircleAvatar(radius: 8, backgroundColor: _colors[i % _colors.length]),
            title: Text(s.prizes[i].label),
            trailing: Text('${s.prizes[i].percent.toStringAsFixed(s.prizes[i].percent < 10 ? 1 : 0)} %'),
          ),
        const SizedBox(height: 6),
        Text(
          'Le tirage est fait par le site, avec ces probabilités publiques. L’application ne fait qu’afficher le résultat.',
          style: TextStyle(color: VeldraColors.textMuted, fontSize: 12),
        ),
      ],
    );
  }
}

class _WheelPainter extends CustomPainter {
  _WheelPainter({required this.labels, required this.colors, required this.border});
  final List<String> labels;
  final List<Color> colors;
  final Color border;

  @override
  void paint(Canvas canvas, Size size) {
    if (labels.isEmpty) return;
    final center = size.center(Offset.zero);
    final radius = size.width / 2;
    final rect = Rect.fromCircle(center: center, radius: radius);
    final slice = 2 * math.pi / labels.length;
    final line = Paint()
      ..color = border
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3;

    for (var i = 0; i < labels.length; i++) {
      // Case 0 commence en haut (−π/2) et les suivantes tournent en sens horaire.
      final start = -math.pi / 2 + i * slice;
      canvas.drawArc(rect, start, slice, true, Paint()..color = colors[i % colors.length]);
      canvas.drawArc(rect, start, slice, true, line);

      canvas.save();
      canvas.translate(center.dx, center.dy);
      canvas.rotate(start + slice / 2);
      final tp = TextPainter(
        text: TextSpan(
          text: labels[i],
          style: TextStyle(color: Colors.white, fontSize: radius / 13, fontWeight: FontWeight.w800),
        ),
        textDirection: TextDirection.ltr,
        maxLines: 2,
        textAlign: TextAlign.right,
      )..layout(maxWidth: radius * 0.58);
      tp.paint(canvas, Offset(radius * 0.92 - tp.width, -tp.height / 2));
      canvas.restore();
    }
    canvas.drawCircle(center, radius, line..strokeWidth = 6);
  }

  @override
  bool shouldRepaint(_WheelPainter old) => old.labels != labels || old.border != border;
}

/// Repère fixe en haut de la roue : la case gagnée finit dessous.
class _PointerPainter extends CustomPainter {
  _PointerPainter({required this.border});
  final Color border;

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..moveTo(0, 0)
      ..lineTo(size.width, 0)
      ..lineTo(size.width / 2, size.height)
      ..close();
    canvas.drawShadow(path, Colors.black, 3, false);
    canvas.drawPath(path, Paint()..color = VeldraColors.gold);
    canvas.drawPath(
      path,
      Paint()
        ..color = border
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );
  }

  @override
  bool shouldRepaint(_PointerPainter old) => old.border != border;
}
