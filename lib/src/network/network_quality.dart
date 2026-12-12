/// How well the network carries the app's requests, from worst to best.
enum NetworkQuality {
  /// Nothing to judge by yet: too few requests reported and no estimate from the system.
  unknown,

  /// No connection.
  offline,

  /// Slow or failing: treat like Data Saver.
  poor,

  /// Usable, but large downloads are slow.
  fair,

  /// Fine for most work.
  good,

  /// Fast enough for anything.
  excellent;

  /// Whether this is a measured or estimated level, not [unknown] or [offline].
  bool get known => index >= poor.index;
}
