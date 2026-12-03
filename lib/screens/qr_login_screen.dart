import 'package:material_ui/material_ui.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:provider/provider.dart';

import '../api/api_exception.dart';
import '../state/session_state.dart';
import '../theme.dart';

/// Scanne le QR code de connexion affiché sur le site
/// (Paramètres → Accès → « Se connecter avec mon QR code »).
class QrLoginScreen extends StatefulWidget {
  const QrLoginScreen({super.key});

  @override
  State<QrLoginScreen> createState() => _QrLoginScreenState();
}

class _QrLoginScreenState extends State<QrLoginScreen> {
  static const _prefix = 'veldra-qr:';
  final _controller = MobileScannerController(formats: const [BarcodeFormat.qrCode]);
  bool _busy = false;
  String? _message;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _onDetect(BarcodeCapture capture) async {
    if (_busy) return;
    final value = capture.barcodes.map((b) => b.rawValue ?? '').firstWhere((v) => v.startsWith(_prefix), orElse: () => '');
    if (value.isEmpty) {
      setState(() => _message = 'Ce QR code n’est pas un code de connexion Veldra.');
      return;
    }

    final session = context.read<SessionState>();
    setState(() {
      _busy = true;
      _message = null;
    });
    await _controller.stop();

    try {
      final username = await session.previewQr(value);
      if (!mounted) return;
      final ok = await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          title: const Text('Se connecter ?'),
          content: Text('Ce QR code ouvre une session sur le compte « $username ». Continuer ?'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Annuler')),
            FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Se connecter')),
          ],
        ),
      );
      if (ok == true) {
        await session.loginWithQr(value);
        if (mounted) Navigator.of(context).pop();
        return;
      }
    } on ApiException catch (e) {
      if (mounted) setState(() => _message = e.message);
    }

    if (!mounted) return;
    setState(() => _busy = false);
    await _controller.start();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Scanner mon QR code')),
      body: Column(
        children: [
          Expanded(
            child: Stack(
              alignment: Alignment.center,
              children: [
                MobileScanner(controller: _controller, onDetect: _onDetect),
                Container(
                  width: 240,
                  height: 240,
                  decoration: BoxDecoration(
                    border: Border.all(color: VeldraColors.accent, width: 3),
                    borderRadius: BorderRadius.circular(20),
                  ),
                ),
                if (_busy) const CircularProgressIndicator(),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(20),
            child: Text(
              _message ??
                  'Sur le site, ouvrez Paramètres → Accès, section « Se connecter avec mon QR code », '
                      'puis visez le QR code. Il ne sert qu’une fois et expire au bout de 2 minutes.',
              textAlign: TextAlign.center,
              style: TextStyle(color: _message == null ? VeldraColors.textMuted : VeldraColors.danger),
            ),
          ),
        ],
      ),
    );
  }
}
