import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../scripting/backtest_models.dart';
import '../scripting/script_controller.dart';

/// Pure-`widgets.dart` interactive DSL script editor with starter presets,
/// monospace code editing via [EditableText], Run/Clear actions, and compile
/// error feedback.
class ScriptEditorPanel extends StatefulWidget {
  /// Creates a [ScriptEditorPanel].
  const ScriptEditorPanel({
    super.key,
    required this.scriptController,
    this.onClose,
    this.backgroundColor = const Color(0xFF111827),
    this.surfaceColor = const Color(0xFF1E293B),
    this.borderColor = const Color(0xFF262E3D),
    this.accentColor = const Color(0xFF38BDF8),
    this.foregroundColor = const Color(0xFFE2E8F0),
    this.mutedColor = const Color(0xFF94A3B8),
    this.errorColor = const Color(0xFFEF4444),
  });

  /// Controller executing edited scripts against chart data.
  final ScriptController scriptController;

  /// Optional close callback.
  final VoidCallback? onClose;

  /// Panel container fill color.
  final Color backgroundColor;

  /// Code field and pill background color.
  final Color surfaceColor;

  /// Border color.
  final Color borderColor;

  /// Active run/preset accent color.
  final Color accentColor;

  /// Primary text color.
  final Color foregroundColor;

  /// Secondary text color.
  final Color mutedColor;

  /// Compile/syntax error text color.
  final Color errorColor;

  @override
  State<ScriptEditorPanel> createState() => _ScriptEditorPanelState();
}

class _ScriptEditorPanelState extends State<ScriptEditorPanel> {
  late final TextEditingController _textController;
  final FocusNode _focusNode = FocusNode();

  @override
  void initState() {
    super.initState();
    final initial = widget.scriptController.source.isNotEmpty
        ? widget.scriptController.source
        : ScriptController.presets.first.source;
    _textController = TextEditingController(text: initial);
  }

