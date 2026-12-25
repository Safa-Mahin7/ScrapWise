import 'package:dio/dio.dart';
import '../../../core/network/api_client.dart';
import '../models/locality_model.dart';
import '../models/pickup_booking_model.dart';
import '../models/ewaste_model.dart';
import '../models/scrap_price_model.dart';

class ServiceUnavailableException implements Exception {
  ServiceUnavailableException(this.message);
  final String message;

  @override
  String toString() => message;
}

class PickupFeeChanged implements Exception {}

/// API Service for Household operations.
/// Interacts with FastAPI backend following strict security and truthful state rules.
class HouseholdApiService {
  HouseholdApiService({Dio? dio}) : _dio = dio ?? ApiClient.instance.dio;

  final Dio _dio;

  /// Fetch verified Ballari localities reference points from backend.
  Future<List<LocalityModel>> fetchLocalities() async {
    try {
      final response = await _dio.get<Map<String, dynamic>>(
        '/api/pickups/localities/ballari',
      );
      final data = response.data;
      final list = data?['localities'] as List<dynamic>?;
      if (list != null && list.isNotEmpty) {
        return list
            .map((e) => LocalityModel.fromJson(e as Map<String, dynamic>))
            .toList();
      }
    } catch (_) {
      // Offline fallback to verified static Ballari localities.
    }
    return LocalityModel.verifiedBallariLocalities;
  }

  Future<Map<String, int>> fetchPickupFees() async {
    final response = await _dio.get<Map<String, dynamic>>('/api/pickups/fees');
    final data = response.data!;
    return {
      'household': data['household'] as int,
      'society': data['society'] as int,
      'separate': ['manual', 'demo'].contains(data['booking_fee_mode']) ? 1 : 0,
      'demo': data['booking_fee_mode'] == 'demo' ? 1 : 0,
    };
  }

  Future<Map<String, dynamic>> bookingPaymentInfo() async {
    final response = await _dio.get<Map<String, dynamic>>('/api/pickups/fees');
    return response.data!;
  }

  /// Create a new household pickup request.
  /// Calls real FastAPI POST /api/pickups.
  /// Household never enters estimated or actual weight.
  Future<PickupBookingResponse> createPickupRequest(
    PickupBookingRequest request,
  ) async {
    try {
      final response = await _dio.post<Map<String, dynamic>>(
        '/api/pickups',
        data: request.toJson(),
      );

      final data = response.data;
      if (data == null) {
        throw StateError('Server returned empty response for pickup creation');
      }
      return PickupBookingResponse.fromJson(data);
    } on DioException catch (e) {
      if (e.response?.statusCode == 409) throw PickupFeeChanged();
      if (e.response?.statusCode == 404) {
        throw ServiceUnavailableException(
          'Pickup booking is not available yet. The collection service is still being connected.',
        );
      }
      if (e.response?.statusCode == 503) {
        throw ServiceUnavailableException(
          'Pickup booking is temporarily unavailable. Please try again later.',
        );
      }
      if (e.response?.statusCode == 401 || e.response?.statusCode == 403) {
        throw ServiceUnavailableException(
          'Your session has expired or is unauthorized. Please sign in again.',
        );
      }
      if (e.type == DioExceptionType.connectionTimeout ||
          e.type == DioExceptionType.receiveTimeout ||
          e.type == DioExceptionType.connectionError) {
        throw ServiceUnavailableException(
          'Network connection error. Please check your internet connection.',
        );
      }
      throw ServiceUnavailableException(
        'Unable to submit pickup request right now. Please try again.',
      );
    } catch (e) {
      if (e is ServiceUnavailableException) rethrow;
      throw ServiceUnavailableException(
        'Unable to submit pickup request right now. Please try again.',
      );
    }
  }

  Future<List<PickupBookingResponse>> fetchPersonalPickups() async {
    final response = await _dio.get<List<dynamic>>('/api/pickups/my');
    return response.data!
        .cast<Map<String, dynamic>>()
        .map(PickupBookingResponse.fromJson)
        .toList();
  }

  Future<List<Map<String, dynamic>>> fetchTransactions() async {
    final response = await _dio.get<List<dynamic>>('/api/transactions/my');
    return response.data!.cast<Map<String, dynamic>>();
  }

  Future<Map<String, dynamic>> fetchRewardsWallet() async {
    final response =
        await _dio.get<Map<String, dynamic>>('/api/revenue-rewards/household/wallet');
    return response.data!;
  }

