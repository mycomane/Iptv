import '../lang.dart';

import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../catalog/catalog.dart';
import '../favorites/favorites.dart';
import '../xtream/client.dart';
import 'channel_tile.dart';

/// Recherche de chaînes dans la copie locale.
class ChannelSearchScreen extends StatelessWidget {
  const ChannelSearchScreen({
    super.key,
    required this.catalog,
    required this.client,
    required this.favorites,
    this.replacing,
  });

  final Catalog catalog;
  final XtreamClient client;
  final Favorites favorites;

  /// Nom du favori à remplacer. L'écran rend alors la chaîne choisie au lieu de
  /// la jouer.
  final String? replacing;

  @override
  Widget build(BuildContext context) => SearchScreen(
    hint: tr('Chercher une chaîne', 'Search channels'),
    example: tr(
      'Écris le début d’un nom : « rds », « tf1 »…',
      'Type the start of a name: “news”, “sport”…',
    ),
    initial: replacing,
    search: catalog.search,
    results: (found) => ListView.builder(
      itemCount: found.length,
      itemBuilder: (context, i) => ChannelTile(
        channel: found[i].channel,
        category: found[i].category,
        client: client,
        catalog: catalog,
        favorites: favorites,
        onPicked: replacing == null
            ? null
            : () => Navigator.of(context).pop(found[i].channel),
      ),
    ),
  );
}

/// Champ de recherche et ses résultats, au fil de la frappe.
class SearchScreen<T> extends StatefulWidget {
  const SearchScreen({
    super.key,
    required this.hint,
    required this.example,
    required this.search,
    required this.results,
    this.initial,
  });

  final String hint;
  final String example;
  final Future<List<T>> Function(String text) search;
  final Widget Function(List<T> found) results;
  final String? initial;

  @override
  State<SearchScreen<T>> createState() => _SearchScreenState<T>();
}

class _SearchScreenState<T> extends State<SearchScreen<T>> {
  late final _text = TextEditingController(text: widget.initial);
  final _field = FocusNode();
  List<T> _found = [];

  /// Texte des résultats affichés.
  String _searched = '';

  @override
  void initState() {
    super.initState();
    if (widget.initial case final name?) unawaited(_search(name));
  }

  @override
  void dispose() {
    _text.dispose();
    _field.dispose();
    super.dispose();
  }

  Future<void> _search(String text) async {
    final found = await widget.search(text);
    // Une recherche plus récente est partie entre-temps.
    if (!mounted || text != _text.text) return;
    setState(() {
      _found = found;
      _searched = text.trim();
    });
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: Padding(
        padding: const EdgeInsets.only(top: 16),
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 0, 16, 12),
              child: Row(
                spacing: 8,
                children: [
                  const BackButton(),
                  Expanded(
                    // Le champ garde les flèches pour lui; à la manette, bas
                    // doit mener aux résultats.
                    child: CallbackShortcuts(
                      bindings: {
                        const SingleActivator(LogicalKeyboardKey.arrowDown):
                            _field.nextFocus,
                      },
                      child: TextField(
                        controller: _text,
                        focusNode: _field,
                        autofocus: true,
                        autocorrect: false,
                        enableSuggestions: false,
                        textInputAction: TextInputAction.search,
                        onChanged: (text) => unawaited(_search(text)),
                        onEditingComplete: () => _found.isEmpty
                            ? _field.unfocus()
                            : _field.nextFocus(),
                        decoration: InputDecoration(
                          hintText: widget.hint,
                          prefixIcon: const Icon(Icons.search),
                          border: const OutlineInputBorder(),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: _found.isEmpty
                  ? Center(
                      child: Text(
                        _searched.isEmpty
                            ? widget.example
                            : tr(
                                'Rien pour « $_searched ».',
                                'Nothing for “$_searched”.',
                              ),
                      ),
                    )
                  : KeyedSubtree(
                      key: ValueKey(_searched),
                      child: widget.results(_found),
                    ),
            ),
          ],
        ),
      ),
    ),
  );
}
