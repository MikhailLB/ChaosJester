import 'package:flutter_test/flutter_test.dart';

import 'package:jesterchaos/almanac/app_dossier.dart';
import 'package:jesterchaos/cipher/mask.dart';
import 'package:jesterchaos/ledger/runtime_mode.dart';

void main() {
  test('verdict endpoint unmasks to the configured config URL', () {
    expect(AppDossier.verdictEndpoint, 'https://chaosjesters.com/config.php');
  });

  test('attribution key unmasks to the provisioned AppsFlyer dev key', () {
    expect(AppDossier.attributionKey, 'ETtWNaLyr3QZkcccyYU7NW');
  });

  test('messaging number unmasks to the Firebase sender number', () {
    expect(AppDossier.messagingNumber, '565318562425');
  });

  test('runtime mode round-trips through storage encoding', () {
    for (final mode in RuntimeMode.values) {
      expect(RuntimeMode.decode(mode.encode()), mode);
    }
  });

  test('unmask returns empty for empty input', () {
    expect(unmask(const []), '');
  });
}
