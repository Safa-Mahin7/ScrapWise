import '../../household_strings.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';
import '../../widgets/pickup_map.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/widgets/sw_button.dart';
import '../../../auth/services/session_controller.dart';
import '../../models/locality_model.dart';
import '../../models/pickup_booking_model.dart';
import '../../models/scrap_material.dart';
import '../../services/household_api_service.dart';

/// Modal bottom sheet for requesting a scrap pickup.
/// Strictly enforces that households never enter scrap weights.
class BookPickupSheet extends StatefulWidget {
  const BookPickupSheet({
    super.key,
    this.apiService,
    this.sessionController,
    this.initialPoint,
    this.initialLocality,
  });

  final LatLng? initialPoint;
  final String? initialLocality;
  final HouseholdApiService? apiService;
  final SessionController? sessionController;

  static Future<void> show(
    BuildContext context, {
    HouseholdApiService? apiService,
    SessionController? sessionController,
    LatLng? initialPoint,
    String? initialLocality,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) => BookPickupSheet(
        apiService: apiService,
        sessionController: sessionController,
        initialPoint: initialPoint,
        initialLocality: initialLocality,
      ),
    );
  }

  @override
  State<BookPickupSheet> createState() => _BookPickupSheetState();
}

class _BookPickupSheetState extends State<BookPickupSheet> {
  late final HouseholdApiService _apiService;
  late final SessionController _session;

  int _currentStep = 0;
  String _bookingType = 'household';
  Map<String, int>? _fees;
  bool _feeError = false;

  String _price(int paise) => '₹${(paise / 100).toStringAsFixed(2)}';

  Future<void> _loadFees() async {
    setState(() {
      _fees = null;
      _feeError = false;
    });
    try {
      final fees = await _apiService.fetchPickupFees();
      if (mounted) setState(() => _fees = fees);
    } catch (_) {
      if (mounted) setState(() => _feeError = true);
    }
  }

  // Form selections
  final Set<String> _selectedMaterials = <String>{};
  LocalityModel? _selectedLocality;
  List<LocalityModel> _localities = LocalityModel.verifiedBallariLocalities;

  final TextEditingController _addressController = TextEditingController();
  final TextEditingController _notesController = TextEditingController();

  LatLng? _point, _focus;

  DateTime _preferredDate = DateTime.now().add(const Duration(days: 1));
  String _selectedSlot = 'morning';

  bool _isSubmitting = false;
  String? _submissionError;
  PickupBookingResponse? _submittedResponse;
  Future<Map<String, dynamic>>? _paymentInfo;
  String _feeHelp() => _fees?['separate'] == 1
      ? (_fees?['demo'] == 1
          ? 'Demo only: no money is transferred. Admin verifies the test booking fee before dispatch.'
          : 'Pay the booking fee separately to ScrapWise. The full scrap value is paid to you. Dispatch starts after payment verification.')
      : householdStrings(context).pickupFeeHelp;

  @override
  void initState() {
    super.initState();
    _apiService = widget.apiService ?? HouseholdApiService();
    _session = widget.sessionController ?? SessionController.instance;
    _point = widget.initialPoint;
    _loadLocalities();
    _loadFees();
  }

