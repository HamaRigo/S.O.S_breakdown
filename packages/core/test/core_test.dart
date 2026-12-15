import 'package:core/core.dart';
import 'package:test/test.dart';

void main() {
  test('describes the error code', () {
    expect(const ApiException('JOB_TAKEN', statusCode: 409).toString(), contains('JOB_TAKEN'));
  });
}
