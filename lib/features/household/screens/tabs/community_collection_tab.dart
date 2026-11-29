import '../../household_strings.dart';
import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';
import '../../models/locality_model.dart';
import '../../models/pickup_booking_model.dart';
import '../../widgets/pickup_map.dart';

class CommunityCollectionTab extends StatelessWidget {
  const CommunityCollectionTab({
    super.key,
    required this.scrollController,
    required this.localities,
    required this.locality,
    required this.point,
    required this.focus,
    required this.onLocality,
    required this.onPoint,
    required this.pickups,
    required this.onOpenPickup,
    required this.onRequestPickup,
    required this.onViewPickups,
    required this.activity,
  });

  final ScrollController scrollController;
  final List<LocalityModel> localities;
  final String? locality;
  final LatLng? point, focus;
  final ValueChanged<LocalityModel> onLocality;
  final ValueChanged<LatLng> onPoint;
  final List<PickupBookingResponse> pickups;
  final ValueChanged<PickupBookingResponse> onOpenPickup;
  final VoidCallback onRequestPickup, onViewPickups;
  final Widget activity;

  @override
  Widget build(BuildContext context) {
    final typography = Theme.of(context).textTheme.copyWith(
          headlineMedium: Theme.of(context).textTheme.headlineMedium?.copyWith(
                fontFamily: 'Georgia',
                fontFamilyFallback: const [
                  'Noto Sans Kannada',
                  'Noto Sans Devanagari',
                  'Noto Sans Telugu',
                  'Noto Nastaliq Urdu'
                ],
                color: const Color(0xff234734),
              ),
        );
    return LayoutBuilder(builder: (context, constraints) {
      final wide = constraints.maxWidth >= 850;
      final map = SizedBox(
        height: wide ? 458 : 310,
        child: PickupMap(
          selection: point,
          focus: focus,
          onSelect: onPoint,
          pickups: pickups,
          onOpenPickup: onOpenPickup,
        ),
      );
      final controls = Container(
        padding: const EdgeInsets.all(22),
        decoration: BoxDecoration(
          color: const Color(0xffe5ebe0),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(householdStrings(context).hhLocation,
                style: typography.titleLarge),
            const SizedBox(height: 8),
            Text(householdStrings(context).hhPinHelp),
            const SizedBox(height: 20),
            DropdownButtonFormField<String>(
              key: ValueKey(locality),
              initialValue:
                  localities.any((item) => item.localityId == locality)
                      ? locality
                      : null,
              isExpanded: true,
              decoration: InputDecoration(
                filled: true,
                fillColor: Colors.white,
                labelText: householdStrings(context).hhLocality,
              ),
              items: [
                for (final item in localities)
                  DropdownMenuItem(
                      value: item.localityId, child: Text(item.localityName)),
              ],
              onChanged: localities.isEmpty
                  ? null
                  : (id) => onLocality(
                      localities.firstWhere((item) => item.localityId == id)),
            ),
            if (point case final selected?) ...[
              const SizedBox(height: 12),
              Text(
                  '${selected.latitude.toStringAsFixed(5)}, ${selected.longitude.toStringAsFixed(5)}'),
            ],
            const SizedBox(height: 18),
            FilledButton.icon(
              onPressed: onRequestPickup,
              icon: const Icon(Icons.add),
              label: Text(householdStrings(context).hhSchedule),
            ),
          ],
        ),
      );
      return ListView(
        controller: scrollController,
        padding: EdgeInsets.symmetric(horizontal: wide ? 32 : 16, vertical: 20),
        children: [
          Text(householdStrings(context).hhCollection,
              style: typography.headlineMedium),
          const SizedBox(height: 6),
          Text(
            localities
                    .where((item) => item.localityId == locality)
                    .firstOrNull
                    ?.localityName ??
                householdStrings(context).hhBallari,
            style: typography.bodyMedium,
          ),
          const SizedBox(height: 20),
          if (wide)
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: map),
                const SizedBox(width: 16),
                SizedBox(width: 300, child: controls)
              ],
            )
          else ...[map, const SizedBox(height: 12), controls],
          const SizedBox(height: 20),
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: TextButton(
              onPressed: onViewPickups,
              child: Text(householdStrings(context).hhPickups),
            ),
          ),
          activity,
        ],
      );
    });
  }
}
