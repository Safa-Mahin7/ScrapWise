import '../../../core/constants/app_constants.dart';

enum HouseholdSection {
  home(''),
  collection('collection'),
  activity('activity'),
  rewards('rewards'),
  ewaste('e-waste'),
  prices('prices'),
  guide('guide'),
  profile('profile');

  const HouseholdSection(this.segment);
  final String segment;

  String get path => segment.isEmpty
      ? AppConstants.routeHouseholdDashboard
      : '${AppConstants.routeHouseholdDashboard}/$segment';

  static HouseholdSection? atPath(String path) =>
      values.where((section) => section.path == path).firstOrNull;
}
