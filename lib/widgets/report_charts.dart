import 'dart:math' as math;

import 'package:flutter/material.dart' hide Text;

import '../l10n/strings.dart';
import '../models/json.dart';
import '../theme/tokens.dart';
import 'bidi_text.dart';

/// رسم واحد لكل التقارير، يختار القارئ نوعه — نسخة الهاتف من
/// `src/components/reports/report-chart.tsx` في الويب، مرسومة باليد بلا حزم.
///
/// الصفوف نفسها تُقرأ أشرطةً (من الأبعد؟)، أو خطاً (كيف تحرّك الأمر؟)، أو
/// حلقةً (حصة كل جزء)، فيعطي التقرير نوعاً مبدئياً ويبدّله القارئ. البطاقات
/// تحت الرسم هي العرض الدقيق؛ الرسم لرؤية الشكل.
///
/// الألوان لوحة فئوية مفحوصة لعمى الألوان (أداة dataviz، الأزواج المتجاورة)،
/// لكل خانة درجة للفاتح وأخرى للداكن، وتُسند بالترتيب نفسه دائماً فتحتفظ
/// السلسلة بلونها حين يتغيّر النوع. في العربية تبدأ الفئات من اليمين وتنمو
/// الأشرطة يساراً.
enum ChartKind {
  hbar(L('أشرطة', 'Bars'), Icons.segment_rounded),
  stacked(L('مكدّس', 'Stacked'), Icons.stacked_bar_chart_rounded),
  bar(L('أعمدة', 'Columns'), Icons.bar_chart_rounded),
  line(L('خطي', 'Line'), Icons.show_chart_rounded),
  area(L('مساحي', 'Area'), Icons.area_chart_rounded),
  donut(L('حلقي', 'Donut'), Icons.donut_large_rounded),
  pie(L('دائري', 'Pie'), Icons.pie_chart_rounded);

  const ChartKind(this.label, this.icon);
  final L label;
  final IconData icon;

  bool get isRound => this == donut || this == pie;
  bool get isRows => this == hbar || this == stacked;
}

/// سلسلة أرقام بمحاذاة الفئات، باسمها المعروض.
class ChartSeries {
  const ChartSeries(this.label, this.values);

  final String label;
  final List<double> values;

  double at(int i) => i < values.length ? values[i] : 0;
}

/// اللوحة الفئوية: ست خانات تجتاز فحص dataviz على سطح البطاقة في الوضعين
/// (أسوأ فرق CVD بين متجاورين 9.1 فاتح / 8.4 داكن، والرؤية العادية ≥ 19).
/// ثلاث خانات فاتحة دون 3:1 على الأبيض، فالقيم تُكتب بجانب الأشرطة وتُعرض
/// بالضغط، والبطاقات تحت الرسم تحمل الأرقام كلها.
class ChartPalette {
  static const light = [
    Color(0xFF2A78D6), // أزرق
    Color(0xFFEB6834), // برتقالي
    Color(0xFF1BAF7A), // فيروزي
    Color(0xFFEDA100), // أصفر
    Color(0xFFE87BA4), // وردي
    Color(0xFF008300), // أخضر
  ];
  static const dark = [
    Color(0xFF3987E5),
    Color(0xFFD95926),
    Color(0xFF199E70),
    Color(0xFFC98500),
    Color(0xFFD55181),
    Color(0xFF008300),
  ];

  /// «أخرى» ليست فئة بذاتها فلا لون لها.
  static const otherLight = Color(0xFF8A8A86);
  static const otherDark = Color(0xFF77766F);

  static bool _dark(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark;

  /// لون الخانة [slot]؛ ما بعد السادسة رمادي «أخرى» لا لون مولَّد.
  static Color of(BuildContext context, int slot) {
    final p = _dark(context) ? dark : light;
    return slot >= 0 && slot < p.length ? p[slot] : other(context);
  }

  static Color other(BuildContext context) =>
      _dark(context) ? otherDark : otherLight;
}

/// القيمة للعرض: «12.5%» أو «7».
String chartValue(double v, [String suffix = '']) =>
    '${fmtNum(v, digits: 1)}$suffix';

/// سقف المحور وعدد خطوطه: خطوة «مستديرة» (1، 2، 2.5، 5 × 10ⁿ) بين خط
/// وخمسة خطوط — 144 ← 150 بخطوة 50، و7 ← 8 بخطوة 2، و100% ← خطوة 25.
({double max, int ticks}) niceAxis(double v, {double? fixed}) {
  if (fixed != null && fixed > 0) return (max: fixed, ticks: 4);
  if (v <= 0 || v.isNaN || v.isInfinite) return (max: 1, ticks: 4);
  var mag = math.pow(10, (math.log(v / 5) / math.ln10).floor()).toDouble();
  while (true) {
    for (final f in const [1.0, 2.0, 2.5, 5.0]) {
      final step = f * mag;
      final n = math.max(1, (v / step - 1e-9).ceil());
      if (n <= 5) return (max: n * step, ticks: n);
    }
    mag *= 10;
  }
}

/// أقرب سقف «مستدير» للمحور: 7 ← 8، 130 ← 150.
double niceCeil(double v) => niceAxis(v).max;

/// الرسم مع مبدّل النوع ومفتاحه.
///
/// [labels] أسماء الفئات (معلم، شعبة، يوم) و[series] أرقامها بالترتيب نفسه.
/// «مكدّس» لا يُعرض إلا لأكثر من سلسلة، و«حلقي/دائري» لسلسلة واحدة.
class ReportChart extends StatefulWidget {
  const ReportChart({
    super.key,
    required this.labels,
    required this.series,
    this.kinds = ChartKind.values,
    this.initial = ChartKind.bar,
    this.suffix = '',
    this.domainMax,
    this.height = 200,
    this.memoryKey,
    this.caption,
    this.emptyText,
    this.rowLimit = 12,
    this.maxSlices = 6,
  });

