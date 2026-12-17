import 'package:flutter_test/flutter_test.dart';
import 'package:flauncher/models/app.dart';
import 'package:flauncher/widgets/nimer_dashboard.dart';

App app(String id, {bool hidden = false}) => App(packageName: id, name: id, version: '1', hidden: hidden);

void main() {
  test('home dock never fills with random system apps', () {
    final apps = [app('settings'), app('com.netflix.ninja'), app('com.google.android.youtube.tv')];
    expect(nimerFavorites(apps, nimerDefaultFavorites).map((a) => a.packageName), ['com.netflix.ninja', 'com.google.android.youtube.tv']);
  });
  test('dock respects order, hidden apps, deduplication and maximum eight', () {
    final ids = List.generate(10, (i) => 'app' + i.toString());
    final apps = ids.map((id) => app(id, hidden: id == 'app1')).toList();
    final result = nimerFavorites(apps, ['app9', 'app9', ...ids]);
    expect(result.length, 8);
    expect(result.first.packageName, 'app9');
    expect(result.any((a) => a.packageName == 'app1'), isFalse);
  });
}
