import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Thème et taille du texte, choisis dans les paramètres.
class AppearanceState extends ChangeNotifier {
  AppearanceState._(this._prefs);

  static Future<AppearanceState> load() async => AppearanceState._(await SharedPreferences.getInstance());

  final SharedPreferences _prefs;

  /// `system`, `dark` ou `light`.
  String get theme => _prefs.getString('appearance.theme') ?? 'dark';

  /// Facteur appliqué à tous les textes (0,85 à 1,4).
  double get textScale => _prefs.getDouble('appearance.text_scale') ?? 1.0;

  Future<void> setTheme(String value) async {
    await _prefs.setString('appearance.theme', value);
    notifyListeners();
  }

  Future<void> setTextScale(double value) async {
    await _prefs.setDouble('appearance.text_scale', value.clamp(0.85, 1.4));
    notifyListeners();
  }
}