  final List<String> labels;
  final List<ChartSeries> series;

  /// الأنواع المعروضة على القارئ.
  final List<ChartKind> kinds;
  final ChartKind initial;

  /// يُلحق بالقيم: «%» للنسب.
  final String suffix;

  /// يثبّت سقف المحور (100 للنسب).
  final double? domainMax;

  /// ارتفاع منطقة الرسم للأعمدة والخط والحلقة.
  final double height;

  /// يتذكّر اختيار القارئ لهذا الرسم ما دام التطبيق مفتوحاً.
  final String? memoryKey;

  /// يُعرض فوق الرسم (مُبدّل المقياس مثلاً).
  final Widget? caption;
  final String? emptyText;

  /// الأشرطة الأفقية تعرض هذا العدد ثم «عرض الكل».
  final int rowLimit;

  /// الحلقة تُبقي أكبر الشرائح وتجمع الباقي في «أخرى».
  final int maxSlices;

  /// عمود رقمي من صفوف الخادم.
  static List<double> column(List<Map<String, dynamic>> rows, String key) => [
    for (final r in rows) r.dbl(key),
  ];

  @override
  State<ReportChart> createState() => _ReportChartState();
}

class _ReportChartState extends State<ReportChart> {
  static final _memory = <String, ChartKind>{};

  late ChartKind _kind =
      (widget.memoryKey == null ? null : _memory[widget.memoryKey]) ??
      widget.initial;
  int? _selected;
  bool _showAll = false;

  List<ChartKind> get _offered {
    final n = widget.series.length;
    final out = widget.kinds.where((k) {
      if (k == ChartKind.stacked) return n > 1;
      if (k.isRound) return n == 1;
      return true;
    }).toList();
    return out.isEmpty ? const [ChartKind.bar] : out;
  }

  ChartKind get _active {
    final offered = _offered;
    if (offered.contains(_kind)) return _kind;
    if (offered.contains(widget.initial)) return widget.initial;
    return offered.first;
  }

  @override
  void didUpdateWidget(covariant ReportChart old) {
    super.didUpdateWidget(old);
    if (_selected != null && _selected! >= widget.labels.length) {
      _selected = null;
    }
  }

  void _choose(ChartKind k) {
    setState(() {
      _kind = k;
      _selected = null;
      if (widget.memoryKey != null) _memory[widget.memoryKey!] = k;
    });
  }

  void _select(int? i) =>
      setState(() => _selected = (i == null || i == _selected) ? null : i);

  bool get _empty =>
      widget.labels.isEmpty ||
      widget.series.every((s) => s.values.every((v) => v == 0));

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final active = _active;
    final offered = _offered;
    final colors = [
      for (var i = 0; i < widget.series.length; i++)
        ChartPalette.of(context, i),
    ];

