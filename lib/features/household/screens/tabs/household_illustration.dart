import 'package:flutter/material.dart';

enum HouseholdScene { collection, devices, prices, guide, calendar, impact }

class HouseholdIllustration extends StatelessWidget {
  const HouseholdIllustration(this.scene, {super.key});
  final HouseholdScene scene;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
        child: CustomPaint(painter: _IllustrationPainter(scene)),
      );
}

class _IllustrationPainter extends CustomPainter {
  const _IllustrationPainter(this.scene);
  final HouseholdScene scene;

  @override
  void paint(Canvas canvas, Size size) {
    final scale = (size.width / 150).clamp(0.0, size.height / 78);
    canvas.translate(
        (size.width - 150 * scale) / 2, (size.height - 78 * scale) / 2);
    canvas.scale(scale);
    const ink = Color(0xff173d2f);
    const green = Color(0xff287a52);
    const sage = Color(0xffa8c5a0);
    const cream = Color(0xfff7f5ed);
    const blue = Color(0xffa9c7d9);
    const amber = Color(0xffe8bd77);
    final pen = Paint()..strokeCap = StrokeCap.round;

    void block(double x, double y, double w, double h, Color fill,
        [double radius = 3]) {
      final shape =
          RRect.fromLTRBR(x, y, x + w, y + h, Radius.circular(radius));
      canvas.drawRRect(shape, pen..color = fill);
    }

    void line(double x, double y, double x2, double y2, [Color color = ink]) {
      canvas.drawLine(
          Offset(x, y),
          Offset(x2, y2),
          pen
            ..color = color
            ..strokeWidth = 2);
    }

    void dot(double x, double y, double radius, Color color) {
      canvas.drawCircle(Offset(x, y), radius, pen..color = color);
    }

    void house(double x, double y, Color fill) {
      block(x, y + 15, 29, 33, fill);
      canvas.drawPath(
        Path()
          ..moveTo(x - 3, y + 16)
          ..lineTo(x + 14, y)
          ..lineTo(x + 33, y + 16)
          ..close(),
        pen..color = ink,
      );
      block(x + 6, y + 23, 6, 7, cream);
      block(x + 17, y + 23, 6, 7, cream);
      block(x + 13, y + 36, 7, 12, ink);
    }

    void tree(double x, double y) {
      line(x, y, x, y + 26);
      dot(x, y, 12, sage);
      dot(x - 7, y + 5, 6, sage);
      line(x, y + 6, x, y + 25, green);
    }

    void coin(double x, double y, double radius) {
      dot(x, y, radius, amber);
      line(x - 4, y - 5, x + 4, y - 5);
      line(x - 4, y - 1, x + 4, y - 1);
      line(x - 4, y + 1, x + 3, y + 7);
    }

    line(8, 69, 143, 69, sage);
    switch (scene) {
      case HouseholdScene.collection:
        house(17, 14, sage);
        house(48, 8, blue);
        block(55, 36, 48, 25, green);
        block(103, 43, 23, 18, ink);
        block(107, 46, 12, 8, blue);
        block(68, 42, 20, 13, cream);
        line(72, 48, 83, 48, green);
        dot(68, 63, 7, ink);
        dot(113, 63, 7, ink);
        dot(68, 63, 2.5, cream);
        dot(113, 63, 2.5, cream);
        block(131, 49, 10, 18, amber);
      case HouseholdScene.devices:
        block(21, 12, 72, 46, ink, 5);
        block(26, 17, 62, 36, blue);
        block(14, 57, 86, 8, green);
        block(99, 26, 26, 42, ink, 5);
        block(103, 31, 18, 29, sage);
        dot(112, 64, 1.5, cream);
        block(48, 26, 18, 17, green);
        for (final y in [29.0, 34.0, 40.0]) {
          line(42, y, 73, y, green);
        }
        block(52, 30, 10, 9, cream);
      case HouseholdScene.prices:
        block(20, 11, 97, 51, cream, 6);
        line(32, 51, 99, 51);
        line(32, 51, 32, 24);
        block(43, 42, 9, 8, sage);
        block(57, 35, 9, 15, sage);
        block(72, 40, 9, 10, sage);
        block(86, 28, 9, 22, sage);
        line(47, 36, 61, 28, green);
        line(61, 28, 75, 32, green);
        line(75, 32, 91, 21, green);
        coin(117, 48, 17);
      case HouseholdScene.guide:
        block(26, 20, 93, 44, green, 6);
        block(31, 15, 42, 44, cream);
        block(73, 15, 41, 44, cream);
        line(73, 17, 73, 61, green);
        line(40, 28, 61, 28, green);
        line(40, 36, 65, 36, green);
        line(40, 44, 57, 44, green);
        dot(94, 37, 12, sage);
        line(89, 37, 93, 41);
        line(93, 41, 100, 33);
      case HouseholdScene.calendar:
        block(42, 15, 65, 49, green, 6);
        block(47, 27, 55, 31, cream);
        line(58, 11, 58, 23);
        line(92, 11, 92, 23);
        for (final y in [35.0, 46.0]) {
          for (final x in [55.0, 66.0, 77.0, 88.0]) {
            block(x, y, 6, 6, x == 77 && y == 46 ? green : sage);
          }
        }
      case HouseholdScene.impact:
        tree(20, 39);
        house(42, 16, cream);
        house(73, 22, blue);
        tree(125, 35);
        block(93, 52, 14, 16, sage);
        line(91, 52, 109, 52, green);
        block(32, 56, 13, 12, amber);
    }
  }

  @override
  bool shouldRepaint(_IllustrationPainter oldDelegate) =>
      scene != oldDelegate.scene;
}
