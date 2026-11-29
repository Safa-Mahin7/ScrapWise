import '../household_strings.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models/pickup_booking_model.dart';

class CollectionMapPoint {
  const CollectionMapPoint(this.point, this.label,
      {this.color, this.cell = const [], this.count, this.marker});

  final LatLng point;
  final String label;
  final Color? color;
  final List<LatLng> cell;
  final int? count;
  final IconData? marker;
}

class PickupMap extends StatefulWidget {
  const PickupMap({
    super.key,
    this.selection,
    this.focus,
    this.onSelect,
    this.pickups = const [],
    this.points = const [],
    this.showTileErrors = false,
    this.onOpenPickup,
  });

  final LatLng? selection;
  final LatLng? focus;
  final ValueChanged<LatLng>? onSelect;
  final List<PickupBookingResponse> pickups;
  final List<CollectionMapPoint> points;
  final bool showTileErrors;
  final ValueChanged<PickupBookingResponse>? onOpenPickup;

  @override
  State<PickupMap> createState() => _PickupMapState();
}

class _PickupMapState extends State<PickupMap> {
  static const _ballari = LatLng(15.145, 76.922);
  final _controller = MapController();
  bool _locating = false;
  bool _tileFailed = false;

  @override
  void didUpdateWidget(covariant PickupMap oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.focus != null && oldWidget.focus != widget.focus) {
      _controller.move(widget.focus!, 16);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _locate() async {
    setState(() => _locating = true);
    try {
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.unableToDetermine) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        throw StateError('Location permission denied');
      }
      final position = await Geolocator.getCurrentPosition(
        locationSettings:
            const LocationSettings(timeLimit: Duration(seconds: 15)),
      );
      if (!mounted) return;
      final point = LatLng(position.latitude, position.longitude);
      widget.onSelect?.call(point);
      _controller.move(point, 17);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(householdStrings(context).hhDeviceError)),
        );
      }
    } finally {
      if (mounted) setState(() => _locating = false);
    }
  }

  void _zoom(double amount) {
    final camera = _controller.camera;
    _controller.move(
        camera.center, (camera.zoom + amount).clamp(3, 19).toDouble());
  }

  @override
  Widget build(BuildContext context) {
    final selection = widget.selection;
    return ClipRRect(
      borderRadius: BorderRadius.circular(20),
      child: Stack(
        children: [
          FlutterMap(
            mapController: _controller,
            options: MapOptions(
              initialCenter: widget.focus ?? selection ?? _ballari,
              initialZoom:
                  widget.focus == null && selection == null ? 13.5 : 16,
              minZoom: 3,
              maxZoom: 19,
              interactionOptions: const InteractionOptions(
                flags: InteractiveFlag.all & ~InteractiveFlag.rotate,
              ),
              onTap: (_, point) => widget.onSelect?.call(point),
            ),
            children: [
              TileLayer(
                urlTemplate: const String.fromEnvironment(
                  'SCRAPWISE_MAP_TILES',
                  defaultValue:
                      'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                ),
                userAgentPackageName: 'com.scrapwise.app',
                errorTileCallback: widget.showTileErrors
                    ? (_, __, ___) {
                        if (mounted && !_tileFailed) {
                          setState(() => _tileFailed = true);
                        }
                      }
                    : null,
              ),
              PolygonLayer(polygons: [
                for (final point in widget.points)
                  if (point.cell.isNotEmpty)
                    Polygon(
                      points: point.cell,
                      color:
                          (point.color ?? Colors.teal).withValues(alpha: .65),
                      borderColor: point.color ?? Colors.teal,
                      borderStrokeWidth: 1,
                    ),
              ]),
              MarkerLayer(
                markers: [
                  for (final point in widget.points)
                    Marker(
                      point: point.point,
                      width: 34,
                      height: 34,
                      child: Tooltip(
                        message: point.label,
                        triggerMode: TooltipTriggerMode.tap,
                        child: point.count == null
                            ? Icon(point.marker ?? Icons.location_on,
                                size: 24,
                                color: point.color ?? const Color(0xff234734))
                            : Center(
                                child: DecoratedBox(
                                decoration: BoxDecoration(
                                  color: point.color ?? Colors.teal,
                                  shape: BoxShape.circle,
                                ),
                                child: Padding(
                                  padding: const EdgeInsets.all(4),
                                  child: Text('${point.count}',
                                      style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 11,
                                          fontWeight: FontWeight.bold)),
                                ),
                              )),
                      ),
                    ),
                  for (final pickup in widget.pickups)
                    if (pickup.hasCoordinates)
                      Marker(
                        point: LatLng(pickup.latitude, pickup.longitude),
                        width: 48,
                        height: 48,
                        child: IconButton.filled(
                          tooltip: pickup.requestId,
                          onPressed: () => widget.onOpenPickup?.call(pickup),
                          icon: const Icon(Icons.inventory_2_outlined),
                        ),
                      ),
                  if (selection != null)
                    Marker(
                      point: selection,
                      alignment: Alignment.topCenter,
                      child: const IgnorePointer(
                        child: Icon(Icons.location_on,
                            color: Color(0xffa13e26), size: 38),
                      ),
                    ),
                ],
              ),
            ],
          ),
          if (_tileFailed)
            PositionedDirectional(
              top: 8,
              start: 8,
              end: 8,
              child: IgnorePointer(
                child: Material(
                  color: Colors.white,
                  child: Padding(
                    padding: const EdgeInsets.all(8),
                    child: Text(
                        householdStrings(context).collectionMapUnavailable),
                  ),
                ),
              ),
            ),
          PositionedDirectional(
            bottom: 0,
            end: 0,
            child: TextButton(
              style: TextButton.styleFrom(
                backgroundColor: Colors.white,
                foregroundColor: const Color(0xff234734),
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                minimumSize: const Size(48, 32),
                shape: const RoundedRectangleBorder(),
              ),
              onPressed: () =>
                  launchUrl(Uri.https('www.openstreetmap.org', '/copyright')),
              child: const Text('© OpenStreetMap contributors',
                  style: TextStyle(fontSize: 11)),
            ),
          ),
          PositionedDirectional(
            top: 12,
            end: 12,
            child: Column(
              children: [
                _control(Icons.add, householdStrings(context).hhZoomIn,
                    () => _zoom(1)),
                _control(Icons.remove, householdStrings(context).hhZoomOut,
                    () => _zoom(-1)),
                if (widget.onSelect != null)
                  _control(
                      Icons.my_location,
                      householdStrings(context).hhDeviceLocation,
                      _locating ? null : _locate),
                if (widget.onSelect != null)
                  _control(
                    Icons.add_location_alt_outlined,
                    householdStrings(context).hhPinCenter,
                    () => widget.onSelect!(_controller.camera.center),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _control(IconData icon, String label, VoidCallback? action) {
    return IconButton.filledTonal(
      style: IconButton.styleFrom(backgroundColor: Colors.white),
      tooltip: label,
      onPressed: action,
      icon: Icon(icon),
    );
  }
}