    Widget body;
    if (_empty) {
      body = Container(
        height: 90,
        alignment: Alignment.center,
        child: Text(
          widget.emptyText ??
              L('لا توجد بيانات للرسم', 'Nothing to chart').of(context),
          style: TextStyle(fontSize: 12, color: c.muted),
        ),
      );
    } else if (active.isRows) {
      body = _RowBars(
        labels: widget.labels,
        series: widget.series,
        colors: colors,
        stacked: active == ChartKind.stacked,
        suffix: widget.suffix,
        domainMax: widget.domainMax,
        limit: _showAll ? null : widget.rowLimit,
        selected: _selected,
        onSelect: _select,
        onToggleAll: () => setState(() => _showAll = !_showAll),
      );
    } else if (active.isRound) {
      body = _Round(
        labels: widget.labels,
        values: widget.series.first.values,
        donut: active == ChartKind.donut,
        suffix: widget.suffix,
        size: math.min(widget.height, 200),
        maxSlices: widget.maxSlices,
        selected: _selected,
        onSelect: _select,
      );
    } else {
      body = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _Readout(
            label: _selected == null ? null : widget.labels[_selected!],
            items: [
              if (_selected != null)
                for (final (i, s) in widget.series.indexed)
                  (
                    colors[i],
                    s.label,
                    chartValue(s.at(_selected!), widget.suffix),
                  ),
            ],
          ),
          const SizedBox(height: 6),
          _Cartesian(
            labels: widget.labels,
            series: widget.series,
            colors: colors,
            kind: active,
            suffix: widget.suffix,
            domainMax: widget.domainMax,
            height: widget.height,
            selected: _selected,
            onSelect: (i) => setState(() => _selected = i),
            onTap: _select,
          ),
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (widget.caption != null) ...[
          widget.caption!,
          const SizedBox(height: 8),
        ],
        Row(
          children: [
            Expanded(
              child: widget.series.length > 1 && !active.isRound && !_empty
                  ? _Legend(
                      items: [
                        for (final (i, s) in widget.series.indexed)
                          (colors[i], s.label),
                      ],
                      line:
                          active == ChartKind.line || active == ChartKind.area,
                    )
                  : const SizedBox.shrink(),
            ),
            if (offered.length > 1) ...[
              const SizedBox(width: 8),
              _KindSwitch(kinds: offered, value: active, onChanged: _choose),
            ],
          ],
        ),
        const SizedBox(height: 10),
        body,
      ],
    );
  }
}

// ------------------------------------------------------------ مبدّل النوع

class _KindSwitch extends StatelessWidget {
  const _KindSwitch({
    required this.kinds,
    required this.value,
    required this.onChanged,
  });

  final List<ChartKind> kinds;
  final ChartKind value;
  final ValueChanged<ChartKind> onChanged;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: c.secondary,
        borderRadius: BorderRadius.circular(11),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final k in kinds)
            Tooltip(
              message: k.label.of(context),
              child: Semantics(
                button: true,
                selected: k == value,
                label: k.label.of(context),
                child: InkWell(
                  key: ValueKey('chart-kind-${k.name}'),
                  onTap: () => onChanged(k),
                  borderRadius: BorderRadius.circular(8),
                  child: Container(
                    width: 30,
                    height: 28,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: k == value ? c.card : Colors.transparent,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Icon(
                      k.icon,
                      size: 17,
                      color: k == value ? c.primary : c.muted,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

// ------------------------------------------------------------------ المفتاح

class _Legend extends StatelessWidget {
  const _Legend({required this.items, this.line = false});

  final List<(Color, String)> items;
  final bool line;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Wrap(
      spacing: 12,
      runSpacing: 4,
      children: [
        for (final (color, label) in items)
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: line ? 14 : 10,
                height: line ? 3 : 10,
                decoration: BoxDecoration(
                  color: color,
                  borderRadius: BorderRadius.circular(line ? 2 : 3),
                ),
              ),
              const SizedBox(width: 5),
              Text(label, style: TextStyle(fontSize: 11, color: c.muted)),
            ],
          ),
      ],
    );
  }
}

/// قيم الفئة المختارة فوق الرسم — بديل التلميح على الهاتف.
class _Readout extends StatelessWidget {
  const _Readout({required this.label, required this.items});

  final String? label;
  final List<(Color, String, String)> items;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Container(
      constraints: const BoxConstraints(minHeight: 34),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: label == null ? Colors.transparent : c.secondary,
        borderRadius: BorderRadius.circular(10),
      ),
      alignment: AlignmentDirectional.centerStart,
      child: label == null
          ? Text(
              L(
                'اضغط على الرسم لعرض القيم',
                'Tap the chart to read the values',
              ).of(context),
              style: TextStyle(fontSize: 11, color: c.muted),
            )
          : Wrap(
              spacing: 10,
              runSpacing: 2,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  label!,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    color: c.fg,
                  ),
                ),
                for (final (color, name, value) in items)
                  _DotValue(color: color, name: name, value: value),
              ],
            ),
    );
  }
}

/// «● الاسم: القيمة» — النقطة بلون السلسلة، والنص بلون الحبر لا بلونها.
class _DotValue extends StatelessWidget {
  const _DotValue({
    required this.color,
    required this.name,
    required this.value,
  });

  final Color color;
  final String name;
  final String value;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(2),
          ),
        ),
        const SizedBox(width: 4),
        Text('$name: ', style: TextStyle(fontSize: 11.5, color: c.muted)),
        Text(
          '\u2066$value\u2069',
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w800,
            color: c.fg,
          ),
        ),
      ],
    );
  }
}

// --------------------------------------------------------- الأشرطة الأفقية

