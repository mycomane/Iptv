import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:media_kit/media_kit.dart';

import 'catalog/catalog.dart';
import 'catalog/database.dart';
import 'favorites/library_database.dart';
import 'hockey/hockey.dart';
import 'lang.dart';
import 'profile/profile_store.dart';
import 'shop/edition.dart';
import 'shop/storefront.dart';
import 'sync/sync.dart';
import 'trends/trends.dart';
import 'ui/home_screen.dart';
import 'ui/opening.dart';
import 'ui/profile_screen.dart';
import 'ui/touch.dart';
import 'update/updates.dart';
import 'xtream/client.dart';
import 'xtream/models.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  MediaKit.ensureInitialized();
  // Les affiches ne doivent pas manger la mémoire de la réserve.
  PaintingBinding.instance.imageCache.maximumSizeBytes = 48 * 1024 * 1024;
  await findTouch();
  const store = ProfileStore();
  XtreamProfile? profile;
  try {
    profile = await store.load();
  } on Exception {
    // Stockage sécurisé illisible (appli restaurée d'une copie, par exemple) :
    // on redemande les identifiants plutôt que de rester bloqué.
  }
  runApp(
    IptvApp(
      store: store,
      catalog: Catalog(CatalogDatabase.onDevice()),
      library: LibraryDatabase.onDevice(),
      initialProfile: profile,
      storefront: shopEdition ? Storefront() : null,
      opening: true,
    ),
  );
}

class IptvApp extends StatefulWidget {
  const IptvApp({
    super.key,
    required this.store,
    required this.catalog,
    required this.library,
    this.initialProfile,
    this.createClient = XtreamClient.new,
    this.createHockey = Hockey.new,
    this.createTrends = Trends.new,
    this.createUpdates = Updates.new,
    this.createSync = Sync.new,
    this.storefront,
    this.opening = false,
  });

  final ProfileStore store;
  final Catalog catalog;
  final LibraryDatabase library;
  final XtreamProfile? initialProfile;
  final XtreamClient Function(XtreamProfile) createClient;
  final Hockey Function() createHockey;
  final Trends Function() createTrends;
  final Updates Function() createUpdates;
  final Sync Function(LibraryDatabase, Uri) createSync;

  /// `null` : version personnelle, sans achat.
  final Storefront? storefront;

  /// Joue l'ouverture animée.
  final bool opening;

  @override
  State<IptvApp> createState() => _IptvAppState();
}

class _IptvAppState extends State<IptvApp> with WidgetsBindingObserver {
  late XtreamProfile? _profile = widget.initialProfile;
  late bool _editing = _profile == null;
  late bool _opening = widget.opening;

  Future<void> _onSaved(XtreamProfile saved) async {
    final old = _profile;
    if (old?.server != saved.server || old?.username != saved.username) {
      await widget.catalog.clear();
    }
    if (!mounted) return;
    setState(() {
      _profile = saved;
      _editing = false;
    });
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    turnScreen(ScreenTurn.upright);
    unawaited(widget.storefront?.start());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  /// Android ne relance pas l'appli quand on change sa langue.
  @override
  void didChangeLocales(List<Locale>? locales) => setState(() {});

  @override
  Widget build(BuildContext context) {
    final profile = _profile;
    return StorefrontScope(
      storefront: widget.storefront,
      child: MaterialApp(
        // Une autre langue refait tous les écrans.
        key: ValueKey(english),
        title: 'Trivue',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          colorScheme: ColorScheme.fromSeed(
            seedColor: const Color(0xFF4C8DFF),
            brightness: Brightness.dark,
            surface: const Color(0xFF0E1116),
          ),
        ),
        builder: (context, app) => Stack(
          children: [
            app!,
            if (_opening)
              Opening(onDone: () => setState(() => _opening = false)),
          ],
        ),
        home: _editing || profile == null
            ? ProfileScreen(
                store: widget.store,
                initial: profile,
                createClient: widget.createClient,
                onCancel: profile == null
                    ? null
                    : () => setState(() => _editing = false),
                onSaved: _onSaved,
              )
            : HomeScreen(
                key: ObjectKey(profile),
                client: widget.createClient(profile),
                catalog: widget.catalog,
                library: widget.library,
                createHockey: widget.createHockey,
                createTrends: widget.createTrends,
                createUpdates: widget.createUpdates,
                createSync: widget.createSync,
                onEditProfile: () => setState(() => _editing = true),
              ),
      ),
    );
  }
}
