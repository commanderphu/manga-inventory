import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter_cache_manager/flutter_cache_manager.dart';

/// Eigener Bild-Cache für Cover (#35).
///
/// Der Standard-Cache von `cached_network_image` hält nur 200 Bilder und
/// wirft sie nach 30 Tagen ohne Zugriff weg. Damit die ganze Sammlung auch
/// offline Cover zeigt, bekommen sie einen eigenen, großzügigeren Cache.
/// Ein Cover ist rund 20–100 KB groß, 1500 Stück also höchstens ~150 MB.
class CoverCache {
  CoverCache._();

  static const String _key = 'mangaCovers';

  static final CacheManager instance = CacheManager(
    Config(
      _key,
      // Erst nach einem Jahr ohne Anzeige löschen
      stalePeriod: const Duration(days: 365),
      maxNrOfCacheObjects: 1500,
    ),
  );

  static bool _prefetching = false;

  /// Lädt Cover, die noch nicht im Cache sind, im Hintergrund vorab – damit
  /// auch nie geöffnete Titel offline ein Cover haben.
  ///
  /// Nur im WLAN oder per Kabel, um kein mobiles Datenvolumen zu verbrauchen.
  /// Lädt nacheinander, überspringt Cover, die nicht erreichbar sind, und
  /// läuft nie doppelt.
  static Future<void> prefetch(Iterable<String> urls) async {
    if (_prefetching) return;
    _prefetching = true;
    try {
      final connection = await Connectivity().checkConnectivity();
      final unmetered = connection.any((c) =>
          c == ConnectivityResult.wifi || c == ConnectivityResult.ethernet);
      if (!unmetered) return;

      for (final url in urls.toSet()) {
        if (url.isEmpty) continue;
        try {
          if (await instance.getFileFromCache(url) != null) continue;
          await instance.downloadFile(url);
        } catch (_) {
          // Cover nicht erreichbar (z. B. toter Link) – weiter mit dem nächsten
        }
      }
    } finally {
      _prefetching = false;
    }
  }
}