/// أشرطة أفقية (مجمّعة أو مكدّسة) — أنسب شكل على الهاتف: الأسماء العربية
/// الطويلة تُقرأ كاملة تقريباً، والقيمة مكتوبة في آخر كل شريط.
class _RowBars extends StatelessWidget {
  const _RowBars({
    required this.labels,
    required this.series,
    required this.colors,
    required this.stacked,
    required this.suffix,
    required this.domainMax,
    required this.limit,
    required this.selected,
    required this.onSelect,
    required this.onToggleAll,
  });

  final List<String> labels;
  final List<ChartSeries> series;
  final List<Color> colors;
  final bool stacked;
  final String suffix;
  final double? domainMax;
  final int? limit;
  final int? selected;
  final ValueChanged<int?> onSelect;
  final VoidCallback onToggleAll;

  double _total(int i) => series.fold(0.0, (s, x) => s + math.max(0, x.at(i)));

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final n = labels.length;
    final shown = limit == null ? n : math.min(n, limit!);
    var top = 0.0;
    for (var i = 0; i < n; i++) {
      top = math.max(
        top,
        stacked ? _total(i) : series.map((s) => s.at(i)).fold(0.0, math.max),
      );
    }
    final max = domainMax ?? niceCeil(top);

    return LayoutBuilder(
      builder: (context, box) {
        final labelW = math.min(112.0, box.maxWidth * 0.32);
        const valueW = 46.0;
        // حشوة الصف (4+4) والفجوتان، وهامش صغير لتقريب الكسور.
        final track = math.max(
          20.0,
          box.maxWidth - 8 - labelW - 8 - valueW - 4 - 4,
        );
        double w(double v) => (v <= 0 || max <= 0)
            ? 0
            : (track * (v / max)).clamp(2.0, track).toDouble();

        Widget bar(double width, double height, Color color) => Container(
          width: width,
          height: height,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadiusDirectional.horizontal(
              end: Radius.circular(math.min(4, height / 2)),
            ),
          ),
        );

        Widget value(String text) => SizedBox(
          width: valueW,
          child: Text(
            '\u2066$text\u2069',
            maxLines: 1,
            overflow: TextOverflow.fade,
            softWrap: false,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: c.fg,
            ),
          ),
        );

