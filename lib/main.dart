import 'dart:convert';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:http/http.dart' as http;
import 'package:youtube_player_iframe/youtube_player_iframe.dart';
import 'favorites_store.dart';
import 'user_prefs.dart';
import 'player_controller.dart';
import 'playlist_controller.dart';

/// Carga .env antes de levantar la app
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await dotenv.load(fileName: ".env");
  runApp(const MyApp());
}

/// Helper para elegir la API key según plataforma
class YtConfig {
  static String get base => dotenv.env['YT_API_BASE']!;
  static String get key =>
      kIsWeb ? dotenv.env['YT_API_KEY_WEB']! : dotenv.env['YT_API_KEY_ANDROID']!;
}

/// Cliente simple del YouTube Data API (search -> items con id/título/thumbnail)
class YtApi {
  Future<List<YtItem>> search(String query, {int maxResults = 10}) async {
    final uri = Uri.parse("${YtConfig.base}/search").replace(queryParameters: {
      "key": YtConfig.key,
      "part": "snippet",
      "type": "video",
      "maxResults": "$maxResults",
      "q": query,
    });
    final res = await http.get(uri);
    if (res.statusCode != 200) {
      throw Exception("YouTube API error: ${res.statusCode} ${res.body}");
    }
    final data = json.decode(res.body);
    final items = (data["items"] as List?) ?? [];
    return items.map((e) {
      final id = e["id"]?["videoId"] as String?;
      final sn = e["snippet"] ?? {};
      final title = sn["title"] as String? ?? "";
      final thumb = (sn["thumbnails"]?["medium"]?["url"] as String?) ??
          (sn["thumbnails"]?["default"]?["url"] as String?) ??
          "";
      final channel = sn["channelTitle"] as String? ?? "";
      return YtItem(
        videoId: id ?? "",
        title: title,
        channel: channel,
        thumbnailUrl: thumb,
      );
    }).where((x) => x.videoId.isNotEmpty).toList();
  }
}

class YtItem {
  final String videoId;
  final String title;
  final String channel;
  final String thumbnailUrl;

  YtItem({
    required this.videoId,
    required this.title,
    required this.channel,
    required this.thumbnailUrl,
  });

  Map<String, dynamic> toJson() => {
    "videoId": videoId,
    "title": title,
    "channel": channel,
    "thumbnailUrl": thumbnailUrl,
  };

