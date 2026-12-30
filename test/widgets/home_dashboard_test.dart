// The Home tab's own blocks: the greeting before a name is typed, and the way
// to the Body screen once its card is hidden.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/l10n/app_localizations.dart';
import 'package:gym_app/models/body_settings.dart';
import 'package:gym_app/models/daily_habits.dart';
import 'package:gym_app/models/habit_definition.dart';
import 'package:gym_app/models/home_block.dart';
import 'package:gym_app/providers/body_provider.dart';
import 'package:gym_app/providers/user_provider.dart';
import 'package:gym_app/screens/body/body_labels.dart';
import 'package:gym_app/screens/home_screen.dart';
import 'package:gym_app/services/database_helper.dart';
import 'package:gym_app/theme/app_theme.dart';
import 'package:gym_app/widgets/hex_color_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:provider/provider.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  late Directory dir;
  late Database db;

  setUp(() async {
    dir = Directory.systemTemp.createTempSync('home_dashboard');
    db = await DatabaseHelper().openDatabaseAt(p.join(dir.path, 'a.db'));
    DatabaseHelper.setDatabaseForTesting(db);
  });

  tearDown(() async {
    DatabaseHelper.setDatabaseForTesting(null);
    await db.close();
    dir.deleteSync(recursive: true);
  });

  final it = lookupAppLocalizations(const Locale('it'));

  Future<void> pump(WidgetTester tester, UserProvider user, Widget home) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: user),
          ChangeNotifierProvider(create: (_) => BodyProvider()),
        ],
        child: MaterialApp(
          theme: AppTheme.light(),
          locale: const Locale('it'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: home,
        ),
      ),
    );
    await tester.pump();
  }

  /// Only the greeting and the quick actions show.
  Future<UserProvider> user(WidgetTester tester) async {
    final user = UserProvider();
    await tester.runAsync(() async {
      await user.initialize();
      await user.updateHomeLayout(
        HomeLayout(
          order: HomeBlock.values,
          hidden: {...HomeBlock.values}
            ..removeAll([HomeBlock.welcome, HomeBlock.quickActions]),
        ).encode(),
      );
    });
    return user;
  }

  testWidgets('nobody is called User', (tester) async {
    final lifter = await user(tester);
    await pump(tester, lifter, const DashboardTab());
    expect(find.text(it.homeWelcomeUnnamed), findsOneWidget);
    expect(find.textContaining('User'), findsNothing);

    await tester.runAsync(() => lifter.updateUserName('Ada'));
    await tester.pump();
    expect(find.text(it.homeWelcome('Ada')), findsOneWidget);
  });

  testWidgets('the Body screen has a tile while its card is hidden', (
    tester,
  ) async {
    final lifter = await user(tester);
    await pump(tester, lifter, const DashboardTab());
    expect(find.text(it.bodyTitle), findsOneWidget);
    expect(find.byTooltip(it.commonSettings), findsOneWidget);
  });

  testWidgets('a colour to pick is as wide as a finger and has a name', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    final lifter = await user(tester);
    await pump(
      tester,
      lifter,
      Builder(
        builder: (context) => TextButton(
          onPressed: () => showHexColorPicker(
            context,
            title: 'Colore',
            initialColor: presetColors.first,
          ),
          child: const Text('Apri'),
        ),
      ),
    );
    await tester.tap(find.text('Apri'));
    await tester.pumpAndSettle();
    for (final color in presetColors) {
      final swatch = find.bySemanticsLabel(formatHexColor(color));
      final size = tester.getSize(swatch);
      expect(size.width, greaterThanOrEqualTo(48));
      expect(size.height, greaterThanOrEqualTo(48));
      expect(
        tester.getSemantics(swatch),
        isSemantics(isButton: true, isSelected: color == presetColors.first),
      );
    }
    handle.dispose();
  });

  testWidgets('a habit is read with the unit of each number', (tester) async {
    final lifter = await user(tester);
    late List<String> read;
    await pump(
      tester,
      lifter,
      Builder(
        builder: (context) {
          read = [
            for (final settings in const [
              BodySettings(),
              BodySettings(waterUnit: WaterUnit.litre),
              BodySettings(waterUnit: WaterUnit.ml, glassMl: 330),
              BodySettings(waterUnit: WaterUnit.ounce),
              BodySettings(glassMl: 500),
            ])
              for (final glasses in [1.0, 8.0])
                HabitFormat(
                  context,
                  settings,
                ).full(HabitDefinition.ofCore(Habit.water), glasses),
            HabitFormat(
              context,
              const BodySettings(),
            ).full(HabitDefinition.ofCore(Habit.steps), 5200),
          ];
          return const SizedBox();
        },
      ),
    );
    expect(read, [
      '1 ${it.bodyHabitWaterUnit(1)}',
      '8 ${it.bodyHabitWaterUnit(8)}',
      // The separator is the app's own, which this test doesn't set.
      '0.25 l',
      '2 l',
      '250 ml',
      '2.000 ml',
      '8 fl oz',
      '68 fl oz',
      '0.5 ${it.bodyHabitWaterUnit(2)}',
      '4 ${it.bodyHabitWaterUnit(4)}',
      '5.200',
    ]);
  });
}
