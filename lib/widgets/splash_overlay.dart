import 'package:material_ui/material_ui.dart';
import 'package:google_fonts/google_fonts.dart';

/// 具動態漸層與透明淡入淡出效果的啟動畫面包裝器
class SplashScreenWrapper extends StatefulWidget {
  final Widget Function(BuildContext context, bool splashFinished) builder;
  final Duration displayDuration;

  const SplashScreenWrapper({
    super.key,
    required this.builder,
    this.displayDuration = const Duration(milliseconds: 3500),
  });

  @override
  State<SplashScreenWrapper> createState() => _SplashScreenWrapperState();
}

class _SplashScreenWrapperState extends State<SplashScreenWrapper>
    with TickerProviderStateMixin {
  late final AnimationController _gradientController;
  late final AnimationController _enterController;
  late final AnimationController _exitController;

  late final Animation<double> _enterFade;
  late final Animation<double> _enterScale;
  late final Animation<double> _pulseOpacity;
  late final Animation<double> _exitFade;

  bool _showSplash = true;

  @override
  void initState() {
    super.initState();

    // 動態漸層與呼吸透明動畫
    _gradientController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1800),
    )..repeat(reverse: true);

    // 進入淡入與縮放動畫
    _enterController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 700),
    );
    _enterFade = CurvedAnimation(
      parent: _enterController,
      curve: Curves.easeOut,
    );
    _enterScale = Tween<double>(begin: 0.88, end: 1.0).animate(
      CurvedAnimation(
        parent: _enterController,
        curve: Curves.easeOutBack,
      ),
    );

    _pulseOpacity = Tween<double>(begin: 0.42, end: 1.0).animate(
      CurvedAnimation(
        parent: _gradientController,
        curve: Curves.easeInOut,
      ),
    );

    // 結束漸層透明淡出動畫
    _exitController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 650),
    );
    _exitFade = Tween<double>(begin: 1.0, end: 0.0).animate(
      CurvedAnimation(
        parent: _exitController,
        curve: Curves.easeOutCubic,
      ),
    );

    _enterController.forward();

    Future<void>.delayed(widget.displayDuration, () async {
      if (!mounted) return;
      await _exitController.forward();
      if (mounted) {
        setState(() {
          _showSplash = false;
        });
      }
    });
  }

  @override
  void dispose() {
    _gradientController.dispose();
    _enterController.dispose();
    _exitController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        widget.builder(context, !_showSplash),
        if (_showSplash)
          Positioned.fill(
            child: FadeTransition(
              opacity: _exitFade,
              child: AnimatedBuilder(
                animation: _gradientController,
                builder: (context, _) {
                  final t = _gradientController.value;
                  return Container(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment(-1.0 + t * 0.6, -1.0),
                        end: Alignment(1.0, 1.0 - t * 0.6),
                        colors: [
                          Color.lerp(
                            const Color(0xFFFFF8D6),
                            const Color(0xFFFFE57F),
                            t,
                          )!,
                          Color.lerp(
                            const Color(0xFFFFD700),
                            const Color(0xFFFFCA28),
                            t,
                          )!,
                          Color.lerp(
                            const Color(0xFFFFB300),
                            const Color(0xFFFFD54F),
                            t,
                          )!,
                        ],
                      ),
                    ),
                    child: Stack(
                      children: [
                        // 柔和動態透明光暈
                        Positioned(
                          top: -60 + t * 30,
                          right: -40 + t * 20,
                          child: Container(
                            width: 240,
                            height: 240,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: Colors.white.withAlpha(
                                (55 + t * 40).round(),
                              ),
                            ),
                          ),
                        ),
                        Positioned(
                          bottom: -80 + (1 - t) * 30,
                          left: -50 + (1 - t) * 20,
                          child: Container(
                            width: 280,
                            height: 280,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: Colors.white.withAlpha(
                                (45 + (1 - t) * 40).round(),
                              ),
                            ),
                          ),
                        ),

                        // 主視覺內容
                        Center(
                          child: FadeTransition(
                            opacity: _enterFade,
                            child: ScaleTransition(
                              scale: _enterScale,
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  // Ubike 3D 圖示（大圓角＋柔光漸層外框）
                                  Container(
                                    width: 132,
                                    height: 132,
                                    padding: const EdgeInsets.all(4),
                                    decoration: BoxDecoration(
                                      borderRadius: BorderRadius.circular(36),
                                      gradient: const LinearGradient(
                                        begin: Alignment.topLeft,
                                        end: Alignment.bottomRight,
                                        colors: [
                                          Color(0xFFFFFFFF),
                                          Color(0xFFFFF8DC),
                                          Color(0xFFFFE082),
                                        ],
                                      ),
                                      boxShadow: [
                                        BoxShadow(
                                          color: const Color(0xFFB45309)
                                              .withAlpha(42),
                                          blurRadius: 28,
                                          spreadRadius: 1,
                                          offset: const Offset(0, 12),
                                        ),
                                        BoxShadow(
                                          color: Colors.white.withAlpha(180),
                                          blurRadius: 12,
                                          offset: const Offset(0, -3),
                                        ),
                                      ],
                                    ),
                                    child: ClipRRect(
                                      borderRadius: BorderRadius.circular(32),
                                      child: Stack(
                                        fit: StackFit.expand,
                                        children: [
                                          Image.asset(
                                            'assets/ubike_app_icon.png',
                                            fit: BoxFit.cover,
                                          ),
                                          // 柔和頂部漸層光澤，讓邊緣與圓角更溫潤立體
                                          IgnorePointer(
                                            child: DecoratedBox(
                                              decoration: BoxDecoration(
                                                borderRadius:
                                                    BorderRadius.circular(32),
                                                gradient: LinearGradient(
                                                  begin: Alignment.topCenter,
                                                  end: Alignment.bottomCenter,
                                                  stops: const [0.0, 0.45, 1.0],
                                                  colors: [
                                                    Colors.white.withAlpha(55),
                                                    Colors.transparent,
                                                    Colors.black.withAlpha(18),
                                                  ],
                                                ),
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 22),

                                  // 主標題：Ubike 查詢 v1.3.0（紅色）
                                  Text(
                                    'Ubike 查詢 v1.3.0',
                                    style: GoogleFonts.notoSansTc(
                                      fontSize: 25,
                                      fontWeight: FontWeight.w800,
                                      color: const Color(0xFFDC2626),
                                      letterSpacing: 1.1,
                                    ),
                                  ),
                                  const SizedBox(height: 8),

                                  // 副標：made by（藍色）梅問題 ©（黑色）
                                  Text.rich(
                                    TextSpan(
                                      style: GoogleFonts.notoSansTc(
                                        fontSize: 13.5,
                                        fontWeight: FontWeight.w600,
                                        letterSpacing: 1.2,
                                      ),
                                      children: const [
                                        TextSpan(
                                          text: 'made by ',
                                          style: TextStyle(
                                            color: Color(0xFF1D4ED8),
                                          ),
                                        ),
                                        TextSpan(
                                          text: '梅問題 ©',
                                          style: TextStyle(
                                            color: Color(0xFF0F172A),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(height: 30),

                                  // 動態漸層透明載入條
                                  FadeTransition(
                                    opacity: _pulseOpacity,
                                    child: Column(
                                      children: [
                                        Container(
                                          width: 150,
                                          height: 5,
                                          decoration: BoxDecoration(
                                            borderRadius:
                                                BorderRadius.circular(999),
                                            gradient: LinearGradient(
                                              begin: Alignment(-1.0 + t * 2.0, 0),
                                              end: Alignment(1.0 + t * 2.0, 0),
                                              colors: [
                                                const Color(0xFF0F172A)
                                                    .withAlpha(40),
                                                const Color(0xFF0F172A)
                                                    .withAlpha(210),
                                                const Color(0xFF0F172A)
                                                    .withAlpha(40),
                                              ],
                                            ),
                                          ),
                                        ),
                                        const SizedBox(height: 10),
                                        Text(
                                          '載入地圖中...',
                                          style: GoogleFonts.notoSansTc(
                                            fontSize: 12.5,
                                            fontWeight: FontWeight.w500,
                                            color: const Color(0xFF334155)
                                                .withAlpha(200),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
          ),
      ],
    );
  }
}
