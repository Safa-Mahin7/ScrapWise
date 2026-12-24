/// Represents a household pickup request submission and status.
class PickupBookingRequest {
  const PickupBookingRequest({
    required this.householdId,
    required this.localityId,
    required this.latitude,
    required this.longitude,
    required this.preferredDate,
    required this.preferredTimeSlot,
    required this.materials,
    this.address,
    this.bookingType = 'household',
    required this.acceptedFeePaise,
    this.notes,
  });

  final String householdId;
  final String localityId;
  final double latitude;
  final double longitude;
  final DateTime preferredDate;
  final String preferredTimeSlot;
  final List<String> materials;
  final String? address;
  final String bookingType;
  final int acceptedFeePaise;
  final String? notes;

  String get _collectionNotes => [address, notes]
      .whereType<String>()
      .map((value) => value.trim())
      .where((value) => value.isNotEmpty)
      .join('\n');

  Map<String, dynamic> toJson() => {
        'household_id': householdId,
        'booking_type': bookingType,
        'accepted_fee_paise': acceptedFeePaise,
        'locality_id': localityId,
        'latitude': latitude,
        'longitude': longitude,
        'preferred_date':
            '${preferredDate.year.toString().padLeft(4, '0')}-${preferredDate.month.toString().padLeft(2, '0')}-${preferredDate.day.toString().padLeft(2, '0')}',
        'preferred_time_slot': preferredTimeSlot,
        'materials': materials,
        if (_collectionNotes.isNotEmpty) 'notes': _collectionNotes,
      };
}

class PickupBookingResponse {
  const PickupBookingResponse({
    required this.requestId,
    required this.householdId,
    required this.localityId,
    required this.latitude,
    required this.longitude,
    required this.preferredDate,
    required this.preferredTimeSlot,
    required this.materials,
    required this.status,
    this.notes,
    this.createdAt,
    this.bookingType = 'household',
    this.acceptedFeePaise,
    this.assignedCollectorId,
    this.assignedAt,
  });

  factory PickupBookingResponse.fromJson(Map<String, dynamic> json) {
    return PickupBookingResponse(
      requestId: json['request_id'] as String? ?? '',
      bookingType: json['booking_type'] as String? ?? 'household',
      acceptedFeePaise: json['accepted_fee_paise'] as int?,
      householdId: json['household_id'] as String? ?? '',
      localityId: json['locality_id'] as String? ?? '',
      latitude: (json['latitude'] as num?)?.toDouble() ?? double.nan,
      longitude: (json['longitude'] as num?)?.toDouble() ?? double.nan,
      preferredDate: json['preferred_date'] != null
          ? DateTime.tryParse(json['preferred_date'] as String) ??
              DateTime.now()
          : DateTime.now(),
      preferredTimeSlot: json['preferred_time_slot'] as String? ?? 'morning',
      materials: (json['materials'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          [],
      status: json['status'] as String? ?? 'pending',
      notes: json['notes'] as String?,
      assignedAt: DateTime.tryParse(json['assigned_at']?.toString() ?? ''),
      assignedCollectorId: json['assigned_collector_id'] as String?,
      createdAt: json['created_at'] != null
          ? DateTime.tryParse(json['created_at'] as String)
          : null,
    );
  }

  final String requestId;
  final String bookingType;
  final int? acceptedFeePaise;
  final String householdId;
  final String localityId;
  final double latitude;
  final double longitude;
  final DateTime preferredDate;
  final String preferredTimeSlot;
  final List<String> materials;
  final String status;
  final String? notes;
  final DateTime? createdAt;
  final String? assignedCollectorId;
  final DateTime? assignedAt;

  bool get hasCoordinates => latitude.abs() <= 90 && longitude.abs() <= 180;
}
