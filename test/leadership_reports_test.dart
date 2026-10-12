// تقارير القيادة على ردود الخادم الحقيقية (erp16.dev، المدير): التقارير
// الستة، وتبديل نوع الرسم، والمرشّحات وما يُرسل منها، وبطاقة الملخص —
// كلها على عرض هاتف 360px حتى يظهر أي فيض.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:match_education/screens/staff/leadership_reports_screen.dart';
import 'package:match_education/theme/tokens.dart';
import 'package:match_education/widgets/report_charts.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'tour/harness.dart';

/// `leadership_reports.*` كما أعادها الخادم، دون الغلاف.
final Map<String, dynamic> leadershipLive =
    jsonDecode(File('test/tour/leadership_live.json').readAsStringSync())
        as Map<String, dynamic>;

Map<String, dynamic> _fixtures() => {...adminLive, ...leadershipLive};

/// «اليوم» في اللقطة: آخر يوم في فترة الفصل التي أعادها الخادم.
final _today = DateTime(2026, 9, 3);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadFonts);
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
  });

  /// هاتف ضيّق وطويل: كل البطاقات تُبنى فيُكشف أي فيض.
  void narrow(WidgetTester tester, {double height = 9000}) {
    tester.view.physicalSize = Size(360 * 3, height * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
  }

  Future<FakeServer> pumpScreen(
    WidgetTester tester, {
    String locale = 'ar',
    bool dark = false,
  }) async {
    final server = FakeServer(fixtures: _fixtures());
    final (api, app) = await admin(server);
    Widget screen = Scaffold(body: LeadershipReportsScreen(today: _today));
    if (dark) {
      screen = Theme(data: AppTheme.build(Brightness.dark), child: screen);
    }
    await tester.pumpWidget(host(api, app, screen, locale: locale));
    await tester.pumpAndSettle();
    return server;
  }

  /// يمرّر العنصر إلى الظاهر (عمودياً أو داخل شريط أفقي) ثم يضغطه.
  Future<void> tapKey(WidgetTester tester, String key) async {
    final f = find.byKey(ValueKey(key));
    await tester.ensureVisible(f.first);
    await tester.pumpAndSettle();
    await tester.tap(f.first);
  }

  /// يضغط كل زر نوع لكل رسم في الشاشة، ثم يضغط داخل الرسم.
  Future<void> cycleCharts(WidgetTester tester) async {
    for (final k in ChartKind.values) {
      final f = find.byKey(ValueKey('chart-kind-${k.name}'));
      for (var i = 0; i < f.evaluate().length; i++) {
        await tester.ensureVisible(f.at(i));
        await tester.pumpAndSettle();
        await tester.tap(f.at(i));
        await tester.pumpAndSettle();
      }
    }
    for (final key in ['chart-plot', 'chart-round', 'chart-row-0']) {
      final f = find.byKey(ValueKey(key));
      if (f.evaluate().isEmpty) continue;
      await tester.ensureVisible(f.first);
      await tester.pumpAndSettle();
      // الأعمدة الكثيرة تُمرَّر أفقياً: نضغط داخل الجزء الظاهر منها.
      final r = tester.getRect(f.first);
      final width =
          tester.view.physicalSize.width / tester.view.devicePixelRatio;
      await tester.tapAt(
        Offset(r.center.dx.clamp(24.0, width - 24), r.top + 40),
      );
      await tester.pumpAndSettle();
    }
  }

  testWidgets('marks report: KPIs, teachers without marks, chart', (
    tester,
  ) async {
    narrow(tester);
    final server = await pumpScreen(tester);
    expect(server.misses, isEmpty);
    expect(server.gets, contains('leadership_reports.options'));
    expect(server.gets, contains('leadership_reports.marks_completion'));

    expect(find.text('نسبة إدخال العلامات'), findsOneWidget);
    expect(find.text('21.6%'), findsOneWidget);
    expect(find.text('25 / 28'), findsOneWidget);
    // عشرة معلمين بلا أي علامة، كل منهم بالشعب التي تنقصه.
    expect(find.text('لم يُدخلوا علاماتهم بعد (10)'), findsOneWidget);
    expect(
      find.byKey(const ValueKey('no-marks-أ. كريم الحلبي')),
      findsOneWidget,
    );
    expect(find.text('الصف الثالث - أ — الأحياء'), findsWidgets);
    // العلامات تتبع الفصل: لا فترات جاهزة، والمرشّحان ظاهران.
    expect(find.byKey(const ValueKey('preset-last30')), findsNothing);
    expect(find.byKey(const ValueKey('pick-section')), findsOneWidget);
    expect(find.byKey(const ValueKey('pick-teacher')), findsOneWidget);

    // الرسم المكدّس: الضغط على صف يعرض تفصيله.
    await tapKey(tester, 'chart-row-0');
    await tester.pumpAndSettle();
    expect(find.text('مُدخلة: '), findsOneWidget);
    expect(find.text('ناقصة: '), findsOneWidget);

    await cycleCharts(tester);

    // غير المكتمل 27 من 28؛ «الكل» يضيف الشعبة المكتملة إلى التفصيل.
    expect(find.textContaining(RegExp('عرض الكل.*27')), findsOneWidget);
    await tapKey(tester, 'seg-false');
    await tester.pumpAndSettle();
    expect(find.textContaining(RegExp('عرض الكل.*28')), findsOneWidget);
    await shoot(tester, 'leadership-marks-ar');
  });

  testWidgets('all six reports render and switch chart types at 360px', (
    tester,
  ) async {
    narrow(tester);
    final server = await pumpScreen(tester);
    final expected = {
      'activity': ['معلمون نشطون', '7 / 18', 'معلم تجريبي'],
      'duty': ['حصص إشغال (نيابة)', 'لا إشغالات في هذه الفترة'],
      'attendance': ['نسبة الالتزام بأخذ الحضور', '1.6%', 'الصف الأول - د'],
      'logs': ['نسبة توثيق الحصص', 'أ. أحمد العبد الله'],
      'sections': ['مقارنة الشعب', '12.8%', '336'],
    };
    for (final MapEntry(key: report, value: texts) in expected.entries) {
      await tapKey(tester, 'report-$report');
      await tester.pumpAndSettle();
      for (final t in texts) {
        expect(find.text(t), findsWidgets, reason: '$report: $t');
      }
      await shoot(tester, 'leadership-$report-ar');
      await cycleCharts(tester);
    }
    expect(server.misses, isEmpty);
    for (final m in [
      'teacher_activity',
      'duty_cover',
      'attendance_compliance',
      'class_log_compliance',
      'section_overview',
    ]) {
      expect(server.gets, contains('leadership_reports.$m'));
    }
  });

  testWidgets('sections metric and grouping switch the chart', (tester) async {
    narrow(tester);
    await pumpScreen(tester);
    await tapKey(tester, 'report-sections');
    await tester.pumpAndSettle();
    // نسبة الغياب: لا حلقة (حصة نسبة من نسبة لا معنى لها).
    expect(find.byKey(const ValueKey('chart-kind-donut')), findsNothing);
    await tapKey(tester, 'seg-negative');
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('chart-kind-donut')), findsOneWidget);
    await tapKey(tester, 'seg-false');
    await tester.pumpAndSettle();
    await tapKey(tester, 'chart-kind-donut');
    await tester.pumpAndSettle();
    expect(find.text('المجموع'), findsWidgets);
  });

  testWidgets('filters reach the server, only where the report uses them', (
    tester,
  ) async {
    narrow(tester);
    final server = await pumpScreen(tester);

    await tapKey(tester, 'report-activity');
    await tester.pumpAndSettle();
    // النشاط لا يأخذ شعبة.
    expect(find.byKey(const ValueKey('pick-section')), findsNothing);

    await tapKey(tester, 'preset-last30');
    await tester.pumpAndSettle();
    expect(
      server.gets,
      contains(
        'leadership_reports.teacher_activity?date_from=2026-08-04&date_to=2026-09-03',
      ),
    );

    await tapKey(tester, 'preset-month');
    await tester.pumpAndSettle();
    expect(
      server.gets,
      contains(
        'leadership_reports.teacher_activity?date_from=2026-09-01&date_to=2026-09-03',
      ),
    );

    await tapKey(tester, 'pick-teacher');
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ListTile, 'أ. رانيا سمير'));
    await tester.pumpAndSettle();
    expect(
      server.gets,
      contains(
        'leadership_reports.teacher_activity?date_from=2026-09-01&date_to=2026-09-03&teacher=أ. رانيا سمير',
      ),
    );

    // الحضور لا يأخذ معلماً: يُحذف من الطلب بدل أن يُتجاهل.
    await tapKey(tester, 'report-attendance');
    await tester.pumpAndSettle();
    expect(
      server.gets.last,
      'leadership_reports.attendance_compliance?date_from=2026-09-01&date_to=2026-09-03',
    );

    await tapKey(tester, 'pick-section');
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ListTile, 'كل الصف الأول'));
    await tester.pumpAndSettle();
    expect(
      server.gets.last,
      'leadership_reports.attendance_compliance?date_from=2026-09-01&date_to=2026-09-03&program=الصف الأول',
    );

    await tapKey(tester, 'pick-section');
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ListTile, 'الصف الأول - ب'));
    await tester.pumpAndSettle();
    expect(
      server.gets.last,
      'leadership_reports.attendance_compliance?date_from=2026-09-01&date_to=2026-09-03&student_group=الصف الأول - ب',
    );

    await tester.tap(find.text('مسح المرشّحات'));
    await tester.pumpAndSettle();
    await tapKey(tester, 'preset-term');
    await tester.pumpAndSettle();
    // الفصل: لا تواريخ، فالخادم يأخذ الفصل حتى اليوم.
    expect(find.byKey(const ValueKey('pick-section')), findsOneWidget);
    expect(find.text('كل الشعب'), findsOneWidget);

    await tapKey(tester, 'preset-custom');
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('date-from')), findsOneWidget);
    expect(find.byKey(const ValueKey('date-to')), findsOneWidget);
    expect(
      server.gets.last,
      'leadership_reports.attendance_compliance?date_from=2026-03-03&date_to=2026-09-03',
    );
    expect(server.misses, isEmpty);
  });

  testWidgets('English, dark theme', (tester) async {
    narrow(tester);
    await pumpScreen(tester, locale: 'en', dark: true);
    expect(find.text('Marks entered'), findsOneWidget);
    expect(find.text('Entry by teacher'), findsOneWidget);
    await shoot(tester, 'leadership-marks-en-dark');
    await cycleCharts(tester);
    await tapKey(tester, 'report-activity');
    await tester.pumpAndSettle();
    expect(find.text('Active teachers'), findsOneWidget);
    await shoot(tester, 'leadership-activity-en-dark');
    await cycleCharts(tester);
  });

  testWidgets('summary card shows the summary and opens the reports', (
    tester,
  ) async {
    narrow(tester, height: 900);
    final server = FakeServer(fixtures: _fixtures());
    final (api, app) = await admin(server);
    var opened = 0;
    await tester.pumpWidget(
      host(
        api,
        app,
        Scaffold(
          body: ListView(
            padding: const EdgeInsets.all(18),
            children: [LeadershipSummaryCard(onOpen: () => opened++)],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(server.gets, contains('leadership_reports.summary'));
    expect(find.text('متابعة القيادة'), findsOneWidget);
    expect(find.text('21.6%'), findsOneWidget);
    expect(find.text('1.6%'), findsOneWidget);
    expect(find.text('10'), findsOneWidget); // معلمون بلا علامات
    expect(find.text('أ. كريم الحلبي'), findsOneWidget);
    expect(find.text('الصف الأول - د'), findsOneWidget);
    expect(find.text('لم يُدخل'), findsNWidgets(3));
    await shoot(tester, 'leadership-summary-ar');

    await tester.tap(find.text('كل التقارير'));
    await tester.pump();
    await tapKey(tester, 'leadership-summary');
    await tester.pump();
    expect(opened, 2);
  });

  group('ReportChart', () {
    Future<void> pumpChart(WidgetTester tester, ReportChart chart) async {
      final server = FakeServer(fixtures: _fixtures());
      final (api, app) = await admin(server);
      await tester.pumpWidget(
        host(
          api,
          app,
          Scaffold(
            body: ListView(
              padding: const EdgeInsets.all(18),
              children: [chart],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    final labels = [for (var i = 0; i < 40; i++) 'الصف التاسع - شعبة ${i + 1}'];
    List<double> values(int seed) => [
      for (var i = 0; i < 40; i++) ((i * 37 + seed * 11) % 50).toDouble(),
    ];

    testWidgets('40 categories × 3 series never overflow at 360px', (
      tester,
    ) async {
      narrow(tester, height: 2400);
      await pumpChart(
        tester,
        ReportChart(
          labels: labels,
          series: [
            ChartSeries('أ', values(1)),
            ChartSeries('ب', values(2)),
            ChartSeries('ج', values(3)),
          ],
          initial: ChartKind.bar,
        ),
      );
      // الأعمدة تتجاوز العرض فتُمرَّر داخل الرسم.
      expect(
        find.descendant(
          of: find.byType(ReportChart),
          matching: find.byType(SingleChildScrollView),
        ),
        findsOneWidget,
      );
      // في العربية يبدأ التمرير من اليمين (المحور في أقصاه): أول الفئات هناك.
      final plot = tester.getRect(find.byKey(const ValueKey('chart-plot')));
      await tester.tapAt(Offset(290, plot.top + 60));
      await tester.pumpAndSettle();
      expect(find.text('أ: '), findsWidgets);
      expect(find.text('الصف التاسع - شعبة 1'), findsOneWidget);
      await shoot(tester, 'leadership-chart-columns');
      await cycleCharts(tester);
      // الأشرطة الأفقية: 12 صفاً ثم «عرض الكل».
      await tapKey(tester, 'chart-kind-hbar');
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('chart-row-11')), findsOneWidget);
      expect(find.byKey(const ValueKey('chart-row-12')), findsNothing);
      await tester.tap(find.textContaining('عرض الكل'));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('chart-row-39')), findsOneWidget);
    });

    testWidgets('donut folds small slices into «أخرى» and reads on tap', (
      tester,
    ) async {
      narrow(tester, height: 1400);
      await pumpChart(
        tester,
        ReportChart(
          labels: labels.take(10).toList(),
          series: [ChartSeries('الحصص', values(4).take(10).toList())],
          initial: ChartKind.donut,
        ),
      );
      expect(find.text('أخرى'), findsOneWidget);
      // ست شرائح: خمس كبرى و«أخرى».
      expect(find.byKey(const ValueKey('chart-slice-5')), findsOneWidget);
      expect(find.byKey(const ValueKey('chart-slice-6')), findsNothing);
      final round = find.byKey(const ValueKey('chart-round'));
      final box = tester.getRect(round);
      await tester.tapAt(box.topCenter + const Offset(4, 14));
      await tester.pumpAndSettle();
      await shoot(tester, 'leadership-chart-donut');
      expect(find.text('المجموع'), findsNothing); // الوسط يعرض الشريحة
      await tapKey(tester, 'chart-kind-pie');
      await tester.pumpAndSettle();
    });

    testWidgets('all-zero data shows the empty note', (tester) async {
      narrow(tester, height: 800);
      await pumpChart(
        tester,
        const ReportChart(
          labels: ['أ', 'ب'],
          series: [
            ChartSeries('س', [0, 0]),
          ],
          emptyText: 'لا شيء',
        ),
      );
      expect(find.text('لا شيء'), findsOneWidget);
    });

    test('niceCeil rounds the axis up', () {
      expect(niceCeil(7), 8);
      expect(niceCeil(130), 150);
      expect(niceCeil(0), 1);
      expect(niceCeil(100), 100);
    });
  });
}
