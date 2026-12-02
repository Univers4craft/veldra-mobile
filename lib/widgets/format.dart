import 'package:intl/intl.dart';

/// Taille lisible, en unités binaires comme sur le site.
String formatBytes(int bytes) {
  const units = ['o', 'Kio', 'Mio', 'Gio', 'Tio', 'Pio'];
  double value = bytes.toDouble();
  var unit = 0;
  while (value >= 1024 && unit < units.length - 1) {
    value /= 1024;
    unit++;
  }
  return '${value.toStringAsFixed(unit == 0 ? 0 : 2).replaceAll('.', ',')} ${units[unit]}';
}

String formatPoints(double points) => NumberFormat.decimalPattern('fr_FR').format(points.round());

/// « AAAA-MM-JJ HH:MM:SS » → « JJ/MM/AAAA ».
String shortDate(String raw) {
  final parsed = DateTime.tryParse(raw.replaceFirst(' ', 'T'));
  if (parsed == null) return raw;
  return DateFormat('dd/MM/yyyy').format(parsed);
}

/// « AAAA-MM-JJ HH:MM:SS » → « JJ/MM à HH:MM ».
String shortDateTime(String raw) {
  final parsed = DateTime.tryParse(raw.replaceFirst(' ', 'T'));
  if (parsed == null) return raw;
  return DateFormat("dd/MM 'à' HH:mm").format(parsed);
}
