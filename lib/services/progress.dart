import 'package:shared_preferences/shared_preferences.dart';

/// Persists which levels have been completed / unlocked.
class Progress {
  Progress._(this._prefs);

  static const _completedKey = 'completed_levels';

  final SharedPreferences _prefs;
  final Set<int> _completed = <int>{};

  static Future<Progress> load() async {
    final prefs = await SharedPreferences.getInstance();
    final p = Progress._(prefs);
    final stored = prefs.getStringList(_completedKey) ?? const [];
    for (final s in stored) {
      final v = int.tryParse(s);
      if (v != null) p._completed.add(v);
    }
    return p;
  }

  bool isCompleted(int index) => _completed.contains(index);

  /// A level is unlocked if it's the first one or the previous is completed.
  bool isUnlocked(int index) => index == 0 || _completed.contains(index - 1);

  int get completedCount => _completed.length;

  Future<void> markCompleted(int index) async {
    if (_completed.add(index)) {
      await _prefs.setStringList(
        _completedKey,
        _completed.map((e) => e.toString()).toList(),
      );
    }
  }
}
