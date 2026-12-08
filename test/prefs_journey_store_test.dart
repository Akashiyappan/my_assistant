import 'package:flutter_test/flutter_test.dart';
import 'package:my_assistant/src/core/journey.dart';
import 'package:my_assistant/src/platform/prefs_journey_store.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

void main() {
  setUp(() {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
  });

  const destination = Destination(name: 'Home', latitude: 1, longitude: 2);

  test('journey and last destination survive a new store', () async {
    final journey = Journey.start(destination, DateTime.utc(2026));
    await PrefsJourneyStore().save(journey);
    await PrefsJourneyStore().saveLastDestination(destination);

    final restored = await PrefsJourneyStore().load();
    expect(restored!.toJson(), journey.toJson());
    expect((await PrefsJourneyStore().loadLastDestination())!.name, 'Home');
  });

  test('a late save cannot revive a stopped journey', () async {
    final store = PrefsJourneyStore();
    final journey = Journey.start(destination, DateTime.utc(2026));
    await store.save(journey);
    await store.clear();
    await store.save(journey);
    expect(await store.load(), isNull);
  });
}
