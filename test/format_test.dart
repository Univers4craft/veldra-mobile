import 'package:flutter_test/flutter_test.dart';
import 'package:veldra_mobile/widgets/format.dart';

void main() {
  test('tailles en unités binaires', () {
    expect(formatBytes(0), '0 o');
    expect(formatBytes(1536), '1,50 Kio');
    expect(formatBytes(5 * 1024 * 1024 * 1024), '5,00 Gio');
  });

  test('dates courtes', () {
    expect(shortDate('2026-12-02 21:05:00'), '02/12/2026');
  });
}
