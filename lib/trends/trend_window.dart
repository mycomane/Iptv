import '../lang.dart';

/// Sur combien de jours on mesure une popularité.
enum TrendWindow {
  day(1),
  week(7),
  month(30);

  const TrendWindow(this.days);

  final int days;

  String get label => switch (this) {
    day => tr('Jour', 'Day'),
    week => tr('Semaine', 'Week'),
    month => tr('Mois', 'Month'),
  };
}