        Widget row(int i) {
          final Widget bars;
          if (stacked) {
            final total = _total(i);
            final full = w(total);
            final parts = [
              for (final (k, s) in series.indexed)
                if (s.at(i) > 0) (k, s.at(i)),
            ];
            // فجوة 2px بين المقاطع، تُقتطع من عرض الشريط لا تضاف إليه.
            final gaps = math.max(0, parts.length - 1) * 2.0;
            final usable = math.max(0.0, full - gaps);
            bars = Row(
              children: [
                if (full > 0)
                  ClipRRect(
                    borderRadius: const BorderRadiusDirectional.horizontal(
                      end: Radius.circular(4),
                    ).resolve(Directionality.of(context)),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        for (final (j, (k, v)) in parts.indexed) ...[
                          if (j > 0) const SizedBox(width: 2),
                          Container(
                            width: math.max(1, usable * v / total),
                            height: 14,
                            color: colors[k],
                          ),
                        ],
                      ],
                    ),
                  ),
                const SizedBox(width: 4),
                value(chartValue(total, suffix)),
              ],
            );
          } else {
            final h = series.length > 1 ? 9.0 : 14.0;
            bars = Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final (k, s) in series.indexed) ...[
                  if (k > 0) const SizedBox(height: 2),
                  Row(
                    children: [
                      bar(w(s.at(i)), h, colors[k]),
                      const SizedBox(width: 4),
                      if (series.length == 1)
                        value(chartValue(s.at(i), suffix))
                      else
                        Text(
                          '\u2066${chartValue(s.at(i), suffix)}\u2069',
                          style: TextStyle(
                            fontSize: 9.5,
                            height: 1,
                            fontWeight: FontWeight.w700,
                            color: c.muted,
                          ),
                        ),
                    ],
                  ),
                ],
              ],
            );
          }
          final isSel = selected == i;
          return InkWell(
            key: ValueKey('chart-row-$i'),
            onTap: () => onSelect(i),
            borderRadius: BorderRadius.circular(8),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 5),
              decoration: BoxDecoration(
                color: isSel ? c.secondary : Colors.transparent,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      SizedBox(
                        width: labelW,
                        child: Text(
                          labels[i],
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                            color: c.fg,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(child: bars),
                    ],
                  ),
                  if (isSel && series.length > 1)
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Wrap(
                        spacing: 10,
                        runSpacing: 2,
                        children: [
                          for (final (k, s) in series.indexed)
                            _DotValue(
                              color: colors[k],
                              name: s.label,
                              value: chartValue(s.at(i), suffix),
                            ),
                        ],
                      ),
                    )
                  else if (isSel)
                    Padding(
                      padding: const EdgeInsets.only(top: 3),
                      child: Text(
                        labels[i],
                        style: TextStyle(fontSize: 11, color: c.muted),
                      ),
                    ),
                ],
              ),
            ),
          );
        }

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (var i = 0; i < shown; i++) row(i),
            if (n > (limit ?? n) || (limit == null && n > 12))
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: TextButton(
                  onPressed: onToggleAll,
                  child: Text(
                    limit == null
                        ? L('عرض أقل', 'Show less').of(context)
                        : '${L('عرض الكل', 'Show all').of(context)} (\u2066$n\u2069)',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

// ------------------------------------------------ الأعمدة والخط والمساحة

class _Cartesian extends StatelessWidget {
  const _Cartesian({
    required this.labels,
    required this.series,
    required this.colors,
    required this.kind,
    required this.suffix,
    required this.domainMax,
    required this.height,
    required this.selected,
    required this.onSelect,
    required this.onTap,
  });

  final List<String> labels;
  final List<ChartSeries> series;
  final List<Color> colors;
  final ChartKind kind;
  final String suffix;
  final double? domainMax;
  final double height;
  final int? selected;

  /// يختار فئة (سحب على الخط).
  final ValueChanged<int?> onSelect;

  /// يبدّل اختيار فئة (ضغط).
  final ValueChanged<int?> onTap;

  static const _axisW = 38.0;
  static const _bottom = 30.0;
  static const _top = 18.0;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final base = DefaultTextStyle.of(context).style;
    final n = labels.length;
    var top = 0.0;
    for (final s in series) {
      for (final v in s.values) {
        top = math.max(top, v);
      }
    }
    final axis = niceAxis(top, fixed: domainMax);
    final max = axis.max;
    final isBar = kind == ChartKind.bar;

    return LayoutBuilder(
      builder: (context, box) {
        final avail = math.max(60.0, box.maxWidth - _axisW);
        // الأعمدة تحتاج عرضاً أدنى لكل فئة؛ ما زاد يُمرَّر أفقياً داخل الرسم.
        // الخط يتّسع لأي عدد من الأيام فيبقى بعرض البطاقة.
        final minSlot = isBar ? math.max(22.0, series.length * 10.0 + 12) : 0.0;
        final slot = math.max(avail / math.max(1, n), minSlot);
        final width = isBar ? slot * n : avail;
        final scrolls = width > avail + 0.5;

        int? hit(double dx) {
          if (n == 0) return null;
          final x = rtl ? width - dx : dx;
          return (x / (width / n)).floor().clamp(0, n - 1);
        }

        Widget plot = GestureDetector(
          key: const ValueKey('chart-plot'),
          behavior: HitTestBehavior.opaque,
          onTapUp: (d) => onTap(hit(d.localPosition.dx)),
          onHorizontalDragStart: isBar
              ? null
              : (d) => onSelect(hit(d.localPosition.dx)),
          onHorizontalDragUpdate: isBar
              ? null
              : (d) => onSelect(hit(d.localPosition.dx)),
          child: CustomPaint(
            size: Size(width, height + _bottom),
            painter: _PlotPainter(
              ticks: axis.ticks,
              labels: labels,
              series: series,
              colors: colors,
              kind: kind,
              max: max,
              selected: selected,
              rtl: rtl,
              base: base,
              ink: c.fg,
              muted: c.muted,
              grid: c.border,
              surface: c.card,
              highlight: c.secondary,
              suffix: suffix,
              top: _top,
              bottom: _bottom,
            ),
          ),
        );
        if (scrolls) {
          plot = SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: plot,
          );
        }
        return SizedBox(
          height: height + _bottom,
          child: Row(
            children: [
              CustomPaint(
                size: Size(_axisW, height + _bottom),
                painter: _AxisPainter(
                  max: max,
                  ticks: axis.ticks,
                  suffix: suffix,
                  rtl: rtl,
                  base: base,
                  muted: c.muted,
                  top: _top,
                  bottom: _bottom,
                ),
              ),
              Expanded(child: plot),
            ],
          ),
        );
      },
    );
  }
}

TextPainter _text(
  String s,
  TextStyle style, {
  TextDirection dir = TextDirection.ltr,
  double maxWidth = double.infinity,
}) => TextPainter(
  text: TextSpan(text: s, style: style),
  textDirection: dir,
  maxLines: 1,
  ellipsis: '…',
)..layout(maxWidth: math.max(0, maxWidth));

class _AxisPainter extends CustomPainter {
  _AxisPainter({
    required this.max,
    required this.ticks,
    required this.suffix,
    required this.rtl,
    required this.base,
    required this.muted,
    required this.top,
    required this.bottom,
  });

  final double max;
  final int ticks;
  final String suffix;
  final bool rtl;
  final TextStyle base;
  final Color muted;
  final double top;
  final double bottom;

