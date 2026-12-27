import 'package:flutter_test/flutter_test.dart';
import 'package:traking_bacground_app_test/core/network/json_read.dart';

void main() {
  test('reads PascalCase or camelCase login fields', () {
    final pascal = {
      'Success': true,
      'Data': {'Token': 'abc'},
    };
    final camel = {
      'success': true,
      'data': {'token': 'abc'},
    };

    expect(readJson(pascal, 'Success', 'success'), isTrue);
    expect(readJson(camel, 'Success', 'success'), isTrue);
    expect(asStringKeyMap(readJson(pascal, 'Data', 'data'))['Token'], 'abc');
    expect(asStringKeyMap(readJson(camel, 'Data', 'data'))['token'], 'abc');
  });
}
