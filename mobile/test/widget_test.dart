import 'package:flutter_test/flutter_test.dart';

import 'package:stopmate/core/utils/validators.dart';

void main() {
  test('Validators smoke test', () {
    expect(Validators.validateEmail('commuter@example.com'), isNull);
    expect(Validators.validateEmail('bad-email'), isNotNull);
  });
}
