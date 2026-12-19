import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:material_ui/material_ui.dart';

class MarkerHelper {
  static Color _lighten(Color c, double amount) {
    final hsl = HSLColor.fromColor(c);
    return hsl
        .withLightness((hsl.lightness + amount).clamp(0.0, 1.0))
        .toColor();
  }

  static Color _darken(Color c, double amount) {
    final hsl = HSLColor.fromColor(c);
    return hsl
        .withLightness((hsl.lightness - amount).clamp(0.0, 1.0))
        .toColor();
  }

  static Future<BitmapDescriptor> getBikeIcon(Color color, double size) async {
    final ui.PictureRecorder pictureRecorder = ui.PictureRecorder();
    final Canvas canvas = Canvas(pictureRecorder);
    final double s = size;

    final Offset leftWheel = Offset(s * 0.29, s * 0.67);
    final Offset rightWheel = Offset(s * 0.69, s * 0.67);
    final double outerR = s * 0.205;
    final double tireR = s * 0.184;
    final double hubR = s * 0.104;

    // 1. 白色外暈 + 底部立體陰影（維持地圖高可見度）
    final Paint haloPaint = Paint()
      ..color = Colors.white.withAlpha(235)
      ..maskFilter = MaskFilter.blur(BlurStyle.normal, s * 0.045);
    canvas.drawCircle(leftWheel, outerR * 1.12, haloPaint);
    canvas.drawCircle(rightWheel, outerR * 1.12, haloPaint);

    final Paint shadowPaint = Paint()
      ..color = const Color(0xFF0F172A).withAlpha(65)
      ..maskFilter = MaskFilter.blur(BlurStyle.normal, s * 0.035);
    canvas.drawCircle(leftWheel.translate(0, s * 0.03), outerR * 0.98, shadowPaint);
    canvas.drawCircle(rightWheel.translate(0, s * 0.03), outerR * 0.98, shadowPaint);

    // 2. 雙輪繪製（深黑外框 + 立體漸層黃色輪胎 + 狀態色立體輪心）
    void drawWheel(Offset center) {
      // 深色金屬外框
      final Paint outerRimPaint = Paint()
        ..shader = ui.Gradient.linear(
          center.translate(0, -outerR),
          center.translate(0, outerR),
          const [Color(0xFF334155), Color(0xFF1A242D), Color(0xFF0B1117)],
          const [0.0, 0.5, 1.0],
        );
      canvas.drawCircle(center, outerR, outerRimPaint);

      // 台中 YouBike 特色黃色立體輪胎
      final Paint tirePaint = Paint()
        ..shader = ui.Gradient.radial(
          center.translate(-tireR * 0.2, -tireR * 0.25),
          tireR * 1.35,
          const [Color(0xFFFFF275), Color(0xFFFFD41D), Color(0xFFE09F00)],
          const [0.0, 0.55, 1.0],
        );
      canvas.drawCircle(center, tireR, tirePaint);

      // 輪胎頂部反光弧線
      final Paint tireHighlight = Paint()
        ..color = Colors.white.withAlpha(155)
        ..style = PaintingStyle.stroke
        ..strokeWidth = s * 0.018
        ..strokeCap = StrokeCap.round;
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: tireR * 0.78),
        -math.pi * 0.78,
        math.pi * 0.56,
        false,
        tireHighlight,
      );

      // 狀態色輪心暗邊（增加立體凹陷感）
      final Paint hubEdgePaint = Paint()
        ..color = _darken(color, 0.22).withAlpha(160);
      canvas.drawCircle(center, hubR * 1.08, hubEdgePaint);

      // 狀態色立體漸層輪心（綠/黃/橘/紅）
      final Paint hubPaint = Paint()
        ..shader = ui.Gradient.radial(
          center.translate(-hubR * 0.25, -hubR * 0.28),
          hubR * 1.4,
          [_lighten(color, 0.16), color, _darken(color, 0.16)],
          const [0.0, 0.55, 1.0],
        );
      canvas.drawCircle(center, hubR, hubPaint);