  factory YtItem.fromJson(Map<String, dynamic> json) => YtItem(
    videoId: json["videoId"],
    title: json["title"],
    channel: json["channel"],
    thumbnailUrl: json["thumbnailUrl"],
  );
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = ThemeData(
      colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF7B61FF)),
      useMaterial3: true,
    );

    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'YT Music (MVP)',
      theme: theme,
      home: const WelcomeGate(),
    );
  }
}
    /// Decide si mostrar formulario de nombre (primera vez) o la app.
    class WelcomeGate extends StatefulWidget {
    const WelcomeGate({super.key});
    @override
    State<WelcomeGate> createState() => _WelcomeGateState();
    }

    class _WelcomeGateState extends State<WelcomeGate> {
    late Future<String?> _future;

    @override
    void initState() {
    super.initState();
    _future = UserPrefs.getUsername();
    }

    @override
    Widget build(BuildContext context) {
    return FutureBuilder<String?>(
    future: _future,
    builder: (context, snap) {
    // 1) Loading
    if (snap.connectionState == ConnectionState.waiting) {
    return const Scaffold(
    body: Center(child: CircularProgressIndicator()),
    );
    }

    // 2) Error
    if (snap.hasError) {
    return Scaffold(
    body: Center(child: Text('Error: ${snap.error}')),
    );
    }

    // 3) Chequear valor guardado
    final name = snap.data ?? '';
    if (name.isEmpty) {
    return NameForm(
    onSaved: (n) {
    Navigator.of(context).pushReplacement(
    MaterialPageRoute(builder: (_) => HomeShell(username: n)),
    );
    },
    );
    }

    // 4) Ya hay nombre → ir directo a HomeShell
    return HomeShell(username: name);
    },
    );
    }
    }

    /// Formulario para capturar nombre (1ra vez)
    class NameForm extends StatefulWidget {
    final void Function(String savedName) onSaved;
    const NameForm({super.key, required this.onSaved});

    @override
    State<NameForm> createState() => _NameFormState();
    }

    class _NameFormState extends State<NameForm> {
    final _ctrl = TextEditingController();
    final _formKey = GlobalKey<FormState>();
    bool _saving = false;

    @override
    void dispose() {
    _ctrl.dispose();
    super.dispose();
    }

    Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    final name = _ctrl.text.trim();
    await UserPrefs.setUsername(name);

    if (!mounted) return;
    widget.onSaved(name);

    }

    @override
    Widget build(BuildContext context) {
    return Scaffold(
    body: Center(
    child: ConstrainedBox(
    constraints: const BoxConstraints(maxWidth: 420),
    child: Card(
    elevation: 0,
    margin: const EdgeInsets.all(24),
    child: Padding(
    padding: const EdgeInsets.all(24),
    child: Form(
    key: _formKey,
    child: Column(
    mainAxisSize: MainAxisSize.min,
    children: [
    const Text('¡Bienvenido! 🪄',
    style: TextStyle(
    fontSize: 22, fontWeight: FontWeight.w700)),
    const SizedBox(height: 12),
    const Text('¿Cómo te llamas?',
    style: TextStyle(fontSize: 16)),
    const SizedBox(height: 16),
    TextFormField(
    controller: _ctrl,
    textInputAction: TextInputAction.done,
    decoration: const InputDecoration(
    labelText: 'Tu nombre',
    border: OutlineInputBorder(),
    ),
    validator: (v) =>
    (v == null || v.trim().isEmpty)
    ? 'Escribe tu nombre'
        : null,
    onFieldSubmitted: (_) => _save(),
    ),
    const SizedBox(height: 16),
    SizedBox(
    width: double.infinity,
    child: FilledButton(
    onPressed: _saving ? null : _save,
    child: _saving
    ? const SizedBox(
    height: 20,
    width: 20,
    child: CircularProgressIndicator(strokeWidth: 2))
        : const Text('Continuar'),
    ),
    ),
    ],
    ),
    ),
    ),
    ),
    ),
    ),
    );
    }
    }

    /// Shell principal con tabs y saludo con fade
    class HomeShell extends StatefulWidget {
    final String username;
    const HomeShell({super.key, required this.username});
    @override
    State<HomeShell> createState() => _HomeShellState();
    }

class _HomeShellState extends State<HomeShell> {
    double _opacity = 0.0;
    int _tab = 0;

    void _openQueue(BuildContext context) {
        showModalBottomSheet(
            context: context,
            builder: (ctx) {
                return ValueListenableBuilder<List<YtItem>>(
                    valueListenable: PlaylistController().queue,
                    builder: (_, queue, __) {
                        final currentIdx = PlaylistController().currentIndex.value;
                        if (queue.isEmpty) {
                            return const Center(
                                child: Padding(
                                    padding: EdgeInsets.all(20),
                                    child: Text("La cola está vacía"),
                                ),
                            );
                        }
                        return ListView.builder(
                            itemCount: queue.length,
                            itemBuilder: (ctx, i) {
                                final it = queue[i];
                                return ListTile(
                                    leading: Image.network(it.thumbnailUrl, width: 48),
                                    title: Text(it.title,
                                        maxLines: 1, overflow: TextOverflow.ellipsis),
                                    subtitle: Text(it.channel),
                                    selected: i == currentIdx,
                                    trailing: IconButton(
                                        icon: const Icon(Icons.delete),
                                        onPressed: () {
                                            final newQueue = [...queue]..removeAt(i);
                                            PlaylistController().queue.value = newQueue;
                                            if (PlaylistController().currentIndex.value == i) {
                                                PlaylistController().clear();
                                            }
                                        },
                                    ),
                                );
                            },
                        );
                    },
                );
            },
        );
    }

    String _formatDuration(Duration d) {
        final minutes = d.inMinutes.remainder(60).toString().padLeft(2, '0');
        final seconds = d.inSeconds.remainder(60).toString().padLeft(2, '0');
        return "$minutes:$seconds";
    }

