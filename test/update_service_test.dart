import 'package:flutter_test/flutter_test.dart';
import 'package:veldra_mobile/update/update_service.dart';

void main() {
  test('comparaison de versions', () {
    expect(UpdateService.isNewer('0.3.0', '0.2.0'), isTrue);
    expect(UpdateService.isNewer('1.10.0', '1.9.3'), isTrue);
    expect(UpdateService.isNewer('0.2.0', '0.2.0'), isFalse);
    expect(UpdateService.isNewer('0.1.9', '0.2.0'), isFalse);
  });

  test('empreinte lue dans SHA256SUMS', () {
    final sums = '${'a' * 64}  veldra-0.3.0.apk\n${'b' * 64}  veldra-0.3.0-non-signee.ipa\n';
    expect(UpdateService.checksumFor(sums, 'veldra-0.3.0.apk'), 'a' * 64);
    expect(UpdateService.checksumFor(sums, 'absent.apk'), isNull);
  });
}
