import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:zenith/constants/app_constants.dart';
import 'package:zenith/models/user_data.dart';
import 'package:zenith/screens/edit_profile_screen.dart';
import 'package:zenith/services/dao/user_dao.dart';
import 'package:zenith/services/dao/weight_entry_dao.dart';
import 'package:zenith/services/user_service.dart';
import 'package:zenith/theme/app_theme.dart';

void main() {
  group('EditProfileScreen', () {
    setUp(() {
      UserService.instance.currentProfileForTesting = UserData(
        id: 'user-1',
        name: 'Taylor',
        birthdate: DateTime(1994, 5, 1),
        gender: Gender.female,
        units: Units.metric,
        weightHistory: [
          WeightEntry(timestamp: DateTime(2026, 5, 1), value: 61.4),
        ],
        createdAt: DateTime(2026, 1, 1),
        theme: 'system',
      );
    });

    tearDown(() {
      UserService.instance.resetForTesting();
    });

    testWidgets('shows stored gender in the personal information section', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(theme: AppTheme.light, home: const EditProfileScreen()),
      );
      await tester.pumpAndSettle();

      expect(find.text('Personal Information'), findsOneWidget);
      expect(find.text('Gender'), findsOneWidget);
      expect(find.text('Female'), findsOneWidget);
      expect(find.byType(BackdropFilter), findsNothing);
    });

    group('saving', () {
      late _FakeUserDao users;

      setUp(() {
        // The feed cache is cleared when the profile changes.
        SharedPreferences.setMockInitialValues({});
        users = _FakeUserDao();
        UserService(userDao: users, weightEntryDao: _FakeWeightEntryDao(users));
      });
      tearDown(UserService.new);

      Future<void> open(WidgetTester tester) async {
        await tester.pumpWidget(
          MaterialApp(theme: AppTheme.light, home: const EditProfileScreen()),
        );
        await tester.pumpAndSettle();
      }

      Future<UserData> edit(
        WidgetTester tester,
        String label,
        String text,
      ) async {
        await open(tester);
        await tester.enterText(
          find.descendant(
            of: find
                .ancestor(of: find.text(label), matching: find.byType(Column))
                .first,
            matching: find.byType(CupertinoTextField),
          ),
          text,
        );
        await tester.pump();
        await tester.tap(find.text('Save'));
        await tester.pump();
        await tester.pump(const Duration(seconds: 5));
        return users.saved!;
      }

      testWidgets('a new name changes neither weight nor birthdate', (
        tester,
      ) async {
        final saved = await edit(tester, 'Name', 'Alex');

        expect(saved.name, 'Alex');
        expect(saved.birthdate, DateTime(1994, 5, 1));
        expect(saved.weightHistory.map((entry) => entry.value), [61.4]);
      });

      testWidgets('a new weight adds an entry', (tester) async {
        final saved = await edit(tester, 'Weight (kg)', '62');

        expect(saved.weightHistory.map((entry) => entry.value), [61.4, 62]);
      });

      testWidgets('a weight typed in pounds is stored in kilograms', (
        tester,
      ) async {
        UserService.instance.currentProfileForTesting = UserService
            .instance
            .currentProfile!
            .copyWith(units: Units.imperial);

        final saved = await edit(tester, 'Weight (lbs)', '150');

        expect(saved.weightHistory.map((entry) => entry.value), [
          61.4,
          150 * 0.45359237,
        ]);
      });

      testWidgets('units can be switched without any weight', (tester) async {
        UserService.instance.currentProfileForTesting = UserService
            .instance
            .currentProfile!
            .copyWith(weightHistory: const []);
        await open(tester);

        await tester.ensureVisible(find.text('lbs'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('lbs'));
        await tester.pump();
        await tester.pump(const Duration(seconds: 5));

        expect(users.saved!.units, Units.imperial);
        expect(tester.takeException(), isNull);
        expect(find.text('Weight (lbs)'), findsOneWidget);
      });
    });
  });
}

class _FakeUserDao extends UserDao {
  UserData? saved;

  @override
  Future<void> saveWithWeightHistory(UserData user) async => saved = user;
}

class _FakeWeightEntryDao extends WeightEntryDao {
  _FakeWeightEntryDao(this._users);

  final _FakeUserDao _users;

  @override
  Future<List<WeightEntry>> getWeightEntriesByUserId(String userId) async =>
      _users.saved!.weightHistory;
}