  @override
  void dispose() {
    _addressController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  Future<void> _loadLocalities() async {
    try {
      final list = await _apiService.fetchLocalities();
      if (mounted) {
        setState(() {
          final selectedId =
              _selectedLocality?.localityId ?? widget.initialLocality;
          _localities = list;
          _selectedLocality =
              list.where((loc) => loc.localityId == selectedId).firstOrNull;
        });
      }
    } catch (_) {}
  }

  Future<void> _selectDate() async {
    final tomorrow = DateTime.now().add(const Duration(days: 1));
    final picked = await showDatePicker(
      context: context,
      initialDate:
          _preferredDate.isBefore(tomorrow) ? tomorrow : _preferredDate,
      firstDate: tomorrow,
      lastDate: DateTime.now().add(const Duration(days: 30)),
    );
    if (picked != null && mounted) {
      setState(() => _preferredDate = picked);
    }
  }

  Future<void> _submitRequest() async {
    final acceptedFee = _fees?[_bookingType];
    if (_isSubmitting || acceptedFee == null) return;

    final userId = _session.user?['user_id'] as String?;
    if (userId == null || userId.isEmpty) {
      setState(
          () => _submissionError = 'You must be signed in to book a pickup.');
      return;
    }

    if (_selectedMaterials.isEmpty) {
      setState(() => _submissionError = 'Please select at least one material.');
      return;
    }

    if (_selectedLocality == null) {
      setState(() => _submissionError = 'Please select your locality.');
      return;
    }

    if (_addressController.text.trim().isEmpty) {
      setState(() => _submissionError = 'Please enter your pickup address.');
      return;
    }

    if (_point == null) {
      setState(() => _submissionError =
          'Accurate pickup coordinates are required for route planning. Please confirm your location.');
      return;
    }

    setState(() {
      _isSubmitting = true;
      _submissionError = null;
    });

    try {
      final booking = PickupBookingRequest(
        householdId: userId,
        bookingType: _bookingType,
        acceptedFeePaise: acceptedFee,
        localityId: _selectedLocality!.localityId,
        latitude: _point!.latitude,
        longitude: _point!.longitude,
        preferredDate: _preferredDate,
        preferredTimeSlot: _selectedSlot,
        materials: _selectedMaterials.toList(),
        address: _addressController.text.trim(),
        notes: _notesController.text.trim(),
      );

      final response = await _apiService.createPickupRequest(booking);
      if (mounted) {
        setState(() {
          _isSubmitting = false;
          _submittedResponse = response;
          if (response.status == 'awaiting_fee_payment') {
            _paymentInfo = _apiService.bookingPaymentInfo();
          }
        });
      }
    } on PickupFeeChanged {
      if (!mounted) return;
      setState(() {
        _isSubmitting = false;
        _submissionError = householdStrings(context).pickupFeeChanged;
      });
      await _loadFees();
    } on ServiceUnavailableException catch (e) {
      if (mounted) {
        setState(() {
          _isSubmitting = false;
          _submissionError = e.message;
        });
      }
    } on DioException catch (e) {
      if (mounted) {
        final message = (e.response?.statusCode == 404)
            ? 'Pickup booking is not available yet. The collection service is still being connected.'
            : 'Unable to submit pickup request right now. Please try again.';
        setState(() {
          _isSubmitting = false;
          _submissionError = message;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _isSubmitting = false;
          _submissionError =
              'Unable to submit pickup request right now. Please try again.';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.88,
        ),
        child: Padding(
          padding: EdgeInsets.only(
            left: 20,
            right: 20,
            top: 8,
            bottom: MediaQuery.of(context).viewInsets.bottom + 20,
          ),
          child: _submittedResponse != null
              ? _buildSuccessView(_submittedResponse!)
              : Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildHeader(),
                    const SizedBox(height: 12),
                    _buildStepIndicator(),
                    const Divider(height: 24),
                    Flexible(
                      child: SingleChildScrollView(
                        child: switch (_currentStep) {
                          0 => _buildLocationStep(),
                          1 => _buildMaterialsStep(),
                          2 => _buildScheduleStep(),
                          _ => _buildReviewStep(),
                        },
                      ),
                    ),
                    const SizedBox(height: 16),
                    _buildNavButtons(),
                  ],
                ),
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return Row(
      children: [
        const CircleAvatar(
          radius: 20,
          backgroundColor: AppColors.surfaceVariant,
          child: Icon(Icons.event_available_outlined,
              color: AppColors.primary, size: 22),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Request a scrap pickup',
                  style: AppTextStyles.titleLarge),
              Text(
                'No weight entry needed. Collector weighs during visit.',
                style: AppTextStyles.caption
                    .copyWith(color: AppColors.primaryDark),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildStepIndicator() {
    return Row(
      children: [
        _buildStepPill(0, householdStrings(context).hhLocationStep),
        const SizedBox(width: 8),
        _buildStepPill(1, householdStrings(context).hhMaterialsStep),
        const SizedBox(width: 8),
        _buildStepPill(2, householdStrings(context).hhScheduleStep),
        const SizedBox(width: 8),
        _buildStepPill(3, householdStrings(context).hhReview),
      ],
    );
  }

  Widget _buildStepPill(int index, String label) {
    final isActive = _currentStep == index;
    final isDone = _currentStep > index;

    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 6),
        decoration: BoxDecoration(
          color: isActive
              ? AppColors.primary
              : isDone
                  ? AppColors.surfaceVariant
                  : AppColors.grey100,
          borderRadius: BorderRadius.circular(8),
        ),
        alignment: Alignment.center,
        child: Text(
          label,
          style: AppTextStyles.caption.copyWith(
            color: isActive
                ? Colors.white
                : isDone
                    ? AppColors.primaryDark
                    : AppColors.grey600,
            fontWeight: isActive || isDone ? FontWeight.w600 : FontWeight.w400,
          ),
        ),
      ),
    );
  }

  Widget _buildMaterialsStep() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Select materials available for collection',
          style: AppTextStyles.titleMedium,
        ),
        const SizedBox(height: 4),
        const Text(
          'Pick all the dry scrap categories you want collected.',
          style: AppTextStyles.bodySmall,
        ),
        const SizedBox(height: 16),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: ScrapMaterial.standardMaterials.map((material) {
            final isSelected = _selectedMaterials.contains(material.id);
            return FilterChip(
              avatar: Icon(
                material.icon,
                size: 18,
                color: isSelected ? Colors.white : AppColors.primary,
              ),
              label: Text(material.name),
              selected: isSelected,
              selectedColor: AppColors.primary,
              checkmarkColor: Colors.white,
              labelStyle: AppTextStyles.bodyMedium.copyWith(
                color: isSelected ? Colors.white : AppColors.textPrimary,
                fontWeight: isSelected ? FontWeight.w600 : FontWeight.w400,
              ),
              onSelected: (selected) {
                setState(() {
                  if (selected) {
                    _selectedMaterials.add(material.id);
                  } else {
                    _selectedMaterials.remove(material.id);
                  }
                });
              },
            );
          }).toList(),
        ),
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: AppColors.surfaceVariant,
            borderRadius: BorderRadius.circular(12),
          ),
          child: const Row(
            children: [
              Icon(Icons.scale_outlined, color: AppColors.primary, size: 20),
              SizedBox(width: 10),
              Expanded(
                child: Text(
                  'No weight entry required: The collector physically weighs scrap on-site.',
                  style: AppTextStyles.bodySmall,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildLocationStep() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('Locality & Pickup Location',
            style: AppTextStyles.titleMedium),
        const SizedBox(height: 12),
        DropdownButtonFormField<LocalityModel>(
          key: ValueKey(_selectedLocality?.localityId),
          initialValue: _selectedLocality,
          isExpanded: true,
          decoration: const InputDecoration(
            labelText: 'Operational Locality (Ballari)',
            prefixIcon: Icon(Icons.location_city_outlined),
          ),
          items: _localities.map((loc) {
            return DropdownMenuItem(
              value: loc,
              child: Text('${loc.localityName} (${loc.placeType})'),
            );
          }).toList(),
          onChanged: (loc) {
            setState(() {
              _selectedLocality = loc;
              if (loc != null) _focus = LatLng(loc.latitude, loc.longitude);
            });
          },
        ),
        const SizedBox(height: 14),
        TextFormField(
          controller: _addressController,
          decoration: const InputDecoration(
            labelText: 'Pickup Address *',
            hintText: 'House/flat number, building name, street',
            prefixIcon: Icon(Icons.home_outlined),
          ),
          maxLines: 2,
        ),
        const SizedBox(height: 16),
        Text(householdStrings(context).hhChoosePoint),
        const SizedBox(height: 8),
        SizedBox(
          height: 250,
          child: PickupMap(
            selection: _point,
            focus: _focus,
            onSelect: (point) => setState(() => _point = point),
          ),
        ),
        if (_point case final point?)
          Text(
              '${point.latitude.toStringAsFixed(5)}, ${point.longitude.toStringAsFixed(5)}'),
      ],
    );
  }

  Widget _bookingOptions() {
    final s = householdStrings(context);
    final fees = _fees;
    if (_feeError) {
      return TextButton.icon(
        onPressed: _loadFees,
        icon: const Icon(Icons.refresh),
        label: Text('${s.couldLoadFeeConfiguration} ${s.retryButton}'),
      );
    }
    if (fees == null) return const LinearProgressIndicator();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(s.pickupBookingType, style: AppTextStyles.titleMedium),
        Wrap(spacing: 8, children: [
          for (final type in ['household', 'society'])
            ChoiceChip(
              key: ValueKey('booking-$type'),
              label: Text(
                '${type == 'household' ? s.hhHousehold : s.societyBooking} · ${_price(fees[type]!)}',
              ),
              selected: type == _bookingType,
              onSelected: _isSubmitting ? null : (_) => setState(() {
                _bookingType = type;
                _submissionError = null;
              }),
            ),
        ]),
        if (_bookingType == 'society') Text(s.societyBookingHelp),
        Text(_feeHelp(), style: AppTextStyles.bodySmall),
        const SizedBox(height: 12),
      ],
    );
  }

