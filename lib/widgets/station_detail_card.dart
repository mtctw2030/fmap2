import 'package:material_ui/material_ui.dart';
import 'package:google_fonts/google_fonts.dart';
import '../ubike_service.dart';

/// 點擊單車站點後顯示的詳細資訊卡片
class StationDetailCard extends StatelessWidget {
  final YouBikeStation station;
  final VoidCallback onClose;
  final bool isFavorite;
  final VoidCallback? onToggleFavorite;
  final bool isRefreshing;
  final VoidCallback? onRefresh;

  const StationDetailCard({
    super.key,
    required this.station,
    required this.onClose,
    this.isFavorite = false,
    this.onToggleFavorite,
    this.isRefreshing = false,
    this.onRefresh,
  });

  @override
  Widget build(BuildContext context) {
    final status = _resolveStatus();
    final distanceText = _formatDistance(station.distance);
    final updateTimeText = _formatUpdateTime(station.lastUpdate);

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 460),
        child: Material(
          color: Colors.transparent,
          child: Container(
            margin: const EdgeInsets.symmetric(horizontal: 16),
            padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(20),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withAlpha(38),
                  blurRadius: 20,
                  offset: const Offset(0, 8),
                ),
              ],
              border: Border.all(color: const Color(0xFFE2E8F0)),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // 頂部狀態標籤與關閉按鈕
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: status.bgColor,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        status.label,
                        style: GoogleFonts.notoSansTc(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: status.textColor,
                        ),
                      ),
                    ),
                    const Spacer(),
                    if (onToggleFavorite != null) ...[
                      InkWell(
                        onTap: onToggleFavorite,
                        borderRadius: BorderRadius.circular(20),
                        child: Padding(
                          padding: const EdgeInsets.all(4),
                          child: Icon(
                            isFavorite
                                ? Icons.star_rounded
                                : Icons.star_outline_rounded,
                            size: 24,
                            color: isFavorite
                                ? const Color(0xFFF59E0B)
                                : const Color(0xFF94A3B8),
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                    ],
                    InkWell(
                      onTap: onClose,
                      borderRadius: BorderRadius.circular(20),
                      child: const Padding(
                        padding: EdgeInsets.all(4),
                        child: Icon(
                          Icons.close_rounded,
                          size: 22,
                          color: Color(0xFF64748B),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),

                // 站點名稱
                Text(
                  '🚲 ${station.name}',
                  style: GoogleFonts.notoSansTc(
                    fontSize: 19,
                    fontWeight: FontWeight.w800,
                    color: const Color(0xFF0F172A),
                    height: 1.25,
                  ),
                ),
                const SizedBox(height: 6),

                // 地址
                if (station.address.isNotEmpty) ...[
                  Text(
                    '📍 ${station.address}',
                    style: GoogleFonts.notoSansTc(
                      fontSize: 13.5,
                      color: const Color(0xFF475569),
                      height: 1.35,
                    ),
                  ),
                  const SizedBox(height: 4),
                ],

                // 距離與步行時間
                Text(
                  '🚶 距離 $distanceText · ⏱️ 步行約 ${station.walkTime} 分鐘',
                  style: GoogleFonts.notoSansTc(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                    color: const Color(0xFF334155),
                  ),
                ),
                const SizedBox(height: 14),

                // 車輛 / 電輔車 / 空位 數據方塊
                Row(
                  children: [
                    Expanded(
                      child: _StatTile(
                        emoji: '🚲',
                        label: '可借車輛',
                        count: '${station.bikes}',
                        unit: '台',
                        accentColor: station.bikes > 0
                            ? const Color(0xFF16A34A)
                            : const Color(0xFFDC2626),
                        bgColor: station.bikes > 0
                            ? const Color(0xFFF0FDF4)
                            : const Color(0xFFFEF2F2),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _StatTile(
                        emoji: '⚡',
                        label: '電輔車',
                        count: '${station.electricBikes}',
                        unit: '台',
                        accentColor: const Color(0xFF0284C7),
                        bgColor: const Color(0xFFF0F9FF),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _StatTile(
                        emoji: '🅿️',
                        label: '可還空位',
                        count: '${station.docks}',
                        unit: '位',
                        accentColor: station.docks > 0
                            ? const Color(0xFF4F46E5)
                            : const Color(0xFFDC2626),
                        bgColor: station.docks > 0
                            ? const Color(0xFFEEF2FF)
                            : const Color(0xFFFEF2F2),
                      ),
                    ),
                  ],
                ),

                // 底部列：單站即時更新按鈕 + 資料更新時間
                const SizedBox(height: 12),
                Row(
                  children: [
                    if (onRefresh != null)
                      InkWell(
                        onTap: isRefreshing ? null : onRefresh,
                        borderRadius: BorderRadius.circular(14),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF1F5F9),
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (isRefreshing)
                                const SizedBox(
                                  width: 13,
                                  height: 13,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Color(0xFF2563EB),
                                  ),
                                )
                              else
                                const Icon(
                                  Icons.refresh_rounded,
                                  size: 15,
                                  color: Color(0xFF2563EB),
                                ),
                              const SizedBox(width: 4),
                              Text(
                                isRefreshing ? '更新中...' : '即時更新',
                                style: GoogleFonts.notoSansTc(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: const Color(0xFF2563EB),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    const Spacer(),
                    if (updateTimeText.isNotEmpty)
                      Text(
                        '🕒 資料更新：$updateTimeText',
                        style: GoogleFonts.notoSansTc(
                          fontSize: 12,
                          color: const Color(0xFF64748B),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  _StationStatus _resolveStatus() {
    if (!station.isActive) {
      return const _StationStatus(
        label: '🔴 暫停營運中',
        bgColor: Color(0xFFFEE2E2),
        textColor: Color(0xFFB91C1C),
      );
    }
    if (station.docks == 0) {
      return const _StationStatus(
        label: '🔴 車位已滿（無法還車）',
        bgColor: Color(0xFFFEE2E2),
        textColor: Color(0xFFB91C1C),
      );
    }
    if (station.bikes == 0) {
      return const _StationStatus(
        label: '🟡 目前無車可借',
        bgColor: Color(0xFFFEF9C3),
        textColor: Color(0xFFA16207),
      );
    }
    if (station.bikes <= 2 || station.docks <= 2) {
      return const _StationStatus(
        label: '🟠 車輛或車位偏少',
        bgColor: Color(0xFFFFEDD5),
        textColor: Color(0xFFC2410C),
      );
    }
    return const _StationStatus(
      label: '🟢 正常營運・車位充足',
      bgColor: Color(0xFFDCFCE7),
      textColor: Color(0xFF15803D),
    );
  }

  String _formatDistance(double meters) {
    if (meters >= 1000) {
      return '${(meters / 1000).toStringAsFixed(2)} 公里';
    }
    return '${meters.round()} 公尺';
  }

  String _formatUpdateTime(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return '';
    final parsed = DateTime.tryParse(trimmed);
    if (parsed != null) {
      final local = parsed.toLocal();
      final hh = local.hour.toString().padLeft(2, '0');
      final mm = local.minute.toString().padLeft(2, '0');
      return '${local.month}/${local.day} $hh:$mm';
    }
    if (trimmed.length >= 14 && RegExp(r'^\d{14}$').hasMatch(trimmed)) {
      final month = int.tryParse(trimmed.substring(4, 6)) ?? 0;
      final day = int.tryParse(trimmed.substring(6, 8)) ?? 0;
      final hh = trimmed.substring(8, 10);
      final mm = trimmed.substring(10, 12);
      return '$month/$day $hh:$mm';
    }
    return trimmed;
  }
}

class _StationStatus {
  final String label;
  final Color bgColor;
  final Color textColor;

  const _StationStatus({
    required this.label,
    required this.bgColor,
    required this.textColor,
  });
}

class _StatTile extends StatelessWidget {
  final String emoji;
  final String label;
  final String count;
  final String unit;
  final Color accentColor;
  final Color bgColor;

  const _StatTile({
    required this.emoji,
    required this.label,
    required this.count,
    required this.unit,
    required this.accentColor,
    required this.bgColor,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: accentColor.withAlpha(45)),
      ),
      child: Column(
        children: [
          Text(
            '$emoji $label',
            style: GoogleFonts.notoSansTc(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: const Color(0xFF334155),
            ),
          ),
          const SizedBox(height: 4),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text(
                count,
                style: GoogleFonts.notoSansTc(
                  fontSize: 24,
                  fontWeight: FontWeight.w800,
                  color: accentColor,
                ),
              ),
              const SizedBox(width: 2),
              Text(
                unit,
                style: GoogleFonts.notoSansTc(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: accentColor,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
