import 'package:flutter/material.dart';
import '../household/models/pickup_booking_model.dart';
import '../household/widgets/pickup_map.dart';

export '../household/widgets/pickup_map.dart' show CollectionMapPoint;

class CollectionMap extends StatelessWidget {
  const CollectionMap(
      {super.key, required this.pickups, this.points = const []});

  final List<PickupBookingResponse> pickups;
  final List<CollectionMapPoint> points;

  @override
  Widget build(BuildContext context) => PickupMap(
        pickups: pickups,
        points: points,
        showTileErrors: true,
        onOpenPickup: (pickup) => showDialog<void>(
          context: context,
          builder: (context) => AlertDialog(
            title: Text(pickup.requestId),
            content: Text([
              pickup.localityId,
              MaterialLocalizations.of(context)
                  .formatMediumDate(pickup.preferredDate),
              pickup.materials.join(', '),
              if (pickup.notes case final String notes) notes,
            ].join('\n')),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: Text(MaterialLocalizations.of(context).closeButtonLabel),
              ),
            ],
          ),
        ),
      );
}
