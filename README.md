# Trivue (nom de travail)

Lecteur Xtream Codes en Flutter, avec mpv (media_kit), pour iPhone et Android TV.
L'appli est livrée vide : aucun fournisseur, aucune liste.

## Où on en est

- [x] **Étape 1 : lecture d'un flux** — profil, catégories, chaînes en direct,
      lecteur à la manette, réserve et reconnexion.
- [x] **Étape 2 : catalogue en cache et recherche** — chaînes en direct dans
      SQLite, mise à jour en arrière-plan, recherche plein texte.
- [x] **Étape 3 : favoris** — appui long sur OK, ordre au choix, rattachement
      automatique quand le fournisseur change.
- [x] **Étape 4 : bascule de qualité** quand la connexion faiblit, et journal des
      gels
- [x] **Étape 5 : films et séries**, avec reprise et épisode suivant
- [x] **Étape 6 : accueil** — favoris et émission en cours, titres commencés,
      séries et films en rangées
- [x] **Étape 7 : match du Canadien** — horaire de la LNH, chaîne du diffuseur en
      un clic
- [x] **Étape 8 : tendances** — films et séries populaires cette semaine, seulement
      ceux que le fournisseur offre
- [x] **Étape 9 : mises à jour** — la télé télécharge et installe la nouvelle version
- [ ] Ensuite : synchro de la reprise

## Comment la réserve fonctionne

mpv ne parle pas au fournisseur : il lit un petit relais local
(`lib/playback/live_relay.dart`), qui rouvre le vrai flux chaque fois qu'il coupe
et continue d'écrire à la suite. mpv garde donc sa réserve.

- L'option `reconnect` de mpv/FFmpeg ne suffit pas : elle espace ses essais
  (0, 1, 3, 7, 15 s…) et abandonne après 4 s avec `reconnect_delay_max=5`.
- Un direct arrive à la vitesse où il est diffusé; la réserve ne grossit pas
  d'elle-même. On lit à 0,95× jusqu'à la cible (`reserve_policy.dart`), soit
  environ 3 s gagnées par minute.
- Au retour d'une coupure, un serveur renvoie souvent des secondes déjà reçues.
  `ts_splicer.dart` les jette en se fiant à l'horloge du flux : l'image ne recule
  pas. Si le serveur n'a pas assez de rattrapage, le bout manquant est perdu et
  la réserve rapetisse d'autant.

## Le catalogue

Les écrans ne lisent que la copie locale (`lib/catalog/`), jamais le serveur.
`CatalogSync` la remplace d'un coup, à l'ouverture si elle a plus de 12 h, ou à la
demande. Si le serveur ne répond pas ou envoie une liste vide, l'ancienne reste.
`ChannelName` retire pays et qualité du nom : « FR| TF1 4K » et « TF1 HD » ont le
même `base_name`, ce qui servira à la bascule de qualité et aux favoris.

## La bascule de qualité

`QualityPolicy` regarde la réserve, pas les débits : un direct arrive au mieux à
la vitesse où il est diffusé, donc seule une réserve qui fond trahit une
connexion trop lente. Sous 20 s et en fonte, `LivePlayer` ferme la connexion,
ouvre la version plus légère et laisse l'ancienne jouer ce qui lui reste.
Après 5 minutes de calme, il essaie de remonter, et attend deux fois plus
longtemps après chaque échec.

`channelVersions` regroupe les versions par nom, pays et mots de la catégorie.
Le journal (`lib/playback/journal.dart`) garde les 300 derniers événements.

## Les films et les séries

Les listes pèsent des dizaines de Mo : elles se chargent à la première ouverture
de la section, puis au plus une fois par jour. `VodCatalog` écrit la nouvelle à
côté de l'ancienne, par lots, pour ne jamais bloquer les écrans.

`FileRelay` relaie le fichier : mpv peut y sauter où il veut, et après une
coupure la suite est redemandée à l'octet près. Un saut ferme l'ancienne
connexion avant d'ouvrir la nouvelle.

Quand la connexion est plus lente que la vidéo, `FilePolicy` refait jusqu'à
60 s de réserve avant de repartir : un arrêt long plutôt que dix courts.

`Watching` retient la position par nom de titre, saison et épisode, dans la base
de l'usager. Elle survit donc à un changement de fournisseur.

## L'accueil

`HomeScreen` se dessine à partir de la copie locale : les tendances, les titres
commencés, les chaînes favorites, puis le reste. Les rangées de séries et de
films montrent la dernière catégorie ouverte dans chaque section. `NowPlaying`
demande le guide des favoris un à la fois, et jamais pendant la lecture.

Les trois sections s'ouvrent dans le même ordre : tendances, continuer à
regarder, Ma liste, puis les catégories. Les outils et la connexion sont dans
`SettingsScreen`, chacun avec une phrase qui dit à quoi il sert.

Personne ne publie la popularité des chaînes : `ChannelHistory` compte donc les
minutes passées devant chacune, sur l'appareil seulement (`channels.json`).

## Les mises à jour

La télé lit `version.json` sur la branche `tv`, télécharge l'APK du commit
indiqué, vérifie son empreinte SHA-256, puis ouvre l'installateur d'Android.
`tv.apk`, en 32 bits, s'installe partout; les
télés en 64 bits reçoivent ensuite le leur. Pour publier : `tool/build_tv.sh <dossier>`, puis
`tool/publish_tv.sh <dossier> "<nouveautés>"`. La branche doit rester
lisible sans compte. L'APK doit porter la même signature que l'installé.

## Les tendances

`Trends` lit le classement de TMDB, du jour ou de la semaine, avec la clé gratuite
de l'usager (Paramètres, « Tendances »). TMDB n'a pas de classement du mois : on
prend alors les plus populaires de ce qui est sorti depuis trente jours. Chaque
période est demandée seulement quand on la regarde. La clé est gardée dans le stockage sécurisé et jamais
dans le dépôt. `VodCatalog.available` ne retient que les titres de la copie
locale : même nom, en français ou en anglais, et même année à un an près. Les versions
dans une autre langue sont écartées, selon leur nom ou leur catégorie.

## Le match du Canadien

`Hockey` lit l'horaire public de la LNH (`api-web.nhle.com`), non officiel : le
dernier reçu reste sur l'appareil, et sans horaire la carte disparaît. Pour
chaque diffuseur, on cherche la chaîne choisie par l'usager, puis un favori du
même nom, puis la liste. Un appui long sur la carte change la chaîne.

## Les favoris

Ils vivent dans leur propre base (`lib/favorites/`), que l'appli ne vide jamais.
Un changement de schéma y demande une vraie migration.

Après chaque mise à jour de la liste, `Favorites.relink` retrouve chaque chaîne :
même numéro **et** même nom, puis même identifiant de guide, puis même nom dans le
même pays. Le numéro seul ne suffit que chez le même fournisseur : ailleurs, il
désigne une autre chaîne. Un favori introuvable reste dans la liste, à rattacher à
la main.

Après un changement dans un `tables.drift` : `dart run build_runner build`.

## Développer

```sh
flutter pub get
flutter analyze
flutter test                      # ffmpeg et libmpv pour les tests de lecture
flutter build apk --release --target-platform android-arm,android-arm64
```

Faux serveur Xtream, avec pannes sur commande :

```sh
dart run tool/fake_xtream_server.dart flux.ts 162500 8080   # demo / secret
curl 'http://localhost:8080/_control?mode=close&seconds=34'
```

Une adresse de flux contient le mot de passe : elle ne va ni à l'écran, ni dans
un journal, ni dans un message d'erreur.