  @override
  void paint(Canvas canvas, Size size) {
    final plotH = size.height - top - bottom;
    final style = base.copyWith(fontSize: 9.5, color: muted, height: 1);
    for (var j = 0; j <= ticks; j++) {
      final v = max * j / ticks;
      final y = top + plotH * (1 - j / ticks);
      final tp = _text(chartValue(v, suffix), style, maxWidth: size.width - 4);
      // التسميات تلتصق بجهة الرسم: يساراً في العربية (المحور على اليمين).
      final x = rtl ? 4.0 : size.width - 4 - tp.width;
      tp.paint(canvas, Offset(x, y - tp.height / 2));
    }
  }

  @override
  bool shouldRepaint(covariant _AxisPainter old) =>
      old.max != max ||
      old.ticks != ticks ||
      old.suffix != suffix ||
      old.muted != muted;
}

class _PlotPainter extends CustomPainter {
  _PlotPainter({
    required this.ticks,
    required this.labels,
    required this.series,
    required this.colors,
    required this.kind,
    required this.max,
    required this.selected,
    required this.rtl,
    required this.base,
    required this.ink,
    required this.muted,
    required this.grid,
    required this.surface,
    required this.highlight,
    required this.suffix,
    required this.top,
    required this.bottom,
  });

  final int ticks;
  final List<String> labels;
  final List<ChartSeries> series;
  final List<Color> colors;
  final ChartKind kind;
  final double max;
  final int? selected;
  final bool rtl;
  final TextStyle base;
  final Color ink;
  final Color muted;
  final Color grid;
  final Color surface;
  final Color highlight;
  final String suffix;
  final double top;
  final double bottom;

