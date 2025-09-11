import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:just_audio/just_audio.dart';
import 'package:youtube_explode_dart/youtube_explode_dart.dart';
import 'main.dart'; // YtItem
import 'playlist_controller.dart';

class PlayerController {
  static final PlayerController _instance = PlayerController._internal();
  factory PlayerController() => _instance;

  final player = AudioPlayer();
  final yt = YoutubeExplode();

  final currentItem = ValueNotifier<YtItem?>(null);
  final isPlaying = ValueNotifier<bool>(false);
  final showVideo = ValueNotifier<bool>(false);

  final position = ValueNotifier<Duration>(Duration.zero);
  final duration = ValueNotifier<Duration>(Duration.zero);

  bool _sourceLoaded = false; // 🔑 saber si ya hay fuente cargada

  PlayerController._internal() {
    player.playerStateStream.listen((state) {
      isPlaying.value = state.playing;

      if (state.processingState == ProcessingState.completed) {
        PlaylistController().next();
      }
    });

    player.positionStream.listen((pos) {
      position.value = pos;
    });

    player.durationStream.listen((dur) {
      if (dur != null) duration.value = dur;
    });
  }

  /// Reproducir una canción nueva
  Future<void> play(YtItem item) async {
    try {
      // Solo recargar si es un item distinto
      if (currentItem.value?.videoId != item.videoId) {
        if (kIsWeb) {
          final url = Uri.parse(
            "http://localhost:3000/stream?url=https://www.youtube.com/watch?v=${item.videoId}",
          );
          await player.setAudioSource(AudioSource.uri(url));
        } else {
          final manifest = await yt.videos.streamsClient.getManifest(item.videoId);
          final audio = manifest.audioOnly.withHighestBitrate();
          await player.setUrl(audio.url.toString());
        }

        currentItem.value = item;
        showVideo.value = false;
        _sourceLoaded = true; // 🔑 ya tenemos fuente
      }

      await player.play();
    } catch (e) {
      debugPrint("Error al reproducir audio: $e");
    }
  }

  /// Pausar la canción actual
  Future<void> pause() async {
    if (_sourceLoaded) {
      await player.pause();
    }
  }

  /// Reanudar sin recargar fuente
  Future<void> resume() async {
    if (_sourceLoaded) {
      await player.play();
    }
  }

  /// Detener y limpiar
  Future<void> stop() async {
    await player.stop();
    currentItem.value = null;
    showVideo.value = false;
    _sourceLoaded = false;
  }

  /// Mover a una posición específica
  Future<void> seek(Duration position) async {
    if (_sourceLoaded) {
      await player.seek(position);
    }
  }

  void toggleVideo() => showVideo.value = !showVideo.value;

  Future<void> dispose() async {
    await player.dispose();
    yt.close();
  }
}
