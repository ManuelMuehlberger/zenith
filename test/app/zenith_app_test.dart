import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/app/app_shell.dart';
import 'package:zenith/app/zenith_app.dart';
import 'package:zenith/dev/sample_stores.dart';
import 'package:zenith/domain/appearance.dart';
import 'package:zenith/domain/profile.dart';
import 'package:zenith/domain/stores.dart';
import 'package:zenith/features/first_start/first_start_page.dart';
import 'package:zenith/theme/zenith_tokens.dart';
import 'package:zenith/ui/haptics.dart';
import 'package:zenith/ui/cover.dart';

/// The state before the first start: no profile yet.
class _NoProfile extends ChangeNotifier implements ProfileStore {
  @override
  Profile? profile;

  @override
  Profile get newProfile => const Profile(name: '');

  @override
  Future<void> save(Profile value) async {
    profile = value;
    notifyListeners();
  }

  @override
  Future<void> saveBodyWeight(double kg) async {}

  @override
  Future<Undo> changeBodyWeight(DateTime day, double? kg) async => () async {};
}

/// A page with something to lose.
class _Counter extends StatefulWidget {
  const _Counter();

  @override
  State<_Counter> createState() => _CounterState();
}

class _CounterState extends State<_Counter> {
  var _taps = 0;

  @override
  Widget build(BuildContext context) => Scaffold(
    body: GestureDetector(
      onTap: () => setState(() => _taps++),
      child: Text('$_taps'),
    ),
  );
}

void main() {
  testWidgets('shows the first start until a profile is saved', (tester) async {
    final sample = SampleStores();
    final profile = _NoProfile();
    await tester.pumpWidget(
      ZenithApp(
        stores: AppStores(
          profile: profile,
          exercises: sample.exercises,
          plans: sample.plans,
          session: sample.session,
          history: sample.history,
          insights: sample.insights,
          backup: sample.backup,
        ),
      ),
    );
    expect(find.byType(FirstStartPage), findsOneWidget);

    await profile.save(const Profile(name: 'Alex'));
    await tester.pumpAndSettle();

    expect(find.byType(FirstStartPage), findsNothing);
    expect(find.byType(AppShell), findsOneWidget);
  });

  testWidgets('tells every cover where the own pictures lie', (tester) async {
    final stores = SampleStores();
    await stores.plans.keepCoverPicture('/pictures/cover_a.jpg');
    await tester.pumpWidget(
      ZenithApp(
        stores: stores,
        home: const SizedBox(key: Key('home')),
      ),
    );

    expect(
      CoverFolder.pathOf(
        tester.element(find.byKey(const Key('home'))),
        'cover_a.jpg',
      ),
      '/pictures/cover_a.jpg',
    );
  });

  testWidgets('a new appearance counts at once and keeps the page', (
    tester,
  ) async {
    final stores = SampleStores();
    final navigator = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
      ZenithApp(
        stores: stores,
        navigatorKey: navigator,
        home: const SizedBox(),
      ),
    );
    unawaited(
      navigator.currentState!.push(
        MaterialPageRoute<void>(builder: (_) => const _Counter()),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('0'));
    await tester.pump();
    ZColors colors() => tester.element(find.text('1')).z;
    expect(colors(), ZColors.light);

    for (final (appearance, expected) in const [
      (Appearance.dark, ZColors.dark),
      (Appearance.light, ZColors.light),
    ]) {
      await stores.phone!.chooseAppearance(appearance);
      await tester.pump();
      expect(colors(), expected);
    }
  });

  testWidgets('"Vibrate on touch" counts at once', (tester) async {
    addTearDown(() => Haptics.on = true);
    final stores = SampleStores();
    await tester.pumpWidget(ZenithApp(stores: stores, home: const SizedBox()));
    expect(Haptics.on, isTrue);

    await stores.phone!.chooseVibration(false);
    await tester.pump();

    expect(Haptics.on, isFalse);
  });
}