  Future<Map<String, dynamic>> redeemCoupon({
    required String couponCode,
    required String targetService,
  }) async {
    final response =
        await _dio.post<Map<String, dynamic>>('/api/revenue-rewards/household/coupons/redeem',
            data: {
          'coupon_code': couponCode,
          'target_service': targetService,
        });
    return response.data!;
  }

  Future<void> decideTransaction({
    required String transactionId,
    required String householdId,
    required bool confirm,
  }) async {
    final action = confirm ? 'confirm' : 'dispute';
    await _dio.post<void>(
      '/api/transactions/${Uri.encodeComponent(transactionId)}/$action',
      data: {'household_id': householdId},
    );
  }

  /// Submit E-waste device image for assessment.
  /// Returns assessment result or throws ServiceUnavailableException if endpoint is unmerged.
  Future<EwasteAssessmentResult> assessEwaste(
    EwasteAssessmentRequest request,
  ) async {
    try {
      final formData = FormData.fromMap({
        'household_id': request.householdId,
        if (request.confirmedDevice != null)
          'confirmed_device': request.confirmedDevice,
        'image': MultipartFile.fromBytes(
          request.imageBytes,
          filename: request.imageFileName,
        ),
        if (request.deviceBrand != null && request.deviceBrand!.isNotEmpty)
          'device_brand': request.deviceBrand,
        if (request.deviceModel != null && request.deviceModel!.isNotEmpty)
          'device_model': request.deviceModel,
        if (request.deviceAgeYears != null)
          'device_age_years': request.deviceAgeYears,
        if (request.userReportedIssues != null &&
            request.userReportedIssues!.isNotEmpty)
          'user_reported_issues': request.userReportedIssues,
      });

      final response = await _dio.post<Map<String, dynamic>>(
        '/api/e-waste/assessments',
        data: formData,
        options: Options(receiveTimeout: const Duration(seconds: 190)),
      );

      final data = response.data;
      if (data == null) {
        throw StateError('Empty assessment response from server');
      }
      return EwasteAssessmentResult.fromJson(data);
    } on DioException catch (e) {
      if (e.response?.statusCode == 404 || e.response?.statusCode == 503) {
        throw ServiceUnavailableException(
          'Assessment unavailable. Please try again shortly.',
        );
      }
      rethrow;
    }
  }

  Future<Map<String, List<String>>> fetchEwasteQuestions(String device) async {
    final response = await _dio.get<Map<String, dynamic>>(
      '/api/e-waste/questionnaire/$device',
    );
    final questions = response.data!['questions'] as Map<String, dynamic>;
    return questions.map((key, value) =>
        MapEntry(key, List<String>.from(value as List)));
  }

  Future<Map<String, dynamic>> recommendEwaste(
    String device, int age, Map<String, String> answers,
  ) async {
    final response = await _dio.post<Map<String, dynamic>>(
      '/api/e-waste/recommendations',
      data: {'device': device, 'age': age, 'answers': answers},
    );
    return response.data!;
  }

  Future<List<ScrapPriceItem>> fetchPriceBoard() async {
    final response =
        await _dio.get<Map<String, dynamic>>('/api/prices/published');
    return (response.data!['prices'] as List<dynamic>)
        .cast<Map<String, dynamic>>()
        .map(ScrapPriceItem.fromJson)
        .toList();
  }

  Future<double?> fetchPreviousPrice(ScrapPriceItem current) async {
    final effective = DateTime.tryParse(current.effectiveDate);
    if (effective == null) return null;
    final previousDay =
        DateTime.utc(effective.year, effective.month, effective.day)
            .subtract(const Duration(days: 1));
    final response = await _dio.get<Map<String, dynamic>>(
      '/api/prices/history',
      queryParameters: {
        'material_id': current.materialId,
        'locality_id': current.locality.replaceAll(' ', '_'),
        'quality_grade': current.qualityGrade.replaceAll(' ', '_'),
        'market_stage': 'household_buying',
        'end_date': previousDay.toIso8601String().split('T').first,
        'limit': 1,
      },
    );
    final items = response.data?['items'];
    if (items is! List || items.isEmpty || items.first is! Map) return null;
    final rate = (items.first as Map)['rate_per_kg'];
    return rate is num && rate.isFinite && rate > 0 ? rate.toDouble() : null;
  }
}
