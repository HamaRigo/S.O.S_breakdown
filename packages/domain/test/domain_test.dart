import 'package:domain/domain.dart';
import 'package:test/test.dart';

void main() {
  test('every status round-trips through its wire name', () {
    for (final status in JobStatus.values) {
      expect(JobStatus.fromWireName(status.wireName), status);
    }
  });

  test('rejects an unknown status', () {
    expect(() => JobStatus.fromWireName('flying'), throwsFormatException);
  });
}
