// Shared widgets: lottery balls, disclaimer banner, draw rows.

import 'package:material_ui/material_ui.dart';

import 'models.dart';

class Ball extends StatelessWidget {
  final int number;
  final bool special;
  final double size;

  /// Optional fill override (e.g. hot/cold stats colors). When set, the
  /// number renders white for contrast unless [textColor] says otherwise.
  final Color? color;
  final Color? borderColor;
  final Color? textColor;

  const Ball(this.number,
      {super.key,
      this.special = false,
      this.size = 38,
      this.color,
      this.borderColor,
      this.textColor});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: color ?? (special ? Colors.red.shade700 : Colors.white),
        border: Border.all(
          color: borderColor ??
              (special ? Colors.red.shade900 : Colors.grey.shade400),
          width: 1.5,
        ),
        boxShadow: const [
          BoxShadow(color: Colors.black12, blurRadius: 3, offset: Offset(0, 2)),
        ],
      ),
      child: Text(
        '$number',
        style: TextStyle(
          fontWeight: FontWeight.bold,
          fontSize: size * 0.38,
          color: textColor ??
              ((special || color != null) ? Colors.white : Colors.black87),
        ),
      ),
    );
  }
}

/// The play-responsibly disclaimer, shown on every screen that deals with
/// numbers. Required for the store listings (stats tool, 18+, no guarantees).
class DisclaimerBanner extends StatelessWidget {
  const DisclaimerBanner({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(10),
      color: Colors.amber.shade100,
      child: const Text(
        'Stats & number tools only. LotteryMigo does not sell tickets and '
        'cannot predict or guarantee any win. Past draws do not affect '
        'future draws. 18+ only — play responsibly.',
        style: TextStyle(fontSize: 12),
        textAlign: TextAlign.center,
      ),
    );
  }
}

class DrawRow extends StatelessWidget {
  final Draw draw;
  final String specialLabel;

  const DrawRow({super.key, required this.draw, required this.specialLabel});

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text(
                  draw.date,
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                const Spacer(),
                if (draw.multiplier != null)
                  Chip(
                    label: Text('x${draw.multiplier}'),
                    visualDensity: VisualDensity.compact,
                  ),
              ],
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final n in draw.whites) Ball(n),
                Ball(draw.special, special: true),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              'Red ball = $specialLabel',
              style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
            ),
          ],
        ),
      ),
    );
  }
}