    @override
    void initState() {
        super.initState();
        Future.delayed(const Duration(milliseconds: 120),
                () => setState(() => _opacity = 1.0));
        Future.delayed(const Duration(milliseconds: 2600), () {
            if (mounted) setState(() => _opacity = 0.0);
        });
    }

    Widget _buildWelcomeBanner() {

        return IgnorePointer(
            ignoring: true,
            child: AnimatedOpacity(
                opacity: _opacity,
                duration: const Duration(milliseconds: 600),
                curve: Curves.easeInOut,
                child: Center(
                    child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
                        decoration: BoxDecoration(
                            color: Colors.black.withOpacity(0.75),
                            borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                            'Bienvenido de vuelta, ${widget.username} 👋',
                            style: const TextStyle(
                                color: Colors.white,
                                fontSize: 16,
                                fontWeight: FontWeight.w600,
                            ),
                        ),
                    ),
                ),
            ),
        );
    }

    @override
    Widget build(BuildContext context) {
        final pages = [
            const SearchPage(),
            const FavoritesPage(),
            const _PlaceholderPage('Playlists (próximo paso)'),
        ];

        return Scaffold(
            appBar: AppBar(title: const Text('YT Music — Búsqueda & Player')),
            body: Stack(children: [
                pages[_tab],
                Positioned(top: 12, left: 0, right: 0, child: _buildWelcomeBanner()),
                ValueListenableBuilder<YtItem?>(
                    valueListenable: PlayerController().currentItem,
                    builder: (context, item, _) {
                        if (item == null) return const SizedBox.shrink();
                        return Positioned(
                            left: 0,
                            right: 0,
                            bottom: 0,
                            child: Container(
                                color: Colors.black87,
                                padding:
                                const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                        Row(
                                            children: [
                                                Image.network(item.thumbnailUrl,
                                                    width: 48, height: 48, fit: BoxFit.cover),
                                                const SizedBox(width: 8),
                                                Expanded(
                                                    child: Text(
                                                        item.title,
                                                        maxLines: 1,
                                                        overflow: TextOverflow.ellipsis,
                                                        style: const TextStyle(color: Colors.white),
                                                    ),
                                                ),
                                                ValueListenableBuilder<bool>(
                                                    valueListenable: PlayerController().showVideo,
                                                    builder: (_, showVideo, __) => IconButton(
                                                        color: Colors.white,
                                                        icon: Icon(showVideo
                                                            ? Icons.videocam_off
                                                            : Icons.videocam),
                                                        tooltip: showVideo
                                                            ? 'Ocultar video'
                                                            : 'Ver video',
                                                        onPressed: () =>
                                                            PlayerController().toggleVideo(),
                                                    ),
                                                ),
                                                IconButton(
                                                    color: Colors.white,
                                                    icon: const Icon(Icons.close),
                                                    onPressed: () => PlayerController().stop(),
                                                ),
                                            ],
                                        ),
                                        // Barra de progreso
                                        StreamBuilder<Duration?>(
                                            stream: PlayerController().player.durationStream,
                                            builder: (context, snapDuration) {
                                                final total = snapDuration.data ?? Duration.zero;
                                                return StreamBuilder<Duration>(
                                                    stream:
                                                    PlayerController().player.positionStream,
                                                    builder: (context, snapPosition) {
                                                        final pos =
                                                            snapPosition.data ?? Duration.zero;
                                                        return Column(
                                                            children: [
                                                                Slider(
                                                                    activeColor: Colors.white,
                                                                    inactiveColor: Colors.grey,
                                                                    min: 0,
                                                                    max: total.inMilliseconds.toDouble(),
                                                                    value: total.inMilliseconds > 0
                                                                        ? pos.inMilliseconds.clamp(0, total.inMilliseconds).toDouble()
                                                                        : 0,
                                                                    onChanged: (_) {}, // solo mueve la UI
                                                                    onChangeEnd: (v) {
                                                                        PlayerController().player.seek(
                                                                            Duration(milliseconds: v.toInt()),
                                                                        );
                                                                    },
                                                                ),

                                                                Padding(
                                                                    padding: const EdgeInsets.symmetric(
                                                                        horizontal: 12),
                                                                    child: Row(
                                                                        mainAxisAlignment:
                                                                        MainAxisAlignment.spaceBetween,
                                                                        children: [
                                                                            Text(_formatDuration(pos),
                                                                                style: const TextStyle(
                                                                                    color: Colors.white,
                                                                                    fontSize: 12)),
                                                                            Text(_formatDuration(total),
                                                                                style: const TextStyle(
                                                                                    color: Colors.white,
                                                                                    fontSize: 12)),
                                                                        ],
                                                                    ),
                                                                ),
                                                            ],
                                                        );
                                                    },
                                                );
                                            },
                                        ),
                                        // Controles anterior / siguiente (con PlaylistController)
                                        Row(
                                            mainAxisAlignment: MainAxisAlignment.center,
                                            children: [
                                                IconButton(
                                                    icon: const Icon(Icons.skip_previous,
                                                        color: Colors.white),
                                                    onPressed: () =>
                                                        PlaylistController().previous(),
                                                ),
                                                ValueListenableBuilder<bool>(
                                                    valueListenable: PlayerController().isPlaying,
                                                    builder: (_, playing, __) => IconButton(
                                                        color: Colors.white,
                                                        icon: Icon(playing ? Icons.pause : Icons.play_arrow),
                                                        onPressed: () async {
                                                            if (playing) {
                                                                await PlayerController().pause();
                                                            } else {
                                                                await PlayerController().resume();
                                                            }
                                                        },
                                                    ),
                                                ),

                                                IconButton(
                                                    icon: const Icon(Icons.skip_next,
                                                        color: Colors.white),
                                                    onPressed: () => PlaylistController().next(),
                                                ),
                                                IconButton(
                                                    color: Colors.white,
                                                    icon: const Icon(Icons.queue_music),
                                                    tooltip: 'Ver cola',
                                                    onPressed: () => _openQueue(context),
                                                ),

                                            ],
                                        ),
                                        // Video
                                        ValueListenableBuilder<bool>(
                                            valueListenable: PlayerController().showVideo,
                                            builder: (_, showVideo, __) {
                                                if (!showVideo) {
                                                    return const SizedBox.shrink();
                                                }
                                                return Container(
                                                    margin: const EdgeInsets.only(top: 8),
                                                    height: 200,
                                                    child: YoutubePlayerScaffold(
                                                        controller:
                                                        YoutubePlayerController.fromVideoId(
                                                            videoId: item.videoId,
                                                            autoPlay: true,
                                                            params: const YoutubePlayerParams(
                                                                showFullscreenButton: true,
                                                                enableCaption: false,
                                                            ),
                                                        ),
                                                        builder: (context, player) => player,
                                                    ),
                                                );
                                            },
                                        ),
                                    ],
                                ),
                            ),
                        );
                    },
                ),
            ]),
            bottomNavigationBar: NavigationBar(
                selectedIndex: _tab,
                onDestinationSelected: (i) => setState(() => _tab = i),
                destinations: const [
                    NavigationDestination(
                        icon: Icon(Icons.search), label: 'Buscar'),
                    NavigationDestination(
                        icon: Icon(Icons.favorite), label: 'Favoritos'),
                    NavigationDestination(
                        icon: Icon(Icons.queue_music), label: 'Playlists'),
                ],
            ),
        );
    }
}


    class _PlaceholderPage extends StatelessWidget {
    final String text;
    const _PlaceholderPage(this.text, {super.key});
    @override
    Widget build(BuildContext context) =>
    Center(child: Text(text));
    }

    class FavoritesPage extends StatefulWidget {
    const FavoritesPage({super.key});
    @override
    State<FavoritesPage> createState() => _FavoritesPageState();
    }

    class _FavoritesPageState extends State<FavoritesPage> {
    List<YtItem> _favs = [];
    bool _loading = true;

    // 👇 estas son nuevas
    String _query = "";
    List<YtItem> get _filteredFavs {
        if (_query.isEmpty) return _favs;
        return _favs.where((f) =>
        f.title.toLowerCase().contains(_query.toLowerCase()) ||
            f.channel.toLowerCase().contains(_query.toLowerCase())
        ).toList();
    }

    @override
    void initState() {
    super.initState();
    _load();
    }

    Future<void> _load() async {
    final list = await FavoritesStore.getAll();
    setState(() {
    _favs = list;
    _loading = false;
    });
    }

    void _remove(String id) async {
    await FavoritesStore.remove(id);
    await _load();
    }

    @override
    Widget build(BuildContext context) {
        if (_loading) return const Center(child: CircularProgressIndicator());
        if (_favs.isEmpty) return const Center(child: Text("Sin favoritos aún"));

        return Column(
            children: [
                // 🔎 Buscador
                Padding(
                    padding: const EdgeInsets.all(8.0),
                    child: TextField(
                        decoration: const InputDecoration(
                            prefixIcon: Icon(Icons.search),
                            hintText: "Buscar en favoritos...",
                            border: OutlineInputBorder(),
                        ),
                        onChanged: (q) => setState(() => _query = q),
                    ),
                ),

                // ▶️ Reproducir todo y 🔀 Aleatorio
                Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                        ElevatedButton.icon(
                            icon: const Icon(Icons.play_arrow),
                            label: const Text("Reproducir todo"),
                            onPressed: () {
                                PlaylistController().queue.value = [..._filteredFavs];
                                if (_filteredFavs.isNotEmpty) {
                                    PlaylistController().currentIndex.value = 0; // 👈 aseguramos el inicio
                                    PlayerController().play(_filteredFavs.first);
                                }
                            },
                        ),

                        ElevatedButton.icon(
                            icon: const Icon(Icons.shuffle),
                            label: const Text("Aleatorio"),
                            onPressed: () {
                                final shuffled = [..._filteredFavs]..shuffle();
                                PlaylistController().queue.value = shuffled;
                                if (shuffled.isNotEmpty) {
                                    PlaylistController().currentIndex.value = 0; // 👈 aseguramos el inicio
                                    PlayerController().play(shuffled.first);
                                }
                            },
                        ),
                    ],
                ),

                const SizedBox(height: 8),

                // 📜 Lista de favoritos filtrados
                Expanded(
                    child: ListView.builder(
                        itemCount: _filteredFavs.length,
                        itemBuilder: (context, i) {
                            final it = _filteredFavs[i];
                            return Card(
                                child: ListTile(
                                    leading: it.thumbnailUrl.isNotEmpty
                                        ? Image.network(it.thumbnailUrl,
                                        width: 64, fit: BoxFit.cover)
                                        : const SizedBox(width: 64),
                                    title: Text(it.title,
                                        maxLines: 2, overflow: TextOverflow.ellipsis),
                                    subtitle: Text(it.channel),
                                    trailing: Wrap(
                                        spacing: 8,
                                        children: [
                                            // ▶️ Reproducir
                                            IconButton(
                                                tooltip: 'Reproducir',
                                                icon: const Icon(Icons.play_arrow),
                                                onPressed: () async {
                                                    final idx = _filteredFavs.indexOf(it);

                                                    PlaylistController().queue.value = [..._filteredFavs];
                                                    PlaylistController().currentIndex.value = idx; // 👈 ahora sabe la posición

                                                    await PlayerController().play(it);
                                                },
                                            ),

                                            // ➕ Añadir a la cola
                                            IconButton(
                                                tooltip: 'Añadir a la cola',
                                                icon: const Icon(Icons.queue_music),
                                                onPressed: () {
                                                    PlaylistController().addToQueue(it);
                                                    ScaffoldMessenger.of(context).showSnackBar(
                                                        SnackBar(content: Text('Añadido a la cola: ${it.title}')),
                                                    );
                                                },
                                            ),

                                            // ❌ Quitar de favoritos
                                            IconButton(
                                                tooltip: 'Quitar',
                                                icon: const Icon(Icons.delete),
                                                onPressed: () => _remove(it.videoId),
                                            ),
                                        ],
                                    ),
                                ),
                            );
                        },
                    ),
                ),
            ],
        );
    }

    }

    /// ========== BUSCADOR CON LISTA DE RESULTADOS ==========
    class SearchPage extends StatefulWidget {
    const SearchPage({super.key});
    @override
    State<SearchPage> createState() => _SearchPageState();
    }

    class _SearchPageState extends State<SearchPage> {
    final _api = YtApi();
    final _queryCtrl = TextEditingController(text: "");
    YoutubePlayerController? _ytController;

    List<YtItem> _results = [];
    bool _loading = false;
    String? _error;

    @override
    void dispose() {
    _ytController?.close();
    _queryCtrl.dispose();
    super.dispose();
    }

    Future<void> _search() async {
    final q = _queryCtrl.text.trim();
    if (q.isEmpty) return;
    setState(() {
    _loading = true;
    _error = null;
    });
    try {
    final items = await _api.search(q, maxResults: 10);
    setState(() {
    _results = items;
    });
    } catch (e) {
    setState(() => _error = e.toString());
    } finally {
    setState(() => _loading = false);
    }
    }

    @override
    Widget build(BuildContext context) {
    final keyUsed =
    YtConfig.key.isNotEmpty ? "✅ cargada" : "❌ faltante";
    return ListView(
    padding: const EdgeInsets.all(16),
    children: [
    Text(
    "API base: ${YtConfig.base}\nAPI key: $keyUsed (${kIsWeb ? "WEB" : "ANDROID"})",
    style: const TextStyle(fontSize: 12, color: Colors.grey),
    ),
    const SizedBox(height: 12),
    Row(
    children: [
    Expanded(
    child: TextField(
    controller: _queryCtrl,
    decoration: const InputDecoration(
    labelText: "Buscar en YouTube",
    hintText: "...",
    border: OutlineInputBorder(),
    ),
    onSubmitted: (_) => _search(),
    ),
    ),
    const SizedBox(width: 8),
    FilledButton.icon(
    onPressed: _loading ? null : _search,
    icon: const Icon(Icons.search),
    label: _loading
    ? const Text("Buscando...")
        : const Text("Buscar"),
    ),
    ],
    ),
    if (_error != null) ...[
    const SizedBox(height: 12),
    Text(_error!, style: const TextStyle(color: Colors.red)),
    ],
    const SizedBox(height: 16),
    if (_results.isNotEmpty) ...[
    const Text("Resultados",
    style: TextStyle(fontWeight: FontWeight.w600)),
    const SizedBox(height: 8),
    ..._results.map(
    (it) => Card(
    child: ListTile(
    leading: it.thumbnailUrl.isNotEmpty
    ? Image.network(it.thumbnailUrl,
    width: 64, fit: BoxFit.cover)
        : const SizedBox(width: 64),
    title: Text(it.title,
    maxLines: 2, overflow: TextOverflow.ellipsis),
    subtitle: Text(it.channel,
    maxLines: 1, overflow: TextOverflow.ellipsis),
        trailing: Wrap(
            spacing: 8,
            children: [
                IconButton(
                    tooltip: 'Reproducir ahora',
                    icon: const Icon(Icons.play_arrow),
                    onPressed: () => PlaylistController().playNow(it),
                ),
                IconButton(
                    tooltip: 'Añadir a la cola',
                    icon: const Icon(Icons.queue_music),
                    onPressed: () {
                        PlaylistController().addToQueue(it);
                        ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text('Añadido a la cola: ${it.title}')),
                        );
                    },
                ),
                IconButton(
                    tooltip: 'Añadir a Playlist',
                    icon: const Icon(Icons.playlist_add),
                    onPressed: () {
                        // 🔹 Aquí después implementamos playlists
                        ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('Próximamente Playlists')),
                        );
                    },
                ),
                IconButton(
                    tooltip: 'Añadir a Favoritos',
                    icon: FutureBuilder<bool>(
                        future: FavoritesStore.isFavorite(it.videoId),
                        builder: (context, snap) {
                            final isFav = snap.data ?? false;
                            return Icon(
                                isFav ? Icons.favorite : Icons.favorite_border,
                                color: isFav ? Colors.red : null,
                            );
                        },
                    ),
                    onPressed: () async {
                        final isFav = await FavoritesStore.isFavorite(it.videoId);
                        if (isFav) {
                            await FavoritesStore.remove(it.videoId);
                            ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(content: Text('Quitado de favoritos: ${it.title}')),
                            );
                        } else {
                            await FavoritesStore.add(it);
                            ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(content: Text('Añadido a favoritos: ${it.title}')),
                            );
                        }
                        setState(() {});
                    },
                ),
            ],
        ),
    ),
    ),
    ),
    ],
    ],
    );
    }
    }