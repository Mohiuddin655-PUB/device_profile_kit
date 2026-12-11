// Readers for the native spec map: a missing key or a wrong type gives the fallback, never a throw.

/// The int at [key], or [fallback].
int readInt(Map<Object?, Object?> map, String key, {int fallback = 0}) => switch (map[key]) {
  final num value => value.toInt(),
  _ => fallback,
};

/// The double at [key], or [fallback].
double readDouble(Map<Object?, Object?> map, String key, {double fallback = 0}) => switch (map[key]) {
  final num value => value.toDouble(),
  _ => fallback,
};

/// The bool at [key], or [fallback].
bool readBool(Map<Object?, Object?> map, String key, {bool fallback = false}) => switch (map[key]) {
  final bool value => value,
  _ => fallback,
};

/// The string at [key], or [fallback].
String readString(Map<Object?, Object?> map, String key, {String fallback = ''}) => switch (map[key]) {
  final String value => value,
  _ => fallback,
};
