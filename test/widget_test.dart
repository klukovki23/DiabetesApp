import 'package:diabetes_app/encouragement.dart';
import 'package:diabetes_app/glucose_insights.dart';
import 'package:diabetes_app/health_data.dart';
import 'package:diabetes_app/main.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  test('Rotates through 24 different encouragement messages', () {
    final first = DateTime.utc(2026, 12, 3);
    final messages = List.generate(
      24,
      (day) => encouragementForDay(first.add(Duration(days: day))),
    );
    expect(messages.toSet(), hasLength(24));
    expect(
      encouragementForDay(first.add(const Duration(hours: 12))),
      messages.first,
    );
    expect(
      encouragementForDay(first.add(const Duration(days: 24))),
      messages.first,
    );
  });

  test('Acknowledgements distinguish changed readings and lab notices', () {
    const range = GlucoseRange(3.9, 10);
    final timestamp = DateTime.utc(2026, 12, 3, 8);
    final day = GlucoseDay([Reading('same-id', timestamp, 3.8, false)], range);
    final acknowledged = day.unreadNotices({}).keys;
    expect(day.unreadNotices(acknowledged).count, 0);
    expect(day.unreadNotices(acknowledged, isLab: true).count, 1);
    expect(
      GlucoseDay([
        Reading('same-id', timestamp, 3.7, false),
      ], range).unreadNotices(acknowledged).count,
      1,
    );
    expect(day.warningCount, 1);
  });

  test('Counts consecutive logging days and uses inclusive target bounds', () {
    final today = DateTime(2026, 12, 3);
    final readings = [
      Reading('earlier', DateTime(2026, 11, 29, 8), 4, false),
      Reading('first', DateTime(2026, 12, 1, 8), 3.8, false),
      Reading('second', DateTime(2026, 12, 2, 8), 3.9, false),
      Reading('third', DateTime(2026, 12, 2, 9), 10, false),
      Reading('fourth', DateTime(2026, 12, 2, 10), 10.1, false),
      Reading('future', DateTime(2026, 12, 4, 8), 4, false),
    ];
    expect(measurementStreaks(readings, today), (current: 2, best: 2));
    expect(measurementStreaks(readings, DateTime(2026, 12, 8)), (
      current: 0,
      best: 2,
    ));
    final summary = GlucoseDay(
      readings.sublist(1, 5),
      const GlucoseRange(3.9, 10),
    );
    expect(summary.inRange, 2);
    expect(summary.below.single.id, 'first');
    expect(summary.above.single.id, 'fourth');
    expect(summary.tip, contains('sekä tavoitealueen ala- että yläpuolella'));
  });

  testWidgets('Opens glucose first and shows recorded warnings in a dialog', (
    tester,
  ) async {
    final now = DateTime.now();
    final day = DateTime(now.year, now.month, now.day, 8);
    final data = HealthData(
      readings: {
        'low': Reading('low', day, 3.8, false),
        'high': Reading('high', day.add(const Duration(hours: 1)), 10.1, false),
      },
    );
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(
      DeviceStore.channel,
      (_) async => data.encode(),
    );
    addTearDown(
      () => messenger.setMockMethodCallHandler(DeviceStore.channel, null),
    );
    await tester.pumpWidget(const DiabetesApp());
    await tester.pumpAndSettle();
    expect(find.text('GlucoseBuddy'), findsOneWidget);
    expect(
      tester.getCenter(find.text('Seuranta')).dx,
      lessThan(tester.getCenter(find.text('Päiväkirja')).dx),
    );
    expect(
      tester.getCenter(find.text('Päiväkirja')).dx,
      lessThan(tester.getCenter(find.text('Profiili')).dx),
    );
    await tester.tap(find.byTooltip('Ilmoitukset ja huomautukset'));
    await tester.pumpAndSettle();
    expect(find.text('Tavoitealueen alapuolella'), findsOneWidget);
    expect(find.text('Tavoitealueen yläpuolella'), findsOneWidget);
    await tester.tap(find.text('Sulje'));
    await tester.pumpAndSettle();
    final tip = find.text('Päivän vinkki');
    final chart = find.text('Päivän glukoosi');
    expect(tester.getTopLeft(tip).dy, lessThan(tester.getTopLeft(chart).dy));
    await tester.tap(find.text('Näytä merkit'));
    await tester.pumpAndSettle();
    expect(find.text('Seuraava merkki: 3 pv'), findsOneWidget);
    expect(find.text('Mittausputki · 1 pv'), findsOneWidget);
    await tester.tap(find.text('Piilota merkit'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Katkoviiva: yli 30 min mittausten välissä'),
      150,
    );
  });

  testWidgets(
    'Acknowledges the selected day and keeps notices hidden after reopening',
    (tester) async {
      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day, 8);
      final earlier = DateTime(today.year, today.month, today.day - 1, 8);
      var file = HealthData(
        readings: {
          'low': Reading('low', today, 3.8, false),
          'high': Reading(
            'high',
            today.add(const Duration(hours: 1)),
            10.1,
            false,
          ),
          'other-day': Reading('other-day', earlier, 3.5, false),
        },
      ).encode();
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(DeviceStore.channel, (call) async {
        switch (call.method) {
          case 'load':
            return file;
          case 'save':
            file = call.arguments as String;
            return null;
          default:
            throw MissingPluginException();
        }
      });
      addTearDown(
        () => messenger.setMockMethodCallHandler(DeviceStore.channel, null),
      );
      final bell = find.byTooltip('Ilmoitukset ja huomautukset');
      final badge = find.byType(Badge);
      final semantics = tester.ensureSemantics();
      try {
        await tester.pumpWidget(const DiabetesApp());
        await tester.pumpAndSettle();
        final bellSemantics = tester
            .getSemantics(find.byType(GlucoseNoticeButton))
            .getSemanticsData();
        expect(bellSemantics.label, contains('Ilmoitukset ja huomautukset'));
        expect(bellSemantics.value, '2 lukematonta ilmoitusta');
      } finally {
        semantics.dispose();
      }
      await tester.tap(bell);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Sulje'));
      await tester.pumpAndSettle();
      expect(tester.widget<Badge>(badge).isLabelVisible, isTrue);
      await tester.tap(bell);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Merkitse luetuiksi'));
      await tester.pumpAndSettle();
      expect(tester.widget<Badge>(badge).isLabelVisible, isFalse);
      final saved = HealthData.decode(file);
      expect(saved.acknowledgedGlucoseNotices, hasLength(2));
      expect(saved.readings, hasLength(3));
      expect(
        HealthData.decode(saved.encode(transfer: true))
            .acknowledgedGlucoseNotices,
        isEmpty,
      );

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpWidget(const DiabetesApp());
      await tester.pumpAndSettle();
      await tester.tap(bell);
      await tester.pumpAndSettle();
      expect(
        find.text('Valitulle päivälle ei ole lukemattomia ilmoituksia.'),
        findsOneWidget,
      );
      expect(find.text('Tavoitealueen alapuolella'), findsNothing);
      expect(find.text('Merkitse luetuiksi'), findsNothing);
      await tester.tap(find.text('Sulje'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Edellinen päivä'));
      await tester.pumpAndSettle();
      await tester.tap(bell);
      await tester.pumpAndSettle();
      expect(find.text('Tavoitealueen alapuolella'), findsOneWidget);
    },
  );

  testWidgets(
    'Imports Samsung values without overwriting manual diary entries',
    (tester) async {
      final now = DateTime.now();
      final day = dayKey(now);
      final manual = DiaryEntry(day, DiarySection.health, {
        'Pulssi': '74',
      }, now);
      var file = HealthData(entries: {manual.key: manual}).encode();
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(DeviceStore.channel, (call) async {
        switch (call.method) {
          case 'load':
            return file;
          case 'readSamsungDay':
            expect(call.arguments, day);
            return {
              'Pulssi': '70',
              'Ateria': '1 ruokailumerkintä',
              samsungStepsField: '8420',
            };
          case 'save':
            file = call.arguments as String;
            return null;
          default:
            throw MissingPluginException();
        }
      });
      addTearDown(
        () => messenger.setMockMethodCallHandler(DeviceStore.channel, null),
      );
      await tester.pumpWidget(const DiabetesApp());
      await tester.pumpAndSettle();
      await tester.tap(find.text('Päiväkirja').first);
      await tester.pumpAndSettle();
      final button = find.text('Tuo päivä Samsung Healthista');
      await tester.scrollUntilVisible(button, 150);
      await tester.tap(button);
      await tester.pumpAndSettle();
      final data = HealthData.decode(file);
      final transferred = HealthData.decode(data.encode(transfer: true));
      expect(data.entries[manual.key]?.values['Pulssi'], '74');
      expect(transferred.samsungEntries[manual.key]?.values['Pulssi'], '70');
      expect(
        transferred.samsungEntries['$day/meals']?.values['Ateria'],
        '1 ruokailumerkintä',
      );
      expect(
        transferred.samsungEntries['$day/activity']?.values[samsungStepsField],
        '8420',
      );
      await tester.drag(find.byType(ListView), const Offset(0, 600));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Liikunta'));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(find.text('Päivän askeleet'), 150);
      expect(
        find.textContaining(RegExp(r'^8[\s\u00a0\u202f]420$')),
        findsOneWidget,
      );
    },
  );

  testWidgets('Saves Finnish decimal input and reloads the measurement', (
    tester,
  ) async {
    String? saved;
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(DeviceStore.channel, (call) async {
      switch (call.method) {
        case 'load':
          return saved;
        case 'save':
          saved = call.arguments as String;
          return null;
        default:
          throw MissingPluginException();
      }
    });
    addTearDown(
      () => messenger.setMockMethodCallHandler(DeviceStore.channel, null),
    );

    await tester.pumpWidget(const DiabetesApp());
    await tester.pumpAndSettle();
    expect(find.text('Ei glukoosiarvoja tälle päivälle'), findsOneWidget);

    final addReading = find.text('Lisää glukoosiarvo');
    await tester.scrollUntilVisible(addReading, 120);
    await tester.pumpAndSettle();
    await tester.tap(addReading);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField), '6,2');
    await tester.tap(find.text('Tallenna'));
    await tester.pumpAndSettle();
    expect(HealthData.decode(saved!).readings.values.single.value, 6.2);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpWidget(const DiabetesApp());
    await tester.pumpAndSettle();
    expect(find.textContaining('Viimeisin mittaus'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'Profile shows a bank sign-in preview without credential fields',
    (tester) async {
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(
        DeviceStore.channel,
        (_) async => null,
      );
      addTearDown(
        () => messenger.setMockMethodCallHandler(DeviceStore.channel, null),
      );
      await tester.pumpWidget(const DiabetesApp());
      await tester.pumpAndSettle();
      await tester.tap(find.text('Profiili'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Kirjaudu pankkitunnuksilla'));
      await tester.pumpAndSettle();
      expect(find.text('Pankkitunnistautuminen'), findsOneWidget);
      expect(find.byType(TextField), findsNothing);
    },
  );

  for (final (section, field, button, first, second) in [
    (
      DiarySection.meals,
      'Ateria',
      'Valitse ruoat listasta',
      'Kaurapuuro',
      'Ruisleipä',
    ),
    (
      DiarySection.activity,
      'Liikuntalaji',
      'Valitse aktiviteetit listasta',
      'Jooga',
      'Pyöräily',
    ),
  ]) {
    testWidgets(
      'Searches and saves multiple ${section.name} options alongside existing text',
      (tester) async {
        final now = DateTime.now();
        const custom = 'Oma aiempi kirjaus, vapaa teksti';
        final diaryEntry = DiaryEntry(dayKey(now), section, {
          field: custom,
        }, now);
        var file = HealthData(entries: {diaryEntry.key: diaryEntry}).encode();
        final messenger =
            TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
        messenger.setMockMethodCallHandler(DeviceStore.channel, (call) async {
          switch (call.method) {
            case 'load':
              return file;
            case 'save':
              file = call.arguments as String;
              return null;
            default:
              throw MissingPluginException();
          }
        });
        addTearDown(
          () => messenger.setMockMethodCallHandler(DeviceStore.channel, null),
        );
        await tester.pumpWidget(const DiabetesApp());
        await tester.pumpAndSettle();
        await tester.tap(find.text('Päiväkirja').first);
        await tester.pumpAndSettle();
        await tester.tap(find.text(section.label));
        await tester.pumpAndSettle();
        final edit = find.byTooltip('Muokkaa merkintää');
        await tester.scrollUntilVisible(edit, 130);
        await tester.pumpAndSettle();
        await tester.tap(edit);
        await tester.pumpAndSettle();
        await tester.tap(find.text(button));
        await tester.pumpAndSettle();
        final search = find.descendant(
          of: find.byType(BottomSheet),
          matching: find.byType(TextField),
        );
        for (final option in [first, second]) {
          await tester.enterText(search, option);
          await tester.pumpAndSettle();
          await tester.tap(find.widgetWithText(CheckboxListTile, option));
          await tester.pumpAndSettle();
        }
        await tester.tap(find.text('Käytä valintoja (2)'));
        await tester.pumpAndSettle();
        final save = find.text('Tallenna');
        await tester.scrollUntilVisible(
          save,
          130,
          scrollable: find
              .descendant(
                of: find.byType(Form),
                matching: find.byType(Scrollable),
              )
              .first,
        );
        await tester.pumpAndSettle();
        await tester.tap(save);
        await tester.pumpAndSettle();
        expect(
          HealthData.decode(file).entries[diaryEntry.key]?.values[field],
          [custom, first, second].join('\n'),
        );
      },
    );
  }

  testWidgets('Diary navigation works at a narrow width with larger text', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 650);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(DeviceStore.channel, (_) async => null);
    addTearDown(
      () => messenger.setMockMethodCallHandler(DeviceStore.channel, null),
    );

    await tester.pumpWidget(const DiabetesApp());
    await tester.pumpAndSettle();
    final diary = find.text('Päiväkirja').first;
    await tester.ensureVisible(diary);
    await tester.pumpAndSettle();
    await tester.tap(diary);
    await tester.pumpAndSettle();
    final meals = find.text('Ruokailu');
    await tester.ensureVisible(meals);
    await tester.pumpAndSettle();
    await tester.tap(meals);
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Ateria'),
      150,
      scrollable: find
          .byWidgetPredicate(
            (widget) =>
                widget is Scrollable &&
                widget.axisDirection == AxisDirection.down,
          )
          .first,
    );
    expect(find.text('Ateria'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  test('CSV uses explicit units and rejects invalid timestamps', () {
    final result = parseGlucoseCsv(
      'timestamp;glucose_mmol_l\r\n'
      '2026-12-03T07:45:00Z;"6,2"\r\n'
      '2026-12-03T07:45:00Z;6.2\r\n'
      '2026-02-31T08:00:00Z;5.5\r\n'
      '2026-12-03T09:45:00+02:99;5.5\r\n',
    );
    expect(result.readings.values.single.value, 6.2);
    expect(
      result.readings.values.single.time,
      DateTime.utc(2026, 12, 3, 7, 45),
    );
    expect(result.skipped, 2);
    expect(
      () => parseGlucoseCsv('timestamp,glucose_mg_dl'),
      throwsFormatException,
    );
    expect(
      () => parseGlucoseCsv('timestamp,High Glucose Threshold mmol/L'),
      throwsFormatException,
    );
  });

  test('Reads LibreView-style metadata and historical and scan columns', () {
    final result = parseGlucoseCsv(
      'Glucose Data,Generated by LibreView\n'
      'Device,Serial Number,Device Timestamp,Record Type,Historic Glucose mmol/L,Scan Glucose mmol/L\n'
      'Sensor,123,3.12.2026 9:45,0,6.2,\n'
      'Sensor,123,3.12.2026 9:50,1,,6.5\n',
    );
    expect(result.readings.values.map((reading) => reading.value), [6.2, 6.5]);
    expect(result.skipped, 0);
  });

  test('Transfers health entries without including profile data', () {
    final day = DateTime.utc(2026, 12, 3);
    final newEntry = DiaryEntry('2026-12-03', DiarySection.health, {
      'Pulssi': '72',
    }, day);
    final data = HealthData(
      name: 'Testikäyttäjä',
      phone: '0401234567',
      dark: true,
      entries: {newEntry.key: newEntry},
    );
    final transferable = HealthData.decode(data.encode(transfer: true));
    final newer = DiaryEntry(newEntry.day, newEntry.section, {
      'Pulssi': '80',
    }, day.add(const Duration(hours: 1)));
    final device = HealthData(name: 'Oma nimi', entries: {newer.key: newer});
    expect(transferable.name, isEmpty);
    expect(transferable.phone, isEmpty);
    expect(transferable.dark, isFalse);
    expect(device.merge(transferable).name, 'Oma nimi');
    expect(
      device.merge(transferable).entries.values.single.values['Pulssi'],
      '80',
    );
  });
}
