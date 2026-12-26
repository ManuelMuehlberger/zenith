import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/app/app_shell.dart';
import 'package:zenith/app/zenith_app.dart';
import 'package:zenith/dev/sample_stores.dart';
import 'package:zenith/domain/profile.dart';
import 'package:zenith/domain/stores.dart';
import 'package:zenith/features/first_start/first_start_page.dart';
import 'package:zenith/theme/zenith_theme.dart';
import 'package:zenith/ui/cover.dart';

/// The state before the first start: no profile yet.
class _NoProfile extends ChangeNotifier implements ProfileStore {
  @override
  Profile? profile;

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

  testWidgets('has dark icons in both bars of the system', (tester) async {
    await tester.pumpWidget(ZenithApp(stores: SampleStores()));

    final bars = tester.widget<AnnotatedRegion<SystemUiOverlayStyle>>(
      find.byType(AnnotatedRegion<SystemUiOverlayStyle>).first,
    );
    expect(bars.value, zenithBars);
    expect(bars.value.statusBarIconBrightness, Brightness.dark);
    expect(bars.value.systemNavigationBarIconBrightness, Brightness.dark);
  });
}
