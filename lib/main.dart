import 'package:material_ui/material_ui.dart';
import 'package:media_kit/media_kit.dart';

import 'profile/profile_store.dart';
import 'ui/live_screen.dart';
import 'ui/profile_screen.dart';
import 'xtream/client.dart';
import 'xtream/models.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  MediaKit.ensureInitialized();
  const store = ProfileStore();
  XtreamProfile? profile;
  try {
    profile = await store.load();
  } on Exception {
    // Stockage sécurisé illisible (appli restaurée d'une copie, par exemple) :
    // on redemande les identifiants plutôt que de rester bloqué.
  }
  runApp(IptvApp(store: store, initialProfile: profile));
}

class IptvApp extends StatefulWidget {
  const IptvApp({
    super.key,
    required this.store,
    this.initialProfile,
    this.createClient = XtreamClient.new,
  });

  final ProfileStore store;
  final XtreamProfile? initialProfile;
  final XtreamClient Function(XtreamProfile) createClient;

  @override
  State<IptvApp> createState() => _IptvAppState();
}

class _IptvAppState extends State<IptvApp> {
  late XtreamProfile? _profile = widget.initialProfile;
  late bool _editing = _profile == null;

  @override
  Widget build(BuildContext context) {
    final profile = _profile;
    return MaterialApp(
      title: 'Lecteur',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF4C8DFF),
          brightness: Brightness.dark,
          surface: const Color(0xFF0E1116),
        ),
      ),
      home: _editing || profile == null
          ? ProfileScreen(
              store: widget.store,
              initial: profile,
              createClient: widget.createClient,
              onCancel: profile == null
                  ? null
                  : () => setState(() => _editing = false),
              onSaved: (saved) => setState(() {
                _profile = saved;
                _editing = false;
              }),
            )
          : LiveScreen(
              key: ObjectKey(profile),
              client: widget.createClient(profile),
              onEditProfile: () => setState(() => _editing = true),
            ),
    );
  }
}
