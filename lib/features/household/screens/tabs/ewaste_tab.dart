import '../../household_strings.dart';
import 'dart:typed_data';
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'device_camera_native.dart'
    if (dart.library.js_interop) 'device_camera_web.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../models/ewaste_model.dart';
import '../../services/household_api_service.dart';

/// E-Waste Intelligence Screen.
/// Form for device photography, optional specs, and AI recommendations.
/// Respects strict safety rule: Never generate fictional AI predictions.
class EWasteTab extends StatefulWidget {
  const EWasteTab({
    super.key,
    required this.onOpenGuide,
    this.householdId = '',
    this.apiService,
  });

  final VoidCallback onOpenGuide;
  final String householdId;
  final HouseholdApiService? apiService;

  @override
  State<EWasteTab> createState() => _EWasteTabState();
}

class _EWasteTabState extends State<EWasteTab> {
  final TextEditingController _brandController = TextEditingController();
  final TextEditingController _modelController = TextEditingController();
  final TextEditingController _issuesController = TextEditingController();
  int? _ageYears = 3;

  Uint8List? _imageBytes;
  bool get _imageSelected => _imageBytes != null;
  String? _selectedImageName;
  bool _loading = false;
  bool _pickingPhoto = false;
  bool _manualMode = false;
  bool get _busy => _pickingPhoto || _loading || _loadingQuestions || _checking || _recommending;
  EwasteAssessmentResult? _result;
  EwasteAssessmentResult? _visual;
  bool _checking = false;
  String? _confirmedDevice;
  bool _automaticSelection = false;
  static const _devices = ['smartphone', 'laptop', 'keyboard', 'mouse', 'tv', 'microwave'];
  Map<String, List<String>> _questions = {};
  final Map<String, String> _answers = {};
  Map<String, dynamic>? _recommendation;
  bool _loadingQuestions = false;
  bool _recommending = false;

