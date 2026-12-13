import 'dart:math' as math;

import 'package:flutter/foundation.dart';

/// Ob der Server gerade antwortet – unabhängig davon, ob das Gerät Netz hat
/// (#35). `connectivity_plus` sagt nur „WLAN oder Mobilfunk ist da“.
///
/// Nach einem Fehlschlag (Timeout, keine Verbindung, 502–504) gilt der Server
/// eine Weile als nicht erreichbar. In der Zeit gehen Anfragen direkt an den
/// lokalen Cache, statt jedes Mal erneut in den Timeout zu laufen. Die Pause
/// wächst mit jedem Fehlschlag: 15 s, 30 s, 1 min, 2 min, 4 min, höchstens 5 min.
class ServerStatus extends ChangeNotifier {
  ServerStatus._();

  static final ServerStatus instance = ServerStatus._();

  static const Duration _firstPause = Duration(seconds: 15);
  static const Duration _maxPause = Duration(minutes: 5);

  bool _reachable = true;
  int _failures = 0;
  DateTime? _retryAt;

  /// Hat der Server zuletzt geantwortet?
  bool get isReachable => _reachable;

  /// Darf jetzt eine Anfrage an den Server gehen?
  bool get shouldTry =>
      _reachable || _retryAt == null || !DateTime.now().isBefore(_retryAt!);

  /// Wie lange bis zum nächsten Versuch (null = sofort möglich).
  Duration? get pauseRemaining {
    if (_reachable || _retryAt == null) return null;
    final rest = _retryAt!.difference(DateTime.now());
    return rest.isNegative ? null : rest;
  }

  /// Der Server hat geantwortet (egal mit welchem Status außer 502–504).
  void reportSuccess() {
    final changed = !_reachable;
    _reachable = true;
    _failures = 0;
    _retryAt = null;
    if (changed) notifyListeners();
  }

  /// Keine Antwort: Timeout, Verbindung abgelehnt, Proxy ohne Server dahinter.
  void reportFailure() {
    _failures++;
    final pause = _firstPause * math.pow(2, math.min(_failures - 1, 5)).toInt();
    _retryAt = DateTime.now().add(pause > _maxPause ? _maxPause : pause);
    final changed = _reachable;
    _reachable = false;
    if (changed) notifyListeners();
  }

  /// Netz hat gewechselt (z. B. WLAN wieder da): sofort neu versuchen dürfen.
  void resetPause() {
    _failures = 0;
    _retryAt = null;
  }
}
