import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/app/app_shell.dart';
import 'package:zenith/app/zenith_app.dart';
import 'package:zenith/dev/sample_stores.dart';
import 'package:zenith/domain/profile.dart';
import 'package:zenith/domain/stores.dart';
import 'package:zenith/features/first_start/first_start_page.dart';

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
}
