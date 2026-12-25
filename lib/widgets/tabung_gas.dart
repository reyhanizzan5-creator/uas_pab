import 'package:material_ui/material_ui.dart';

class TabungGas extends StatelessWidget {
  final double tinggi;
  const TabungGas({super.key, this.tinggi = 100});

  @override
  Widget build(BuildContext context) =>
      CustomPaint(size: Size(tinggi * 0.82, tinggi), painter: _TabungPainter());
}

class _TabungPainter extends CustomPainter {
  static const _terang = Color(0xFFA6DC6A);
  static const _badan = Color(0xFF7DC242);
  static const _gelap = Color(0xFF4E8F2A);

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    RRect kotak(double l, double t, double r, double b, double sudut) =>
        RRect.fromLTRBR(
            w * l, h * t, w * r, h * b, Radius.circular(w * sudut));
    Paint isi(Color c) => Paint()..color = c;

    canvas.drawRRect(
        kotak(.25, .04, .75, .32, .1),
        Paint()
          ..color = _badan
          ..style = PaintingStyle.stroke
          ..strokeWidth = w * .07);
    canvas.drawRRect(kotak(.43, .09, .57, .24, .03), isi(const Color(0xFFDDE2E8)));
    canvas.drawRRect(kotak(.2, .84, .8, .99, .05), isi(_gelap));

    final badan = Rect.fromLTRB(w * .03, h * .2, w * .97, h * .92);
    canvas.drawRRect(
      RRect.fromRectAndRadius(badan, Radius.elliptical(w * .38, h * .24)),
      Paint()
        ..shader = const LinearGradient(colors: [_terang, _badan, _gelap])
            .createShader(badan),
    );
    canvas.drawRect(Rect.fromLTRB(w * .03, h * .535, w * .97, h * .565),
        isi(_gelap.withValues(alpha: .6)));
    canvas.drawRRect(
        kotak(.15, .31, .23, .78, .04), isi(Colors.white.withValues(alpha: .35)));

    final tulisan = TextPainter(
      text: TextSpan(
        text: '3 kg',
        style: TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.w900,
            fontSize: h * .15),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tulisan.paint(canvas, Offset((w - tulisan.width) / 2, h * .61));
    tulisan.dispose();
  }

  @override
  bool shouldRepaint(_TabungPainter oldDelegate) => false;
}
