import 'dart:math';

/// Un id unic pentru datele salvate local: momentul + 8 octeți aleatori.
String idNou() {
  final r = Random.secure();
  final aleator = List<int>.generate(8, (_) => r.nextInt(256))
      .map((b) => b.toRadixString(16).padLeft(2, '0'))
      .join();
  return '${DateTime.now().microsecondsSinceEpoch}-$aleator';
}
