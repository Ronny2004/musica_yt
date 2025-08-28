import 'package:flutter/material.dart';
import 'package:just_audio/just_audio.dart';
import 'package:youtube_explode_dart/youtube_explode_dart.dart';
import 'main.dart'; // Para usar YtItem

class PlayerController {
  static final PlayerController _instance = PlayerController._internal();
  factory PlayerController() => _instance;
  PlayerController._internal();

  final player = AudioPlayer();
  final yt = YoutubeExplode();

  final currentItem = ValueNotifier<YtItem?>(null);
  final isPlaying = ValueNotifier<bool>(false);
  final showVideo = ValueNotifier<bool>(false); // 🔹 Nuevo toggle

  Future<void> play(YtItem item) async {
    try {
      final manifest = await yt.videos.streamsClient.getManifest(item.videoId);
      final audio = manifest.audioOnly.withHighestBitrate();

      await player.setUrl(audio.url.toString());
      await player.play();

      currentItem.value = item;
      isPlaying.value = true;
      showVideo.value = false; // 🔹 por defecto solo audio
    } catch (e) {
      debugPrint("Error al reproducir audio: $e");
    }
  }

  void pause() async {
    await player.pause();
    isPlaying.value = false;
  }

  void resume() async {
    await player.play();
    isPlaying.value = true;
  }

  void stop() async {
    await player.stop();
    currentItem.value = null;
    isPlaying.value = false;
    showVideo.value = false;
  }

  void toggleVideo() {
    showVideo.value = !showVideo.value;
  }

  Future<void> dispose() async {
    await player.dispose();
    yt.close();
  }
}
