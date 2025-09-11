import 'package:flutter/material.dart';
import 'main.dart'; // Para usar YtItem
import 'player_controller.dart';

class PlaylistController {
  static final PlaylistController _instance = PlaylistController._internal();
  factory PlaylistController() => _instance;
  PlaylistController._internal();

  /// Cola de reproducción
  final queue = ValueNotifier<List<YtItem>>([]);
  final currentIndex = ValueNotifier<int?>(null);

  bool get hasNext =>
      currentIndex.value != null &&
          currentIndex.value! < queue.value.length - 1;

  bool get hasPrev =>
      currentIndex.value != null && currentIndex.value! > 0;

  /// Reproducir directamente → cambia lo actual
  Future<void> playNow(YtItem item) async {
    // Si no hay cola, empezamos con el item
    if (queue.value.isEmpty) {
      queue.value = [item];
      currentIndex.value = 0;
    } else {
      // Si ya está en la cola, lo reproducimos directo
      final idx = queue.value.indexWhere((e) => e.videoId == item.videoId);
      if (idx != -1) {
        currentIndex.value = idx;
      } else {
        // Se agrega al final y se reproduce
        queue.value = [...queue.value, item];
        currentIndex.value = queue.value.length - 1;
      }
    }

    await PlayerController().play(item);
  }

  /// Agregar a cola → no interrumpe lo actual
  void addToQueue(YtItem item) {
    queue.value = [...queue.value, item];
    debugPrint("Añadido a cola: ${item.title}");
  }

  /// Ir a siguiente
  Future<void> next() async {
    if (hasNext) {
      currentIndex.value = currentIndex.value! + 1;
      await PlayerController().play(queue.value[currentIndex.value!]);
    } else {
      // Llegamos al final → detener
      clear();
    }
  }

  /// Ir a anterior
  Future<void> previous() async {
    if (hasPrev) {
      currentIndex.value = currentIndex.value! - 1;
      await PlayerController().play(queue.value[currentIndex.value!]);
    }
  }

  /// Vaciar cola
  void clear() {
    queue.value = [];
    currentIndex.value = null;
    PlayerController().stop();
  }
}
