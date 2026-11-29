import 'package:flutter/widgets.dart';
import '../../l10n/app_localizations.dart';
import '../../l10n/app_localizations_en.dart';

AppLocalizations householdStrings(BuildContext context) =>
    Localizations.of<AppLocalizations>(context, AppLocalizations) ??
    AppLocalizationsEn();

String pickupTimeSlot(BuildContext context, String value) {
  final strings = householdStrings(context);
  return switch (value) {
    'morning' => strings.hhMorning,
    'afternoon' => strings.hhAfternoon,
    'evening' => strings.hhEvening,
    _ => value,
  };
}
