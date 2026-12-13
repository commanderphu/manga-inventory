import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../providers/connectivity_provider.dart';
import '../theme/app_theme.dart';

/// Zeigt, warum die App gerade aus dem lokalen Cache arbeitet (#35):
/// kein Netz auf dem Gerät oder Netz da, aber der Server antwortet nicht.
class OfflineBanner extends ConsumerWidget {
  const OfflineBanner({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isOnline = ref.watch(isOnlineProvider);
    final serverReachable = ref.watch(serverReachableProvider).valueOrNull ?? true;
    final lastSync = ref.watch(lastSyncProvider).valueOrNull;

    if (isOnline && serverReachable) return const SizedBox.shrink();

    final icon = isOnline ? Icons.cloud_off : Icons.wifi_off;
    final title = isOnline ? 'Server nicht erreichbar' : 'Kein Netz';
    final detail = [
      'Änderungen werden nachgereicht',
      if (lastSync != null) 'Stand ${_formatLastSync(lastSync)}',
    ].join(' · ');

    return Container(
      color: BrandColors.warning,
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 16),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, color: BrandColors.deepNavy, size: 16),
          const SizedBox(width: 8),
          Flexible(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text(
                  detail,
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.white, fontSize: 11),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// „heute 14:32“, „gestern 09:10“ oder „03.12. 18:45“
  static String _formatLastSync(DateTime time) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final day = DateTime(time.year, time.month, time.day);
    final clock = DateFormat('HH:mm').format(time);
    if (day == today) return 'heute $clock';
    if (day == today.subtract(const Duration(days: 1))) return 'gestern $clock';
    return '${DateFormat('dd.MM.').format(time)} $clock';
  }
}