  @override
  void paint(Canvas canvas, Size size) {
    final n = labels.length;
    if (n == 0) return;
    final w = size.width;
    final plotH = size.height - top - bottom;
    final baseY = top + plotH;
    final slot = w / n;
    double cx(int i) => rtl ? w - (i + 0.5) * slot : (i + 0.5) * slot;
    double y(double v) => top + plotH * (1 - (v / max).clamp(0.0, 1.0));

    // خطوط الشبكة خافتة، وخط الأساس أوضح قليلاً.
    final gridPaint = Paint()
      ..color = grid
      ..strokeWidth = 1;
    for (var j = 1; j <= ticks; j++) {
      final gy = top + plotH * (1 - j / ticks);
      canvas.drawLine(Offset(0, gy), Offset(w, gy), gridPaint);
    }

    if (selected != null && kind == ChartKind.bar) {
      final left = rtl ? w - (selected! + 1) * slot : selected! * slot;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(left + 1, top - 6, slot - 2, plotH + 6),
          const Radius.circular(6),
        ),
        Paint()..color = highlight,
      );
    }

    canvas.drawLine(
      Offset(0, baseY),
      Offset(w, baseY),
      Paint()
        ..color = muted.withValues(alpha: 0.45)
        ..strokeWidth = 1,
    );

    if (kind == ChartKind.bar) {
      _bars(canvas, n, slot, cx, y, baseY);
    } else {
      _lines(canvas, n, slot, cx, y, baseY, plotH);
    }

    // تسميات الفئات: كل k-ـية حتى لا تتزاحم، مختصرة بنقاط.
    final labelStyle = base.copyWith(fontSize: 9.5, color: muted, height: 1.1);
    const want = 54.0;
    final step = math.max(1, (want / slot).ceil());
    final painted = <Rect>[];
    for (var i = 0; i < n; i += step) {
      final tp = _text(
        labels[i],
        labelStyle,
        dir: rtl ? TextDirection.rtl : TextDirection.ltr,
        maxWidth: slot * step - 4,
      );
      var x = cx(i) - tp.width / 2;
      x = x.clamp(0.0, math.max(0.0, w - tp.width));
      // تسمية دُفعت عن الحافة فلامست جارتها تُترك.
      final r = Rect.fromLTWH(x - 3, baseY + 7, tp.width + 6, tp.height);
      if (painted.any((p) => p.overlaps(r))) continue;
      painted.add(r);
      tp.paint(canvas, Offset(x, baseY + 7));
    }
  }

  void _bars(
    Canvas canvas,
    int n,
    double slot,
    double Function(int) cx,
    double Function(double) y,
    double baseY,
  ) {
    final s = series.length;
    const gap = 2.0;
    final groupW = math.min(slot * 0.72, s * 16.0 + (s - 1) * gap);
    final bw = math.max(2.0, (groupW - (s - 1) * gap) / s);
    final showValues = s == 1 && slot >= 26 && n <= 16;
    final valueStyle = base.copyWith(
      fontSize: 9.5,
      color: ink,
      fontWeight: FontWeight.w700,
      height: 1,
    );
    for (var i = 0; i < n; i++) {
      for (var k = 0; k < s; k++) {
        final v = series[k].at(i);
        if (v <= 0) continue;
        // ترتيب السلاسل داخل المجموعة يتبع اتجاه القراءة.
        final left = rtl
            ? cx(i) + groupW / 2 - (k + 1) * bw - k * gap
            : cx(i) - groupW / 2 + k * (bw + gap);
        final top = math.min(y(v), baseY - 1);
        final r = Radius.circular(math.min(4, bw / 2));
        canvas.drawRRect(
          RRect.fromRectAndCorners(
            Rect.fromLTRB(left, top, left + bw, baseY),
            topLeft: r,
            topRight: r,
          ),
          Paint()..color = colors[k],
        );
        if (showValues) {
          final tp = _text(chartValue(v, suffix), valueStyle);
          tp.paint(canvas, Offset(cx(i) - tp.width / 2, top - tp.height - 3));
        }
      }
    }
  }

  void _lines(
    Canvas canvas,
    int n,
    double slot,
    double Function(int) cx,
    double Function(double) y,
    double baseY,
    double plotH,
  ) {
    if (selected != null) {
      final x = cx(selected!);
      canvas.drawLine(
        Offset(x, top - 6),
        Offset(x, baseY),
        Paint()
          ..color = muted.withValues(alpha: 0.6)
          ..strokeWidth = 1,
      );
    }
    // المساحة الأولى تُرسم آخراً فتبقى فوق غيرها.
    for (var k = series.length - 1; k >= 0; k--) {
      final s = series[k];
      final path = Path();
      for (var i = 0; i < n; i++) {
        final p = Offset(cx(i), y(s.at(i)));
        i == 0 ? path.moveTo(p.dx, p.dy) : path.lineTo(p.dx, p.dy);
      }
      if (kind == ChartKind.area && n > 1) {
        final fill = Path.from(path)
          ..lineTo(cx(n - 1), baseY)
          ..lineTo(cx(0), baseY)
          ..close();
        canvas.drawPath(
          fill,
          Paint()..color = colors[k].withValues(alpha: 0.16),
        );
      }
      canvas.drawPath(
        path,
        Paint()
          ..color = colors[k]
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..strokeJoin = StrokeJoin.round
          ..strokeCap = StrokeCap.round,
      );
      final dots = n <= 12 || n == 1;
      for (var i = 0; i < n; i++) {
        if (!dots && i != selected) continue;
        final p = Offset(cx(i), y(s.at(i)));
        canvas.drawCircle(p, 6, Paint()..color = surface);
        canvas.drawCircle(p, 4, Paint()..color = colors[k]);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _PlotPainter old) =>
      old.labels != labels ||
      old.series != series ||
      old.kind != kind ||
      old.max != max ||
      old.ticks != ticks ||
      old.selected != selected ||
      old.rtl != rtl ||
      old.ink != ink ||
      old.surface != surface ||
      old.colors.length != colors.length ||
      (colors.isNotEmpty && old.colors.first != colors.first);
}

// ------------------------------------------------------- الحلقة والدائرة

class _Slice {
  const _Slice(this.index, this.label, this.value, {this.other = false});
  final int index; // في الفئات الأصلية، أو -1 لـ«أخرى»
  final String label;
  final double value;
  final bool other;
}

class _Round extends StatelessWidget {
  const _Round({
    required this.labels,
    required this.values,
    required this.donut,
    required this.suffix,
    required this.size,
    required this.maxSlices,
    required this.selected,
    required this.onSelect,
  });

  final List<String> labels;
  final List<double> values;
  final bool donut;
  final String suffix;
  final double size;
  final int maxSlices;

  /// رقم الشريحة المختارة (لا الفئة).
  final int? selected;
  final ValueChanged<int?> onSelect;

  List<_Slice> _slices(BuildContext context) {
    final sorted = [
      for (var i = 0; i < labels.length; i++)
        if (i < values.length && values[i] > 0) _Slice(i, labels[i], values[i]),
    ]..sort((a, b) => b.value.compareTo(a.value));
    if (sorted.length <= maxSlices) return sorted;
    // ثلاثون شريحة رفيعة لا تقول شيئاً: تبقى الكبرى ويُجمع الباقي.
    final head = sorted.take(maxSlices - 1).toList();
    final rest = sorted.skip(maxSlices - 1).fold(0.0, (s, x) => s + x.value);
    return [
      ...head,
      _Slice(-1, L('أخرى', 'Other').of(context), rest, other: true),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final slices = _slices(context);
    final total = slices.fold(0.0, (s, x) => s + x.value);
    final colors = [
      for (final (i, s) in slices.indexed)
        s.other ? ChartPalette.other(context) : ChartPalette.of(context, i),
    ];
    final sel = selected != null && selected! < slices.length ? selected : null;
    String pct(double v) =>
        total <= 0 ? '' : '${fmtNum(v * 100 / total, digits: 1)}%';

    int? hit(Offset p) {
      final center = Offset(size / 2, size / 2);
      final d = p - center;
      final r = size / 2 - 6;
      if (d.distance > r + 6) return null;
      if (donut && d.distance < r * 0.6) return null;
      var a = math.atan2(d.dy, d.dx) + math.pi / 2;
      if (a < 0) a += 2 * math.pi;
      var acc = 0.0;
      for (var i = 0; i < slices.length; i++) {
        acc += slices[i].value / total * 2 * math.pi;
        if (a <= acc) return i;
      }
      return slices.length - 1;
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Center(
          child: GestureDetector(
            key: const ValueKey('chart-round'),
            onTapUp: (d) => onSelect(hit(d.localPosition)),
            child: SizedBox(
              width: size,
              height: size,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  CustomPaint(
                    size: Size(size, size),
                    painter: _RoundPainter(
                      values: [for (final s in slices) s.value],
                      colors: colors,
                      donut: donut,
                      selected: sel,
                      surface: c.card,
                    ),
                  ),
                  if (donut)
                    Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          '\u2066${chartValue(sel == null ? total : slices[sel].value, suffix)}\u2069',
                          style: TextStyle(
                            fontSize: 19,
                            fontWeight: FontWeight.w900,
                            color: c.fg,
                          ),
                        ),
                        SizedBox(
                          width: size * 0.5,
                          child: Text(
                            sel == null
                                ? L('المجموع', 'Total').of(context)
                                : slices[sel].label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            textAlign: TextAlign.center,
                            style: TextStyle(fontSize: 10.5, color: c.muted),
                          ),
                        ),
                      ],
                    ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 10),
        for (final (i, s) in slices.indexed)
          InkWell(
            key: ValueKey('chart-slice-$i'),
            onTap: () => onSelect(i),
            borderRadius: BorderRadius.circular(8),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 5),
              decoration: BoxDecoration(
                color: sel == i ? c.secondary : Colors.transparent,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                children: [
                  Container(
                    width: 10,
                    height: 10,
                    decoration: BoxDecoration(
                      color: colors[i],
                      borderRadius: BorderRadius.circular(3),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      s.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 12, color: c.fg),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    '\u2066${chartValue(s.value, suffix)}\u2069',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      color: c.fg,
                    ),
                  ),
                  SizedBox(
                    width: 52,
                    child: Text(
                      '\u2066${pct(s.value)}\u2069',
                      textAlign: TextAlign.end,
                      style: TextStyle(fontSize: 11, color: c.muted),
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

class _RoundPainter extends CustomPainter {
  _RoundPainter({
    required this.values,
    required this.colors,
    required this.donut,
    required this.selected,
    required this.surface,
  });

  final List<double> values;
  final List<Color> colors;
  final bool donut;
  final int? selected;
  final Color surface;

  @override
  void paint(Canvas canvas, Size size) {
    final total = values.fold(0.0, (s, v) => s + v);
    if (total <= 0) return;
    final center = size.center(Offset.zero);
    final r = size.shortestSide / 2 - 6;
    var start = -math.pi / 2;
    for (var i = 0; i < values.length; i++) {
      final sweep = values[i] / total * 2 * math.pi;
      final sel = i == selected;
      final rr = sel ? r + 5 : r;
      if (donut) {
        final thick = r * 0.36;
        final rect = Rect.fromCircle(center: center, radius: rr - thick / 2);
        // فجوة 2px بين الشرائح على طول القوس.
        final gap = values.length > 1 ? 2 / (rr - thick / 2) : 0.0;
        canvas.drawArc(
          rect,
          start + gap / 2,
          math.max(0.001, sweep - gap),
          false,
          Paint()
            ..color = colors[i]
            ..style = PaintingStyle.stroke
            ..strokeWidth = sel ? thick + 4 : thick,
        );
      } else {
        canvas.drawArc(
          Rect.fromCircle(center: center, radius: rr),
          start,
          sweep,
          true,
          Paint()..color = colors[i],
        );
      }
      start += sweep;
    }
    if (!donut && values.length > 1) {
      // حدّ بلون السطح بين الشرائح.
      final line = Paint()
        ..color = surface
        ..strokeWidth = 2;
      var a = -math.pi / 2;
      for (final v in values) {
        canvas.drawLine(
          center,
          center + Offset(math.cos(a), math.sin(a)) * (r + 6),
          line,
        );
        a += v / total * 2 * math.pi;
      }
    }
  }

  @override
  bool shouldRepaint(covariant _RoundPainter old) =>
      old.values != values ||
      old.selected != selected ||
      old.donut != donut ||
      old.surface != surface;
}
