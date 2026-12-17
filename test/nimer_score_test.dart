import 'package:flutter_test/flutter_test.dart';
import 'package:flauncher/widgets/nimer_family_tools.dart';

void main() {
  test('parses scoreboard and status', () {
    const json = '{"events":[{"competitions":[{"competitors":[{"team":{"abbreviation":"NYG"},"score":"21"},{"team":{"abbreviation":"PHI"},"score":"17"}],"status":{"type":{"shortDetail":"Final"}}}]}]}';
    final scores = NimerScore.parse(json);
    expect(scores.single.matchup, 'NYG  21  ·  PHI  17');
    expect(scores.single.status, 'Final');
  });
  test('handles no games', () {
    expect(NimerScore.parse('{"events":[]}'), isEmpty);
  });
  test('rejects invalid data', () {
    expect(() => NimerScore.parse('{}'), throwsFormatException);
  });
}