  Widget _buildScheduleStep() {
    final formattedDate =
        MaterialLocalizations.of(context).formatMediumDate(_preferredDate);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('Schedule & Slot', style: AppTextStyles.titleMedium),
        const SizedBox(height: 12),
        _bookingOptions(),
        const SizedBox(height: 10),
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: const Icon(Icons.calendar_today_outlined,
              color: AppColors.primary),
          title: const Text('Preferred Date', style: AppTextStyles.bodyMedium),
          subtitle: Text(formattedDate, style: AppTextStyles.titleMedium),
          trailing: TextButton(
            onPressed: _selectDate,
            child: const Text('Change'),
          ),
        ),
        const SizedBox(height: 8),
        const Text('Preferred Time Slot', style: AppTextStyles.bodyMedium),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final slot in ['morning', 'afternoon', 'evening'])
              ChoiceChip(
                label: Text(pickupTimeSlot(context, slot)),
                selected: _selectedSlot == slot,
                onSelected: (_) => setState(() => _selectedSlot = slot),
              ),
          ],
        ),
        const SizedBox(height: 16),
        TextFormField(
          controller: _notesController,
          decoration: const InputDecoration(
            labelText: 'Optional Notes for Collector',
            hintText: 'e.g. Ring bell 2B, gate near temple',
            prefixIcon: Icon(Icons.notes_outlined),
          ),
          maxLines: 2,
        ),
        const SizedBox(height: 16),
      ],
    );
  }

  Widget _buildReviewStep() {
    final formattedDate =
        MaterialLocalizations.of(context).formatMediumDate(_preferredDate);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('Review Booking Summary', style: AppTextStyles.titleMedium),
        const SizedBox(height: 12),
        if (_fees == null)
          _bookingOptions()
        else ...[
          Text(
            '${_bookingType == 'society' ? householdStrings(context).societyBooking : householdStrings(context).hhHousehold}'
            ' · ${householdStrings(context).convenienceFee} ${_price(_fees![_bookingType]!)}',
            style: AppTextStyles.titleMedium,
          ),
          Text(_feeHelp()),
        ],
        const SizedBox(height: 8),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppColors.grey300),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildSummaryRow(
                'Materials (${_selectedMaterials.length})',
                ScrapMaterial.standardMaterials
                    .where(
                        (material) => _selectedMaterials.contains(material.id))
                    .map((material) => material.name)
                    .join(', '),
              ),
              const Divider(height: 12),
              _buildSummaryRow(
                householdStrings(context).hhLocality,
                _selectedLocality?.localityName ?? 'Not chosen',
              ),
              const Divider(height: 12),
              _buildSummaryRow(
                'Pickup Address',
                _addressController.text.trim().isEmpty
                    ? 'Not entered'
                    : _addressController.text.trim(),
              ),
              const Divider(height: 12),
              _buildSummaryRow(
                'Schedule',
                '$formattedDate (${pickupTimeSlot(context, _selectedSlot)})',
              ),
              const Divider(height: 12),
              _buildSummaryRow(
                'Weight Entry',
                'None (Collector weighs on-site)',
              ),
            ],
          ),
        ),
        if (_submissionError != null) ...[
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.error.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Row(
              children: [
                const Icon(Icons.error_outline,
                    color: AppColors.error, size: 20),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    _submissionError!,
                    style: AppTextStyles.bodySmall
                        .copyWith(color: AppColors.error),
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildSummaryRow(String label, String value) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 120,
          child: Text(label, style: AppTextStyles.caption),
        ),
        Expanded(
          child: Text(value, style: AppTextStyles.bodyMedium),
        ),
      ],
    );
  }

  Widget _buildNavButtons() {
    return Row(
      children: [
        if (_currentStep > 0)
          Expanded(
            child: OutlinedButton(
              onPressed:
                  _isSubmitting ? null : () => setState(() => _currentStep--),
              child: const Text('Back'),
            ),
          ),
        if (_currentStep > 0) const SizedBox(width: 12),
        Expanded(
          flex: 2,
          child: SwButton(
            label: _currentStep == 3 ? 'Confirm & Submit' : 'Next Step',
            isLoading: _isSubmitting,
            onPressed: () {
              if (_currentStep >= 2 && _fees == null) {
                if (_feeError) _loadFees();
                return;
              }
              if (_currentStep == 3) {
                _submitRequest();
                return;
              }
              final error = switch (_currentStep) {
                0 when _selectedLocality == null =>
                  'Please select your locality.',
                0 when _addressController.text.trim().isEmpty =>
                  'Please enter your pickup address.',
                0 when _point == null =>
                  householdStrings(context).hhMissingPoint,
                1 when _selectedMaterials.isEmpty =>
                  'Please select at least one material.',
                2
                    when _addressController.text.trim().length +
                            _notesController.text.trim().length +
                            1 >
                        500 =>
                  householdStrings(context).hhShortNotes,
                _ => null,
              };
              if (error != null) {
                ScaffoldMessenger.of(context)
                    .showSnackBar(SnackBar(content: Text(error)));
                return;
              }
              setState(() => _currentStep++);
            },
          ),
        ),
      ],
    );
  }

  Widget _buildSuccessView(PickupBookingResponse response) {
    return SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          const SizedBox(height: 16),
          const CircleAvatar(
            radius: 36,
            backgroundColor: AppColors.surfaceVariant,
            child: Icon(Icons.check_circle_rounded,
                color: AppColors.primary, size: 48),
          ),
          const SizedBox(height: 16),
          const Text('Pickup Request Submitted!',
              style: AppTextStyles.headlineMedium),
          const SizedBox(height: 8),
          Text(
            'Request ID: ${response.requestId}',
            style: AppTextStyles.caption.copyWith(fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.grey100),
            ),
            child: Column(
              children: [
                _buildSummaryRow('Status', response.status.toUpperCase()),
                const Divider(),
                _buildSummaryRow(
                    householdStrings(context).hhLocality, response.localityId),
                const Divider(),
                _buildSummaryRow(
                  'Preferred Date',
                  '${response.preferredDate.day}/${response.preferredDate.month}/${response.preferredDate.year} (${response.preferredTimeSlot})',
                ),
                const Divider(),
                _buildSummaryRow('Materials', response.materials.join(', ')),
              ],
            ),
          ),
          const SizedBox(height: 20),
          if (response.status == 'awaiting_fee_payment') ...[
            const Text('Booking fee awaiting verification', style: AppTextStyles.titleLarge),
            Text('Fee: ${_price(response.acceptedFeePaise ?? 0)}'),
            FutureBuilder<Map<String, dynamic>>(
              future: _paymentInfo,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const LinearProgressIndicator();
                }
                if (snapshot.hasError || !snapshot.hasData) {
                  return const Text('Payment instructions unavailable. Do not pay; contact ScrapWise.');
                }
                final data = snapshot.data!;
                if (data['booking_fee_mode'] == 'demo') {
                  return const Text('DEMO ONLY. No payment is made. Admin can verify the test booking using the request ID above.');
                }
                if (data['booking_fee_mode'] != 'manual' || data['booking_upi_id'] == null) {
                  return const Text('Payment unavailable. Do not pay; contact ScrapWise.');
                }
                return Column(children: [
                  const Text('Pay the exact booking fee using your UPI app.'),
                  SelectableText(data['booking_upi_id'].toString()),
                  const Text('Provide the bank transaction reference and request ID to ScrapWise admin for verification. Do not pay twice.'),
                ]);
              },
            ),
            const Text('The collector receives the booking only after verification and pays the full scrap value.'),
          ] else
            const Text(
              'The collector will visit your address, physically weigh the materials, and enter the mutually agreed transaction rates.',
              textAlign: TextAlign.center,
              style: AppTextStyles.bodyMedium,
            ),
          const SizedBox(height: 24),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Back to Home'),
            ),
          ),
        ],
      ),
    );
  }
}