  @override
  void dispose() {
    _textController.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  void _selectPreset(ScriptPreset preset) {
    _textController.text = preset.source;
    widget.scriptController.applyScript(preset.source);
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.scriptController,
      builder: (BuildContext context, _) {
        final err = widget.scriptController.lastError;
        final res = widget.scriptController.lastResult;

        return Container(
          constraints: const BoxConstraints(maxWidth: 420),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: widget.backgroundColor,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: widget.borderColor),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Row(
                children: <Widget>[
                  Text(
                    'Strategy & Indicator Script',
                    style: TextStyle(
                      color: widget.foregroundColor,
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const Spacer(),
                  if (widget.onClose != null)
                    GestureDetector(
                      key: const ValueKey<String>('script_editor_close'),
                      onTap: widget.onClose,
                      child: Text(
                        '✕',
                        style: TextStyle(
                          color: widget.mutedColor,
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 8),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: <Widget>[
                    for (
                      var i = 0;
                      i < ScriptController.presets.length;
                      i++
                    ) ...<Widget>[
                      _ActionPill(
                        key: ValueKey<String>('script_preset_$i'),
                        label: ScriptController.presets[i].name,
                        color: widget.surfaceColor,
                        borderColor: widget.borderColor,
                        textColor: widget.foregroundColor,
                        onTap: () => _selectPreset(ScriptController.presets[i]),
                      ),
                      const SizedBox(width: 6),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 8),
              Container(
                height: 150,
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: widget.surfaceColor,
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(
                    color: err != null ? widget.errorColor : widget.borderColor,
                  ),
                ),
                child: SingleChildScrollView(
                  child: EditableText(
                    key: const ValueKey<String>('script_code_input'),
                    controller: _textController,
                    focusNode: _focusNode,
                    maxLines: null,
                    style: TextStyle(
                      color: widget.foregroundColor,
                      fontSize: 12,
                      height: 1.35,
                      fontFamily: 'monospace',
                    ),
                    cursorColor: widget.accentColor,
                    backgroundCursorColor: widget.surfaceColor,
                  ),
                ),
              ),
              if (err != null) ...<Widget>[
                const SizedBox(height: 6),
                Text(
                  err,
                  key: const ValueKey<String>('script_compile_error'),
                  style: TextStyle(color: widget.errorColor, fontSize: 11),
                ),
              ] else if (res != null) ...<Widget>[
                const SizedBox(height: 6),
                Text(
                  'Running "${res.title}" (${res.overlay ? 'overlay' : 'sub-pane'}, ${res.output.series.length} series)',
                  style: TextStyle(color: widget.mutedColor, fontSize: 11),
                ),
              ],
              const SizedBox(height: 8),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: <Widget>[
                  _ActionPill(
                    key: const ValueKey<String>('script_clear_btn'),
                    label: 'Clear',
                    color: widget.surfaceColor,
                    borderColor: widget.borderColor,
                    textColor: widget.mutedColor,
                    onTap: widget.scriptController.clearOutput,
                  ),
                  const SizedBox(width: 8),
                  _ActionPill(
                    key: const ValueKey<String>('script_run_btn'),
                    label: 'Run Script',
                    color: widget.accentColor.withValues(alpha: 0.2),
                    borderColor: widget.accentColor,
                    textColor: widget.accentColor,
                    onTap: () => widget.scriptController.applyScript(
                      _textController.text,
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}

/// Pure-`widgets.dart` backtest performance card rendering key strategy metrics
/// and an inline equity-curve sparkline.
class BacktestReportCard extends StatelessWidget {
  /// Creates a [BacktestReportCard].
  const BacktestReportCard({
    super.key,
    required this.report,
    this.onClose,
    this.backgroundColor = const Color(0xFF111827),
    this.borderColor = const Color(0xFF262E3D),
    this.foregroundColor = const Color(0xFFE2E8F0),
    this.mutedColor = const Color(0xFF94A3B8),
    this.profitColor = const Color(0xFF16A34A),
    this.lossColor = const Color(0xFFEF4444),
  });

  /// Backtest result rendered in the card.
  final BacktestReport report;

  /// Optional dismiss callback.
  final VoidCallback? onClose;

  /// Card background color.
  final Color backgroundColor;

  /// Border color.
  final Color borderColor;

  /// Primary text color.
  final Color foregroundColor;

  /// Label text color.
  final Color mutedColor;

  /// Positive return / winning metric color.
  final Color profitColor;

  /// Negative return / drawdown metric color.
  final Color lossColor;

  @override
  Widget build(BuildContext context) {
    final isPositive = report.netProfit >= 0;
    final pnlColor = isPositive ? profitColor : lossColor;
    final pfStr = report.profitFactor.isInfinite
        ? '∞'
        : report.profitFactor.toStringAsFixed(2);

    return Container(
      constraints: const BoxConstraints(maxWidth: 340),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: borderColor),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  'Backtest • ${report.strategyTitle}',
                  style: TextStyle(
                    color: foregroundColor,
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              if (onClose != null)
                GestureDetector(
                  key: const ValueKey<String>('backtest_report_close'),
                  onTap: onClose,
                  child: Text(
                    '✕',
                    style: TextStyle(color: mutedColor, fontSize: 13),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),
          SizedBox(
            height: 46,
            child: CustomPaint(
              painter: _EquitySparklinePainter(
                equityCurve: report.equityCurve,
                baseline: report.initialCapital,
                lineColor: pnlColor,
              ),
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: <Widget>[
              Expanded(
                child: _MetricCell(
                  label: 'Net Profit',
                  value:
                      '${report.netProfit >= 0 ? '+' : ''}${report.netProfit.toStringAsFixed(2)} (${report.netProfitPercent.toStringAsFixed(2)}%)',
                  valueColor: pnlColor,
                  labelColor: mutedColor,
                ),
              ),
              Expanded(
                child: _MetricCell(
                  label: 'Win Rate',
                  value:
                      '${(report.winRate * 100.0).toStringAsFixed(1)}% (${report.winningTrades}/${report.totalTrades})',
                  valueColor: foregroundColor,
                  labelColor: mutedColor,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            children: <Widget>[
              Expanded(
                child: _MetricCell(
                  label: 'Profit Factor',
                  value: pfStr,
                  valueColor: foregroundColor,
                  labelColor: mutedColor,
                ),
              ),
              Expanded(
                child: _MetricCell(
                  label: 'Max Drawdown',
                  value:
                      '${report.maxDrawdown.toStringAsFixed(2)} (${report.maxDrawdownPercent.toStringAsFixed(2)}%)',
                  valueColor: lossColor,
                  labelColor: mutedColor,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _MetricCell extends StatelessWidget {
  const _MetricCell({
    required this.label,
    required this.value,
    required this.valueColor,
    required this.labelColor,
  });

  final String label;
  final String value;
  final Color valueColor;
  final Color labelColor;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(label, style: TextStyle(color: labelColor, fontSize: 10)),
        const SizedBox(height: 2),
        Text(
          value,
          style: TextStyle(
            color: valueColor,
            fontSize: 12,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    );
  }
}

class _ActionPill extends StatelessWidget {
  const _ActionPill({
    super.key,
    required this.label,
    required this.color,
    required this.borderColor,
    required this.textColor,
    required this.onTap,
  });

  final String label;
  final Color color;
  final Color borderColor;
  final Color textColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(5),
          border: Border.all(color: borderColor),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: textColor,
            fontSize: 11,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }
}

class _EquitySparklinePainter extends CustomPainter {
  const _EquitySparklinePainter({
    required this.equityCurve,
    required this.baseline,
    required this.lineColor,
  });

  final List<double> equityCurve;
  final double baseline;
  final Color lineColor;

  @override
  void paint(Canvas canvas, Size size) {
    if (equityCurve.length < 2 || size.isEmpty) return;

    var minEq = baseline;
    var maxEq = baseline;
    for (final v in equityCurve) {
      if (v < minEq) minEq = v;
      if (v > maxEq) maxEq = v;
    }
    final span = math.max(1e-6, maxEq - minEq);

    final baseY = size.height - ((baseline - minEq) / span) * size.height;
    canvas.drawLine(
      Offset(0, baseY),
      Offset(size.width, baseY),
      Paint()
        ..color = lineColor.withValues(alpha: 0.25)
        ..strokeWidth = 1.0,
    );

    final path = Path();
    for (var i = 0; i < equityCurve.length; i++) {
      final x = (i / (equityCurve.length - 1)) * size.width;
      final y = size.height - ((equityCurve[i] - minEq) / span) * size.height;
      if (i == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
    }

    canvas.drawPath(
      path,
      Paint()
        ..color = lineColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6,
    );
  }

  @override
  bool shouldRepaint(covariant _EquitySparklinePainter oldDelegate) {
    return oldDelegate.equityCurve != equityCurve ||
        oldDelegate.lineColor != lineColor ||
        oldDelegate.baseline != baseline;
  }
}