  Future<void> _loadQuestions(String device, {bool suggested = false}) async {
    setState(() {
      _visual = null;
      _confirmedDevice = device;
      _automaticSelection = suggested;
      _questions = {};
      _answers.clear();
      _recommendation = null;
      _loadingQuestions = true;
    });

    try {
      final service = widget.apiService ?? HouseholdApiService();
      final questions = await service.fetchEwasteQuestions(device);
      if (!mounted) return;
      setState(() {
        _questions = questions;
        _loadingQuestions = false;
        _checking = true;
      });
      try {
        final check = await service.assessEwaste(EwasteAssessmentRequest(
          householdId: widget.householdId,
          imageBytes: _imageBytes!,
          imageFileName: _selectedImageName ?? 'device.jpg',
          confirmedDevice: device,
        ));
        if (mounted && check.confirmedCategory == device) {
          setState(() => _visual = check);
        }
      } catch (_) {
        // The questionnaire remains usable if the experimental check fails.
      } finally {
        if (mounted) setState(() => _checking = false);
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Unable to load questions. Select the device again.')),
        );
      }
    } finally {
      if (mounted) setState(() => _loadingQuestions = false);
    }
  }

  Future<void> _getRecommendation() async {
    if (_confirmedDevice == null) return;

    setState(() {
      _recommending = true;
      _recommendation = null;
    });

    try {
      final service = widget.apiService ?? HouseholdApiService();
      final result = await service.recommendEwaste(
        _confirmedDevice!, _ageYears ?? 3, _answers,
      );
      if (mounted) setState(() => _recommendation = result);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Unable to get recommendation. Please try again.')),
        );
      }
    } finally {
      if (mounted) setState(() => _recommending = false);
    }
  }

  void _clearQuestionnaire() {
    _visual = null;
    _confirmedDevice = null;
    _automaticSelection = false;
    _questions = {};
    _answers.clear();
    _recommendation = null;
  }

  Future<void> _submitAssessment() async {
    if (_imageBytes == null || _loading || widget.householdId.isEmpty) return;

    setState(() {
      _loading = true;
      _manualMode = false;
      _result = null;
      _clearQuestionnaire();
    });

    try {
      final service = widget.apiService ?? HouseholdApiService();

      final result = await service.assessEwaste(
        EwasteAssessmentRequest(
          householdId: widget.householdId,
          imageBytes: _imageBytes!,
          imageFileName: _selectedImageName ?? 'device.jpg',
          deviceBrand: _brandController.text,
          deviceModel: _modelController.text,
          deviceAgeYears: _ageYears,
          userReportedIssues: _issuesController.text,
        ),
      );

      if (mounted) {
        setState(() {
          _result = result;
          _loading = false;
        });
        final device = result.predictedDeviceType.toLowerCase();
        if (_devices.contains(device) && result.confidence >= 0.85) {
          // The suggested device is editable. These checks are provisional
          // until the user reviews the category and answers the questions.
          unawaited(_loadQuestions(device, suggested: true));
        }
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Assessment unavailable. Please check your session and try again.'),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _loading = false);
      }
    }
  }

  @override
  void dispose() {
    _brandController.dispose();
    _modelController.dispose();
    _issuesController.dispose();
    super.dispose();
  }

  Future<void> _pickImage({bool camera = false}) async {
    if (_busy) return;
    setState(() => _pickingPhoto = true);
    try {
      final image = camera
          ? await captureDevicePhoto()
          : await ImagePicker().pickImage(
              source: ImageSource.gallery, maxWidth: 1600, maxHeight: 1600,
              imageQuality: 90);
      if (image == null) return;
      final bytes = await image.readAsBytes();
      if (!mounted) return;
      if (bytes.isEmpty || bytes.length > 8 * 1024 * 1024) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Please choose an image under 8 MB.')),
        );
        return;
      }
      setState(() {
        _imageBytes = bytes;
        _selectedImageName = image.name;
        _result = null;
        _manualMode = false;
        _clearQuestionnaire();
      });
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(camera
              ? 'Camera unavailable or permission denied. You can upload a photo instead.'
              : householdStrings(context).hhImageError)),
        );
      }
    } finally {
      if (mounted) setState(() => _pickingPhoto = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 24, 20, 32),
      children: [
        const Row(
          children: [
            CircleAvatar(
              radius: 20,
              backgroundColor: AppColors.surfaceVariant,
              child: Icon(Icons.memory_rounded,
                  color: AppColors.primary, size: 22),
            ),
            SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('E-Waste Intelligence',
                      style: AppTextStyles.headlineMedium),
                  SizedBox(height: 2),
                  Text(
                    'Assess discarded electronics with AI assistance',
                    style: AppTextStyles.bodyMedium,
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 18),

        // Service Availability Alert Banner
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: AppColors.secondary.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
                color: AppColors.secondaryDark.withValues(alpha: 0.3)),
          ),
          child: const Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.construction_rounded,
                  color: AppColors.secondaryDark, size: 22),
              SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'AI-Assisted Device Assessment',
                      style: TextStyle(
                        color: AppColors.secondaryDark,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    SizedBox(height: 4),
                    Text(
                      'AI visual findings are preliminary. Device functionality and safety require physical confirmation. ' 
                      'The photo drives the AI guesses. Brand, model and notes do not affect them. Recommendations use your answers and age where relevant.',
                      style: AppTextStyles.bodySmall,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),

        const SizedBox(height: 24),

        // Image Selection Container
        const Text('Device Photograph', style: AppTextStyles.titleMedium),
        const SizedBox(height: 8),
        InkWell(
          onTap: _busy ? null : () => _pickImage(),
          borderRadius: BorderRadius.circular(16),
          child: Container(
            height: 170,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: _imageSelected ? AppColors.primary : AppColors.grey300,
                width: _imageSelected ? 2 : 1,
              ),
            ),
            child: _imageBytes != null
                ? Image.memory(_imageBytes!,
                    semanticLabel: _selectedImageName,
                    fit: BoxFit.contain,
                    errorBuilder: (_, __, ___) =>
                        const Icon(Icons.broken_image_outlined))
                : Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.add_photo_alternate_outlined,
                            size: 36, color: AppColors.primary),
                        const SizedBox(height: 10),
                        Text(householdStrings(context).hhChoosePhoto,
                            style: AppTextStyles.titleMedium),
                      ],
                    ),
                  ),
          ),
        ),

        const SizedBox(height: 12),
        Wrap(spacing: 10, runSpacing: 8, children: [
          OutlinedButton.icon(
            onPressed: _busy ? null : () => _pickImage(camera: true),
            icon: const Icon(Icons.photo_camera_outlined),
            label: const Text('Take Photo'),
          ),
          OutlinedButton.icon(
            onPressed: _busy ? null : () => _pickImage(),
            icon: const Icon(Icons.upload_file_outlined),
            label: const Text('Upload Photo'),
          ),
        ]),
        const Text('Frame one complete device in good light, with minimal background.'),
        const SizedBox(height: 24),

        // Optional Device Information Form
        const Text('Optional Device Details', style: AppTextStyles.titleMedium),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: TextFormField(
                controller: _brandController,
                decoration: const InputDecoration(
                  labelText: 'Brand',
                  hintText: 'e.g. Samsung, HP',
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: TextFormField(
                controller: _modelController,
                decoration: const InputDecoration(
                  labelText: 'Model',
                  hintText: 'e.g. Galaxy S10',
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        DropdownButtonFormField<int>(
          initialValue: _ageYears,
          decoration:
              const InputDecoration(labelText: 'Approximate Age (Years)'),
          items: [1, 2, 3, 4, 5, 7, 10].map((years) {
            return DropdownMenuItem(
              value: years,
              child: Text('$years ${years == 1 ? "year" : "years"} old'),
            );
          }).toList(),
          onChanged: _recommending ? null : (val) => setState(() {
            _ageYears = val;
            _recommendation = null;
          }),
        ),
        const SizedBox(height: 12),
        TextFormField(
          controller: _issuesController,
          decoration: const InputDecoration(
            labelText: 'Observed Issues / Symptoms',
            hintText: 'e.g. Broken screen, power fault, water damage',
          ),
          maxLines: 2,
        ),

        const SizedBox(height: 20),

        // Assessment Submission Button (Disabled / Honest State)
        FilledButton.icon(
          onPressed: _imageSelected && !_busy && widget.householdId.isNotEmpty
              ? _submitAssessment
              : null,
          icon: const Icon(Icons.psychology_outlined),
          label: Text(_loading ? 'Analysing device...' : 'Submit for AI Assessment'),
        ),

        const SizedBox(height: 28),

        if (_loading)
          const LinearProgressIndicator(),

        if (_result != null)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Preliminary Assessment',
                      style: AppTextStyles.titleLarge),
                  const SizedBox(height: 12),
                  if (_devices.contains(_result!.predictedDeviceType.toLowerCase()) &&
                      _result!.confidence >= 0.85) ...[
                    Row(children: [
                      const Icon(Icons.devices, color: AppColors.primary),
                      const SizedBox(width: 10),
                      Expanded(child: Text(_result!.predictedDeviceType.toUpperCase(),
                          style: AppTextStyles.titleLarge)),
                    ]),
                    Text('Model score: ${(_result!.confidence * 100).toStringAsFixed(2)}%'),
                    const SizedBox(height: 8),
                    const Text('Device suggested automatically. Review the category and answer the condition questions below.'),
                  ] else ...[
                    const Text('Device not identified with confidence. Select the correct category below or retake the photo.'),
                  ],
                  ExpansionTile(
                    tilePadding: EdgeInsets.zero,
                    title: const Text('AI prediction details'),
                    children: [
                      Text(_result!.visualStatus),
                      const Text('Model scores are not measured accuracy.'),
                      for (final guess in _result!.guesses) Text(guess),
                      for (final finding in _result!.visualFindings) Text(finding),
                    ],
                  ),
                ],
              ),
            ),
          ),

        if (_imageSelected && _result == null && !_manualMode && !_busy)
          TextButton(
            onPressed: () => setState(() => _manualMode = true),
            child: const Text('Choose device manually'),
          ),
        if (_result != null || _manualMode) ...[
          const SizedBox(height: 24),
          const Text('Confirm Device and Condition',
              style: AppTextStyles.titleLarge),
          const SizedBox(height: 8),
          const Text('Answer from known condition. Do not switch on a potentially unsafe device to test it.'),
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
            key: ValueKey('device_$_confirmedDevice'),
            initialValue: _confirmedDevice,
            decoration: InputDecoration(labelText: _automaticSelection
                ? 'Suggested device (change if incorrect)' : 'Select device category'),
            items: _devices
                .map((device) => DropdownMenuItem(
                  value: device, child: Text(device.toUpperCase()),
                )).toList(),
            onChanged: (_loadingQuestions || _checking || _recommending)
                ? null : (device) {
                    if (device != null) _loadQuestions(device);
                  },
          ),
          if (_loadingQuestions)
            const LinearProgressIndicator(),
          if (_checking) ...[
            const LinearProgressIndicator(),
            const Text('Visual check running in the background. Answer the questions now.'),
          ],
          if (_confirmedDevice != null && !_checking && !_loadingQuestions) ...[
            const SizedBox(height: 12),
            Text('Visual assessment: $_confirmedDevice', style: AppTextStyles.titleMedium),
            if (_visual == null)
              const Text('Visual check unavailable. No earlier findings are used.')
            else ...[
              Text(_visual!.visualStatus),
              for (final finding in _visual!.visualFindings) Text(finding),
              const SizedBox(height: 8),
              const Text('Potential recoverable materials'),
              for (final item in _visual!.recoverableMaterials) Text(item.material),
            ],
            if (_questions.isEmpty)
              TextButton(onPressed: () => _loadQuestions(_confirmedDevice!),
                child: const Text('Retry questions')),
          ],
          for (final entry in _questions.entries) ...[
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              key: ValueKey('${_confirmedDevice}_${entry.key}'),
              initialValue: _answers[entry.key],
              isExpanded: true,
              decoration: InputDecoration(
                labelText: entry.key == 'water'
                    ? 'Liquid or water exposure'
                    : entry.key.replaceAll('_', ' '),
              ),
              items: entry.value.map((answer) => DropdownMenuItem(
                value: answer, child: Text(answer),
              )).toList(),
              onChanged: _recommending ? null : (answer) {
                if (answer != null) {
                  setState(() {
                    _answers[entry.key] = answer;
                    _recommendation = null;
                  });
                }
              },
            ),
          ],
          const SizedBox(height: 12),
          FilledButton(
            onPressed: _questions.isNotEmpty
                && _answers.length == _questions.length
                && !_recommending
                ? _getRecommendation : null,
            child: Text(_recommending
                ? 'Preparing recommendation...'
                : 'Confirm device & get recommendation'),
          ),
          if (_recommendation != null)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Recommended Pathway',
                        style: AppTextStyles.titleLarge),
                    Text(_recommendation!['pathway'].toString(),
                        style: AppTextStyles.titleLarge),
                    const SizedBox(height: 6),
                    const Text('Based on your reported condition. AI visual findings are shown separately.'),
                    const SizedBox(height: 8),
                    Text(_recommendation!['reason'].toString()),
                    const SizedBox(height: 8),
                    Text(_recommendation!['action'].toString()),
                    const SizedBox(height: 8),
                    const Text('Preliminary recommendation based on reported condition.'),
                  ],
                ),
              ),
            ),
        ],

        // Recommendation Tiers Explanation
        const Text('Assessment Action Categories',
            style: AppTextStyles.titleLarge),
        const SizedBox(height: 12),
        _buildActionTierCard(
          action: RecommendedAction.repair,
          description:
              'Device exhibits minor or modular issues suitable for local repair or battery replacement.',
          color: AppColors.primary,
        ),
        const SizedBox(height: 8),
        _buildActionTierCard(
          action: RecommendedAction.resale,
          description:
              'Fully functioning or refurbished equipment suitable for donation or second-hand marketplace.',
          color: Colors.blue.shade700,
        ),
        const SizedBox(height: 8),
        _buildActionTierCard(
          action: RecommendedAction.recycle,
          description:
              'Non-repairable or severely damaged items routed to authorized e-waste recovery centers.',
          color: AppColors.secondaryDark,
        ),
        const SizedBox(height: 8),
        _buildActionTierCard(
          action: RecommendedAction.manualInspection,
          description:
              'Complex or unclassified electronics requiring physical inspection by an authorized specialist.',
          color: Colors.purple.shade700,
        ),

        const SizedBox(height: 24),
        OutlinedButton.icon(
          onPressed: widget.onOpenGuide,
          icon: const Icon(Icons.health_and_safety_outlined),
          label: const Text('Read Safe E-Waste Handling Guide'),
        ),
      ],
    );
  }

  Widget _buildActionTierCard({
    required RecommendedAction action,
    required String description,
    required Color color,
  }) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.grey100),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              action.label,
              style: TextStyle(
                color: color,
                fontWeight: FontWeight.bold,
                fontSize: 12,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(description, style: AppTextStyles.bodySmall),
          ),
        ],
      ),
    );
  }
}
