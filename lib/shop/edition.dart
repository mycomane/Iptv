/// Vrai dans la version vendue par les magasins, compilée avec
/// `--dart-define=BOUTIQUE=true`. Elle demande l'achat après l'essai, et laisse
/// de côté ce qui n'est permis que pour un usage personnel : l'horaire de la
/// LNH, TMDB, et les mises à jour hors magasin.
const shopEdition = bool.fromEnvironment('BOUTIQUE');
