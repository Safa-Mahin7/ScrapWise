import 'package:flutter/material.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../models/scrap_price_model.dart';
import '../../models/scrap_material.dart';
import '../../household_strings.dart';
import '../../services/household_api_service.dart';

/// Modal sheet or embedded view for the Local Scrap Price Board.
/// Respects strict rule: Never hardcode fabricated live rates.
class ScrapPriceBoardSheet extends StatefulWidget {
  const ScrapPriceBoardSheet({
    super.key,
    this.apiService,
  });

  final HouseholdApiService? apiService;

  static Future<void> show(BuildContext context,
      {HouseholdApiService? apiService}) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) => ScrapPriceBoardSheet(apiService: apiService),
    );
  }

  @override
  State<ScrapPriceBoardSheet> createState() => _ScrapPriceBoardSheetState();
}

class _ScrapPriceBoardSheetState extends State<ScrapPriceBoardSheet> {
  late final HouseholdApiService _apiService;
  late Future<List<ScrapPriceItem>> _prices = _apiService.fetchPriceBoard();

  @override
  void initState() {
    super.initState();
    _apiService = widget.apiService ?? HouseholdApiService();
  }

  @override
  Widget build(BuildContext context) {
    final s = householdStrings(context);
    return SafeArea(
      child: SizedBox(
        height: MediaQuery.sizeOf(context).height * 0.72,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.price_change_outlined,
                    color: AppColors.primary),
                title: Text(s.hhPrices, style: AppTextStyles.titleLarge),
                subtitle: Text(s.hhPricesHelp),
                trailing: IconButton(
                  tooltip: s.hhRefresh,
                  onPressed: () => setState(
                    () => _prices = _apiService.fetchPriceBoard(),
                  ),
                  icon: const Icon(Icons.refresh),
                ),
              ),
              Text(s.priceIndicative, style: AppTextStyles.bodySmall),
              const SizedBox(height: 12),
              Expanded(
                child: FutureBuilder(
                  future: _prices,
                  builder: (context, snapshot) {
                    if (snapshot.connectionState != ConnectionState.done) {
                      return const Center(child: CircularProgressIndicator());
                    }
                    final prices = snapshot.data;
                    if (prices == null) {
                      return Center(child: Text(s.adminFailure));
                    }
                    if (prices.isEmpty) {
                      return Center(child: Text(s.priceEmpty));
                    }
                    final grouped =
                        <ScrapMaterialCategory, List<ScrapPriceItem>>{};
                    final legacy = <ScrapPriceItem>[];
                    for (final price in prices) {
                      final category = ScrapMaterial.standardMaterials
                          .where((item) =>
                              item.id.toLowerCase() == price.materialId)
                          .firstOrNull
                          ?.category;
                      if (category != null) {
                        grouped.putIfAbsent(category, () => []).add(price);
                      } else {
                        legacy.add(price);
                      }
                    }
                    final entries = <Object>[];
                    for (final category in ScrapMaterialCategory.values) {
                      if (grouped[category]
                          case final List<ScrapPriceItem> items) {
                        entries.add(category);
                        entries.addAll(items);
                      }
                    }
                    entries.addAll(legacy);
                    return ListView.separated(
                      itemCount: entries.length,
                      separatorBuilder: (_, __) => const Divider(),
                      itemBuilder: (context, index) {
                        final entry = entries[index];
                        if (entry is ScrapMaterialCategory) {
                          return Padding(
                            padding: const EdgeInsets.only(top: 12),
                            child: Text(bookingCategoryLabel(s, entry),
                                style: AppTextStyles.titleMedium),
                          );
                        }
                        final price = entry as ScrapPriceItem;
                        final published = price.lastUpdated
                            .toUtc()
                            .add(const Duration(hours: 5, minutes: 30));
                        final dateFormat = MaterialLocalizations.of(context);
                        final publishedAt =
                            "${dateFormat.formatCompactDate(published)} "
                            "${dateFormat.formatTimeOfDay(TimeOfDay.fromDateTime(published))} IST";
                        final stage = switch (price.marketStage) {
                          'trader_buying' => s.priceTraderBuying,
                          'trader_selling' => s.priceTraderSelling,
                          _ => s.priceHouseholdBuying,
                        };
                        return ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: Icon(ScrapMaterial.standardMaterials
                                  .where((item) =>
                                      item.id.toLowerCase() == price.materialId)
                                  .firstOrNull
                                  ?.icon ??
                              Icons.category_outlined),
                          title: Text(price.materialName),
                          subtitle: Text([
                            stage,
                            price.qualityGrade,
                            price.locality,
                            price.priceSource,
                            price.effectiveDate,
                            s.platformVerified,
                            s.pricePublishedAt(publishedAt),
                            if (price.stale) s.priceStale,
                          ].join(' · ')),
                          trailing: Text(
                            s.pricePerKg(
                                price.indicativeRatePerKg.toStringAsFixed(2)),
                            style: AppTextStyles.titleMedium,
                          ),
                        );
                      },
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
