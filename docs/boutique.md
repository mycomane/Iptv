# Version des magasins

La même appli, compilée avec `--dart-define=BOUTIQUE=true`. Sans ce drapeau,
rien ne change : pas d'essai, pas d'achat, pas de compte.

| | Version personnelle | Version des magasins |
|---|---|---|
| Lecture | toujours ouverte | 7 jours d'essai, puis un achat |
| Synchro | code partagé | compte par courriel |
| Match | horaire de la LNH | équipe favorite, dans le guide du fournisseur |
| Tendances, TMDB | oui | non (licence commerciale requise) |
| Mises à jour | dans l'appli | par le magasin |
| Langue | français | celle de l'appareil : français, sinon anglais |

Pas de choix de langue dans l'appli : l'iPhone et Android 13 ou plus récent
offrent ce choix pour chaque appli dans leurs réglages (`xml/langues.xml`,
`*.lproj`). Pas confirmé sur les télés.

L'horaire de la LNH n'est permis que pour un usage personnel et non commercial.

## Compiler

    flutter build appbundle --release --dart-define=BOUTIQUE=true \
      --dart-define=REVENUECAT_GOOGLE=goog_…
    flutter build ipa --release --dart-define=BOUTIQUE=true \
      --dart-define=REVENUECAT_APPLE=appl_…

Ces deux clés sont publiques, faites pour être dans l'appli.

## Produits

| Identifiant | Magasin | Type | Prix |
|---|---|---|---|
| `trivue_a_vie` | Apple et Google | achat unique (non consommable) | 19,99 $ CA, 14,99 $ US |
| `trivue_essai_7_jours` | Apple seulement | non consommable, « Essai de 7 jours » | 0 $ |

Partage familial activé sur `trivue_a_vie`. Google n'accepte pas d'article à
0 $ : l'essai Android est tenu par `trivue_essai` (`supabase/compte.sql`).

Dans RevenueCat : droit `trivue`, relié à `trivue_a_vie` des deux magasins;
transfert des achats à « Keep with original App User ID ».

## Supabase

1. `synchro.sql`, puis `compte.sql`, dans « SQL Editor ».
2. Un service d'envoi de courriels (SMTP), et `{{ .Token }}` dans les modèles
   « Magic Link » et « Confirm signup ».
3. Pour la révision : la fonction `demo` (`functions/demo/index.ts`), et ses
   vidéos dans un dossier public de Storage (50 Mo au plus par fichier).

## Fiches des magasins

- Nom : « Trivue » seul, partout. L'écran d'ouverture montre le logo seul.
- App Store, sous-titre (30 caractères au plus) : « Lecteur IPTV »; en
  anglais, « IPTV player ».
- Google Play n'a pas de sous-titre : « IPTV » va dans la description courte
  (80 caractères au plus).
- « Xtream » : dans la description seulement, comme fait technique, jamais dans
  le nom ni le sous-titre.
- « M3U » : à écrire seulement quand l'appli lira ces listes. Pour l'instant,
  elle ne lit que les accès Xtream.
- Trivue ne fournit aucun contenu : le dire dans la description.

## Notes for the reviewer

Trivue is a video player. It ships with no channels, movies, playlists or
links to any, does not sell or recommend a provider, and shows only what the
user's own server returns. The first screen asks for that server.

**Demo server.** Every video on it is an excerpt of *Sintel* or *Tears of
Steel*, © Blender Foundation, Creative Commons BY 3.0. Address, username and
password are in the sign-in fields of this submission.

**Trial and purchase.** Opening any video shows the purchase screen. "Start my
7 days" is a free non-consumable (Apple) or free with no purchase (Google).
After 7 days the app still opens, but playback needs the one-time purchase
"Trivue for life". No subscription, no ads. "Restore my purchases" is on the
same screen, also reached from the badge icon on the home screen.

**Account (optional).** It lets one purchase work on all of the user's devices.
Sign in with an email address and a one-time code; "Delete my account" is on
the same screen. Nothing requires an account.

**What makes Trivue different**
- Keeps a reserve of video that adapts to the connection, so short outages do
  not freeze the picture, and moves to a lighter version of the same channel
  when the connection weakens.
- Favourites survive a change of server or password.
- A freeze log tells the user whether a freeze came from the connection or the
  provider.
- Favourite team: finds the next game in the user's own TV guide.
- Designed for the remote on TV and for touch on phones and tablets.
