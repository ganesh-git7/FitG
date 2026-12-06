import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/material.dart';

import '../core/theme/app_theme.dart';
import '../core/utilities/format.dart';

String _r1(double v) => fmt(double.parse(v.toStringAsFixed(1)));

/// A simple line chart for a few dozen points, drawn without extra packages.
class MiniLineChart extends StatelessWidget {
  const MiniLineChart({super.key, required this.values, this.unit = ''});
  final List<double> values;
  final String unit;

  @override
  Widget build(BuildContext context) {
    if (values.isEmpty) return const SizedBox.shrink();
    final minV = values.reduce((a, b) => a < b ? a : b);
    final maxV = values.reduce((a, b) => a > b ? a : b);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text('low ${_r1(minV)}$unit',
                style: const TextStyle(color: AppColors.textMuted, fontSize: 12)),
            Text('high ${_r1(maxV)}$unit',
                style: const TextStyle(color: AppColors.textMuted, fontSize: 12)),
          ],
        ),
        const SizedBox(height: 6),
        SizedBox(
          height: 110,
          width: double.infinity,
          child: CustomPaint(painter: _LinePainter(values)),
        ),
        const SizedBox(height: 4),
        Text('${values.length} session${values.length == 1 ? '' : 's'}, '
            'oldest to newest',
            style: const TextStyle(color: AppColors.textMuted, fontSize: 12)),
      ],
    );
  }
}

class _LinePainter extends CustomPainter {
  _LinePainter(this.values);
  final List<double> values;

  @override
  void paint(Canvas canvas, Size size) {
    if (values.isEmpty) return;
    final minV = values.reduce((a, b) => a < b ? a : b);
    final maxV = values.reduce((a, b) => a > b ? a : b);
    final range = (maxV - minV).abs() < 1e-9 ? 1.0 : maxV - minV;
    const pad = 10.0;
    final w = size.width - 2 * pad;
    final h = size.height - 2 * pad;

    Offset pt(int i) {
      final x = values.length == 1 ? size.width / 2 : pad + w * i / (values.length - 1);
      final y = values.length == 1
          ? size.height / 2
          : pad + h * (1 - (values[i] - minV) / range);
      return Offset(x, y);
    }

    final grid = Paint()
      ..color = AppColors.surfaceHigh
      ..strokeWidth = 1;
    for (var i = 0; i < 3; i++) {
      final y = pad + h * i / 2;
      canvas.drawLine(Offset(pad, y), Offset(size.width - pad, y), grid);
    }

    final line = Paint()
      ..color = AppColors.neon
      ..strokeWidth = 2.5
      ..style = PaintingStyle.stroke
      ..strokeJoin = StrokeJoin.round;
    final path = Path()..moveTo(pt(0).dx, pt(0).dy);
    for (var i = 1; i < values.length; i++) {
      path.lineTo(pt(i).dx, pt(i).dy);
    }
    canvas.drawPath(path, line);

    final dot = Paint()..color = AppColors.neon;
    for (var i = 0; i < values.length; i++) {
      canvas.drawCircle(pt(i), 3.5, dot);
    }
  }

  @override
  bool shouldRepaint(covariant _LinePainter old) => !listEquals(old.values, values);
}
