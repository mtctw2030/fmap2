import 'dart:ui' as ui;
import 'dart:typed_data';
import 'package:material_ui/material_ui.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

class MarkerHelper {
  static Future<BitmapDescriptor> getBikeIcon(Color color, double size) async {
    final ui.PictureRecorder pictureRecorder = ui.PictureRecorder();
    final Canvas canvas = Canvas(pictureRecorder);
    final double radius = size / 2;

    // 繪製背景發光 (Halo)
    final Paint haloPaint = Paint()
      ..color = Colors.white.withAlpha(230)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3);
    canvas.drawCircle(Offset(radius * 0.6, radius * 1.4), radius * 0.45, haloPaint);
    canvas.drawCircle(Offset(radius * 1.4, radius * 1.4), radius * 0.45, haloPaint);

    // 繪製輪胎 (狀態顏色)
    final Paint wheelPaint = Paint()
      ..color = color
      ..style = PaintingStyle.fill;
    final Paint borderPaint = Paint()
      ..color = const Color(0xFF0F172A)
      ..style = PaintingStyle.stroke
      ..strokeWidth = size * 0.04;

    canvas.drawCircle(Offset(radius * 0.6, radius * 1.4), radius * 0.35, wheelPaint);
    canvas.drawCircle(Offset(radius * 0.6, radius * 1.4), radius * 0.35, borderPaint);
    canvas.drawCircle(Offset(radius * 1.4, radius * 1.4), radius * 0.35, wheelPaint);
    canvas.drawCircle(Offset(radius * 1.4, radius * 1.4), radius * 0.35, borderPaint);

    // 繪製台中 YouBike 特色黃色輪框
    final Paint rimPaint = Paint()
      ..color = const Color(0xFFFFD700)
      ..style = PaintingStyle.stroke
      ..strokeWidth = size * 0.06;
    canvas.drawCircle(Offset(radius * 0.6, radius * 1.4), radius * 0.28, rimPaint);
    canvas.drawCircle(Offset(radius * 1.4, radius * 1.4), radius * 0.28, rimPaint);

    // 繪製黑色車架
    final Paint framePaint = Paint()
      ..color = const Color(0xFF0F172A)
      ..style = PaintingStyle.stroke
      ..strokeWidth = size * 0.08
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final Path path = Path();
    path.moveTo(radius * 0.6, radius * 1.4);
    path.lineTo(radius * 0.95, radius * 0.8);
    path.lineTo(radius * 1.3, radius * 0.8);
    path.lineTo(radius * 1.4, radius * 1.4);
    
    path.moveTo(radius * 0.95, radius * 0.8);
    path.lineTo(radius * 1.15, radius * 1.2);
    
    path.moveTo(radius * 0.75, radius * 1.05);
    path.lineTo(radius * 1.15, radius * 1.05);
    
    canvas.drawPath(path, framePaint);

    // 繪製車座
    final Paint seatPaint = Paint()
      ..color = const Color(0xFF111827)
      ..style = PaintingStyle.fill;
    canvas.drawRRect(
      RRect.fromLTRBR(radius * 0.9, radius * 0.6, radius * 1.15, radius * 0.7, const Radius.circular(2)),
      seatPaint
    );

    // 繪製黃色置物盒 (台中特色)
    final Paint basketPaint = Paint()
      ..color = const Color(0xFFFFD700)
      ..style = PaintingStyle.fill;
    canvas.drawRRect(
      RRect.fromLTRBR(radius * 1.5, radius * 0.7, radius * 1.85, radius * 0.95, const Radius.circular(1)),
      basketPaint
    );
    canvas.drawRRect(
      RRect.fromLTRBR(radius * 1.5, radius * 0.7, radius * 1.85, radius * 0.95, const Radius.circular(1)),
      borderPaint..strokeWidth = size * 0.02
    );

    final ui.Image image = await pictureRecorder.endRecording().toImage(size.toInt(), size.toInt());
    final ByteData? byteData = await image.toByteData(format: ui.ImageByteFormat.png);
    return BitmapDescriptor.bytes(byteData!.buffer.asUint8List());
  }
}
