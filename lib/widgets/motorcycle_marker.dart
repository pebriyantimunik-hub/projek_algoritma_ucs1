import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../utils/constants.dart';

/// Widget ikon pengendara motor bergaya navigasi modern (menghadap arah gerak)
/// yang diputar sesuai sudut [bearingDegrees] pada jalur rute UCS.
class MotorcycleMarker extends StatelessWidget {
  const MotorcycleMarker({
    super.key,
    required this.bearingDegrees,
    this.isMoving = false,
    this.size = 48,
  });

  final double bearingDegrees;
  final bool isMoving;
  final double size;

  @override
  Widget build(BuildContext context) {
    final radians = bearingDegrees * math.pi / 180.0;

    return SizedBox(
      width: size + 16,
      height: size + 16,
      child: Stack(
        alignment: Alignment.center,
        children: [
          // Halo biru di bawah ikon motor agar mudah terlihat di atas peta
          AnimatedContainer(
            duration: const Duration(milliseconds: 220),
            width: isMoving ? size + 14 : size + 6,
            height: isMoving ? size + 14 : size + 6,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: AppConstants.primaryBlue.withValues(
                alpha: isMoving ? 0.24 : 0.14,
              ),
              border: Border.all(
                color: AppConstants.primaryBlue.withValues(alpha: 0.45),
                width: 1.5,
              ),
            ),
          ),
          Transform.rotate(
            angle: radians,
            child: CustomPaint(
              size: Size(size, size),
              painter: _MotorcycleRiderPainter(),
            ),
          ),
        ],
      ),
    );
  }
}

/// Menggambar ilustrasi top-down / rear-top pengendara motor berjaket biru
/// dan helm perak/putih menghadap ke atas (0 derajat / arah gerak).
class _MotorcycleRiderPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final cx = w / 2;

    // Bayangan motor di aspal
    final shadowPaint = Paint()
      ..color = Colors.black.withValues(alpha: 0.26)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3);
    canvas.drawOval(
      Rect.fromCenter(center: Offset(cx, h * 0.54), width: w * 0.46, height: h * 0.72),
      shadowPaint,
    );

    // Ban depan (menunjuk arah perjalanan ke atas)
    final tirePaint = Paint()..color = const Color(0xFF1E293B);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset(cx, h * 0.17), width: w * 0.14, height: h * 0.22),
        const Radius.circular(4),
      ),
      tirePaint,
    );

    // Ban belakang
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset(cx, h * 0.80), width: w * 0.17, height: h * 0.24),
        const Radius.circular(5),
      ),
      tirePaint,
    );

    // Bodi & fairing motor biru
    final bikeBodyPaint = Paint()..color = AppConstants.primaryBlue;
    final bikeOutline = Paint()
      ..color = AppConstants.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4;
    final bodyRRect = RRect.fromRectAndRadius(
      Rect.fromCenter(center: Offset(cx, h * 0.48), width: w * 0.28, height: h * 0.54),
      const Radius.circular(8),
    );
    canvas.drawRRect(bodyRRect, bikeBodyPaint);
    canvas.drawRRect(bodyRRect, bikeOutline);

    // Lampu depan motor (kuning terang)
    canvas.drawOval(
      Rect.fromCenter(center: Offset(cx, h * 0.21), width: w * 0.14, height: h * 0.06),
      Paint()..color = const Color(0xFFFDE047),
    );

    // Stang / setir motor kiri & kanan
    final handlebarPaint = Paint()
      ..color = const Color(0xFF0F172A)
      ..strokeWidth = 3.2
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(
      Offset(cx - w * 0.26, h * 0.30),
      Offset(cx + w * 0.26, h * 0.30),
      handlebarPaint,
    );

    // Kaca spion kecil
    final mirrorPaint = Paint()..color = const Color(0xFF64748B);
    canvas.drawCircle(Offset(cx - w * 0.26, h * 0.27), w * 0.04, mirrorPaint);
    canvas.drawCircle(Offset(cx + w * 0.26, h * 0.27), w * 0.04, mirrorPaint);

    // Bahu & lengan pengendara (jaket gelap + garis biru)
    final jacketPaint = Paint()..color = const Color(0xFF1E293B);
    final armPath = Path()
      ..moveTo(cx - w * 0.25, h * 0.31)
      ..quadraticBezierTo(cx - w * 0.28, h * 0.46, cx - w * 0.14, h * 0.58)
      ..lineTo(cx + w * 0.14, h * 0.58)
      ..quadraticBezierTo(cx + w * 0.28, h * 0.46, cx + w * 0.25, h * 0.31)
      ..quadraticBezierTo(cx, h * 0.40, cx - w * 0.25, h * 0.31)
      ..close();
    canvas.drawPath(armPath, jacketPaint);

    // Aksen jaket biru di punggung pengendara
    final jacketStripe = Path()
      ..moveTo(cx - w * 0.10, h * 0.43)
      ..lineTo(cx + w * 0.10, h * 0.43)
      ..lineTo(cx + w * 0.07, h * 0.58)
      ..lineTo(cx - w * 0.07, h * 0.58)
      ..close();
    canvas.drawPath(jacketStripe, Paint()..color = const Color(0xFF38BDF8));

    // Kaki / lutut pengendara di sisi kiri dan kanan jok
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset(cx - w * 0.16, h * 0.65), width: w * 0.11, height: h * 0.16),
        const Radius.circular(4),
      ),
      jacketPaint,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset(cx + w * 0.16, h * 0.65), width: w * 0.11, height: h * 0.16),
        const Radius.circular(4),
      ),
      jacketPaint,
    );

    // Helm pengendara (perak/putih dengan visor menghadap ke depan)
    final helmetCenter = Offset(cx, h * 0.46);
    final helmetRadius = w * 0.155;
    canvas.drawCircle(
      helmetCenter,
      helmetRadius,
      Paint()..color = const Color(0xFFE2E8F0),
    );
    canvas.drawCircle(
      helmetCenter,
      helmetRadius,
      Paint()
        ..color = const Color(0xFF0F172A)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4,
    );

    // Visor gelap di bagian depan helm (mengarah ke atas)
    final visorRect = Rect.fromCenter(
      center: Offset(cx, h * 0.40),
      width: w * 0.22,
      height: h * 0.09,
    );
    canvas.drawArc(visorRect, math.pi, math.pi, false, Paint()..color = const Color(0xFF0F172A));
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
