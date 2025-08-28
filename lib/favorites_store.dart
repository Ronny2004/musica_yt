import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import 'main.dart'; // Para usar YtItem

class FavoritesStore {
  static const _kKey = 'favorites';

  static Future<List<YtItem>> getAll() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getStringList(_kKey) ?? [];
    return raw.map((s) => YtItem.fromJson(json.decode(s))).toList();
  }

  static Future<void> add(YtItem item) async {
    final prefs = await SharedPreferences.getInstance();
    final favs = prefs.getStringList(_kKey) ?? [];
    if (!favs.any((s) => YtItem.fromJson(json.decode(s)).videoId == item.videoId)) {
      favs.add(json.encode(item.toJson()));
      await prefs.setStringList(_kKey, favs);
    }
  }

  static Future<void> remove(String videoId) async {
    final prefs = await SharedPreferences.getInstance();
    final favs = prefs.getStringList(_kKey) ?? [];
    favs.removeWhere((s) => YtItem.fromJson(json.decode(s)).videoId == videoId);
    await prefs.setStringList(_kKey, favs);
  }

  static Future<bool> isFavorite(String videoId) async {
    final prefs = await SharedPreferences.getInstance();
    final favs = prefs.getStringList(_kKey) ?? [];
    return favs.any((s) => YtItem.fromJson(json.decode(s)).videoId == videoId);
  }
}