      // 輪心微反光
      final Paint hubHighlight = Paint()
        ..color = Colors.white.withAlpha(115)
        ..style = PaintingStyle.stroke
        ..strokeWidth = s * 0.013
        ..strokeCap = StrokeCap.round;
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: hubR * 0.7),
        -math.pi * 0.78,
        math.pi * 0.52,
        false,
        hubHighlight,
      );
    }

    drawWheel(leftWheel);
    drawWheel(rightWheel);

    // 3. 立體車架（深色金屬黑外框 + 亮白立體內芯 + 細緻高光）
    final Path framePath = Path()
      ..moveTo(leftWheel.dx, leftWheel.dy)
      ..lineTo(s * 0.425, s * 0.36)
      ..lineTo(s * 0.585, s * 0.36)
      ..lineTo(rightWheel.dx, rightWheel.dy)
      ..moveTo(s * 0.425, s * 0.36)
      ..lineTo(s * 0.495, s * 0.56)
      ..moveTo(s * 0.36, s * 0.49)
      ..lineTo(s * 0.505, s * 0.49);

    // 車架陰影
    final Paint frameShadowPaint = Paint()
      ..color = const Color(0xFF0F172A).withAlpha(75)
      ..style = PaintingStyle.stroke
      ..strokeWidth = s * 0.092
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..maskFilter = MaskFilter.blur(BlurStyle.normal, s * 0.02);
    canvas.save();
    canvas.translate(0, s * 0.018);
    canvas.drawPath(framePath, frameShadowPaint);
    canvas.restore();

    // 車架深色金屬外框
    final Paint frameOuterPaint = Paint()
      ..shader = ui.Gradient.linear(
        Offset(0, s * 0.32),
        Offset(0, s * 0.70),
        const [Color(0xFF2D3A46), Color(0xFF151E26), Color(0xFF0A1016)],
        const [0.0, 0.5, 1.0],
      )
      ..style = PaintingStyle.stroke
      ..strokeWidth = s * 0.088
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas.drawPath(framePath, frameOuterPaint);

    // 車架亮白立體內芯（比照 3D 質感圖標）
    final Paint frameWhitePaint = Paint()
      ..shader = ui.Gradient.linear(
        Offset(0, s * 0.34),
        Offset(0, s * 0.68),
        const [Color(0xFFFFFFFF), Color(0xFFF1F5F9), Color(0xFFCBD5E1)],
        const [0.0, 0.65, 1.0],
      )
      ..style = PaintingStyle.stroke
      ..strokeWidth = s * 0.048
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas.drawPath(framePath, frameWhitePaint);

    // 車架頂部細白高光
    final Paint frameGlossPaint = Paint()
      ..color = Colors.white.withAlpha(210)
      ..style = PaintingStyle.stroke
      ..strokeWidth = s * 0.014
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas.drawPath(framePath, frameGlossPaint);

    // 4. 圓潤立體黑色座墊
    final RRect seatRect = RRect.fromLTRBR(
      s * 0.35,
      s * 0.215,
      s * 0.53,
      s * 0.305,
      Radius.circular(s * 0.045),
    );
    final Paint seatPaint = Paint()
      ..shader = ui.Gradient.linear(
        Offset(0, s * 0.215),
        Offset(0, s * 0.305),
        const [Color(0xFF334155), Color(0xFF1A242D), Color(0xFF0B1117)],
        const [0.0, 0.5, 1.0],
      );
    canvas.drawRRect(seatRect, seatPaint);

    final RRect seatGloss = RRect.fromLTRBR(
      s * 0.375,
      s * 0.228,
      s * 0.505,
      s * 0.248,
      Radius.circular(s * 0.01),
    );
    canvas.drawRRect(seatGloss, Paint()..color = Colors.white.withAlpha(80));

    // 5. 前置物盒（深黑立體外框 + 上下兩條立體黃色區塊）
    final RRect basketOuter = RRect.fromLTRBR(
      s * 0.70,
      s * 0.27,
      s * 0.91,
      s * 0.46,
      Radius.circular(s * 0.042),
    );
    canvas.drawRRect(
      basketOuter.shift(Offset(0, s * 0.015)),
      Paint()
        ..color = const Color(0xFF0F172A).withAlpha(65)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, s * 0.018),
    );
    canvas.drawRRect(basketOuter, seatPaint);

    final Paint basketBarPaint = Paint()
      ..shader = ui.Gradient.linear(
        Offset(0, s * 0.295),
        Offset(0, s * 0.435),
        const [Color(0xFFFFEE58), Color(0xFFFFCA0A), Color(0xFFDC9B00)],
        const [0.0, 0.55, 1.0],
      );
    final RRect topBar = RRect.fromLTRBR(
      s * 0.728,
      s * 0.298,
      s * 0.882,
      s * 0.358,
      Radius.circular(s * 0.018),
    );
    final RRect bottomBar = RRect.fromLTRBR(
      s * 0.728,
      s * 0.372,
      s * 0.882,
      s * 0.432,
      Radius.circular(s * 0.018),
    );
    canvas.drawRRect(topBar, basketBarPaint);
    canvas.drawRRect(bottomBar, basketBarPaint);

    // 置物盒黃條細高光
    final Paint barGloss = Paint()..color = Colors.white.withAlpha(120);
    canvas.drawRRect(
      RRect.fromLTRBR(
        s * 0.742,
        s * 0.306,
        s * 0.868,
        s * 0.320,
        Radius.circular(s * 0.008),
      ),
      barGloss,
    );
    canvas.drawRRect(
      RRect.fromLTRBR(
        s * 0.742,
        s * 0.380,
        s * 0.868,
        s * 0.394,
        Radius.circular(s * 0.008),
      ),
      barGloss,
    );

    final ui.Image image =
        await pictureRecorder.endRecording().toImage(s.toInt(), s.toInt());
    final ByteData? byteData =
        await image.toByteData(format: ui.ImageByteFormat.png);
    return BitmapDescriptor.bytes(byteData!.buffer.asUint8List());
  }
}
