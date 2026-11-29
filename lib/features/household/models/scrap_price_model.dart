import 'scrap_material.dart';

/// Represents an indicative market scrap price benchmark.
class ScrapPriceItem {
  const ScrapPriceItem({
    required this.materialId,
    required this.materialName,
    required this.indicativeRatePerKg,
    required this.locality,
    required this.priceSource,
    required this.lastUpdated,
    this.qualityGrade = '',
    this.effectiveDate = '',
    this.marketStage = '',
    this.stale = false,
  });

  final String materialId;
  final String materialName;
  final double indicativeRatePerKg;
  final String locality;
  final String priceSource;
  final DateTime lastUpdated;
  final String qualityGrade;
  final String effectiveDate;
  final String marketStage;
  final bool stale;

  factory ScrapPriceItem.fromJson(Map<String, dynamic> json) {
    final material = json['material_id'] as String;
    return ScrapPriceItem(
      materialId: material,
      materialName: ScrapMaterial.standardMaterials
              .where((entry) => entry.id.toLowerCase() == material)
              .firstOrNull
              ?.name ??
          material.replaceAll('_', ' '),
      indicativeRatePerKg: (json['rate_per_kg'] as num).toDouble(),
      locality: (json['locality_id'] as String).replaceAll('_', ' '),
      priceSource: json['source_name'] as String,
      lastUpdated: DateTime.parse(json['published_at'] as String),
      qualityGrade: (json['quality_grade'] as String).replaceAll('_', ' '),
      effectiveDate: json['effective_date'] as String,
      marketStage: json['market_stage'] as String,
      stale: json['stale'] == true,
    );
  }
}
