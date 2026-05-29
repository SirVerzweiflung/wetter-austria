import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:weather_austria/constants.dart';
import 'package:weather_austria/providers/providers.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('selectedPointProvider defaults to Vienna', () {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    expect(container.read(selectedPointProvider), kViennaPointId);
  });

  test('favouritesProvider starts with Vienna and can add/remove', () {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    final notifier = container.read(favouritesProvider.notifier);

    expect(container.read(favouritesProvider), [kViennaPointId]);
    notifier.toggle(101);
    expect(container.read(favouritesProvider), contains(101));
    notifier.toggle(101);
    expect(container.read(favouritesProvider), isNot(contains(101)));
  });
}
