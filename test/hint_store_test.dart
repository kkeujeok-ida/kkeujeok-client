import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kkeujeok/storage/hint_store.dart';
import 'package:kkeujeok/ui/providers.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('a hint leaves for good once done, and stays gone', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    ProviderContainer make() => ProviderContainer(
      overrides: [hintStoreProvider.overrideWithValue(HintStore(prefs))],
    );
    final c = make();
    expect(c.read(hintsProvider), Hint.values.toSet());
    c.read(hintsProvider.notifier).done(Hint.penEdit);
    c.read(hintsProvider.notifier).done(Hint.library);
    const left = {Hint.editor, Hint.market};
    expect(c.read(hintsProvider), left);
    expect(make().read(hintsProvider), left); // after a restart
    c.read(hintsProvider.notifier).replayTutorials();
    expect(make().read(hintsProvider), tutorialHints);
  });
}
