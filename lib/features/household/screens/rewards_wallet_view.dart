import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../services/household_api_service.dart';
import '../../../l10n/app_localizations.dart';

class RewardsWalletView extends StatefulWidget {
  const RewardsWalletView({super.key, required this.apiService});
  final HouseholdApiService apiService;

  @override
  State<RewardsWalletView> createState() => _RewardsWalletViewState();
}

class _RewardsWalletViewState extends State<RewardsWalletView> {
  late Future<Map<String, dynamic>> _future;

  @override
  void initState() {
    super.initState();
    _future = widget.apiService.fetchRewardsWallet();
  }

  void _reload() => setState(() {
        _future = widget.apiService.fetchRewardsWallet();
      });

  Future<void> _redeemCoupon(String code) async {
    final s = AppLocalizations.of(context);
    try {
      await widget.apiService.redeemCoupon(
        couponCode: code,
        targetService: 'future_pickup',
      );
      if (!mounted) return;
      _reload();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('${s.redeemedStatus} — future_pickup')),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(s.errorGeneric)),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = AppLocalizations.of(context);
    final currency = NumberFormat.currency(locale: 'en_IN', symbol: '₹');
    return FutureBuilder<Map<String, dynamic>>(
      future: _future,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError) {
          return Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(s.couldNotLoadRewards),
                const SizedBox(height: 12),
                FilledButton(onPressed: _reload, child: Text(s.retryButton)),
              ],
            ),
          );
        }
        final data = snapshot.data!;
        final wallet = data['wallet'] as Map<String, dynamic>? ?? const {};
        final ledger = (data['ledger'] as List<dynamic>? ?? const [])
            .cast<Map<String, dynamic>>();
        final coupons = (data['coupons'] as List<dynamic>? ?? const [])
            .cast<Map<String, dynamic>>();
        final expiredCoupons =
            (data['expired_coupons'] as List<dynamic>? ?? const [])
                .cast<Map<String, dynamic>>();
        final redeemedCoupons =
            (data['redeemed_coupons'] as List<dynamic>? ?? const [])
                .cast<Map<String, dynamic>>();
        final redemptions =
            (data['redemptions'] as List<dynamic>? ?? const [])
                .cast<Map<String, dynamic>>();
        return RefreshIndicator(
          onRefresh: () async => _reload(),
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              Text(s.householdRewards,
                  style: Theme.of(context).textTheme.headlineSmall),
              const SizedBox(height: 12),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Wrap(
                    spacing: 24,
                    runSpacing: 12,
                    children: [
                      _metric(s.simulatedBalance,
                          currency.format((wallet['balance'] as num?)?.toDouble() ?? 0)),
                      _metric(s.totalEarned,
                          currency.format((wallet['total_earned'] as num?)?.toDouble() ?? 0)),
                      _metric(s.totalRedeemed,
                          currency.format((wallet['total_redeemed'] as num?)?.toDouble() ?? 0)),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(12),
                color: const Color(0xffeef5f0),
                child: Text(data['disclosure'] as String? ??
                    s.rewardCreditDisclosure),
              ),
              const SizedBox(height: 20),
              Text(s.availableCoupons, style: Theme.of(context).textTheme.titleMedium),
              if (coupons.isEmpty)
                Padding(padding: const EdgeInsets.symmetric(vertical: 12), child: Text(s.noCouponsAvailable)),
              for (final coupon in coupons)
                Card(
                  child: ListTile(
                    title: Text(coupon['code'] as String? ?? ''),
                    subtitle: Text(
                      '${coupon['name'] as String? ?? ''}\n'
                      '${s.eligibleFor}: ${(coupon['eligible_services'] as List<dynamic>? ?? const []).join(', ')}\n'
                      '${s.expiresAt}: ${coupon['expires_at']?.toString() ?? ''}',
                    ),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(coupon['discount_type'] == 'percentage'
                            ? '${coupon['discount_value']}%'
                            : currency.format((coupon['discount_value'] as num?)?.toDouble() ?? 0)),
                        const SizedBox(width: 8),
                        FilledButton.tonal(
                          onPressed: () => _redeemCoupon(coupon['code'] as String),
                          child: Text(s.redeem),
                        ),
                      ],
                    ),
                  ),
                ),
              const SizedBox(height: 20),
              Text(s.rewardHistory, style: Theme.of(context).textTheme.titleMedium),
              if (ledger.isEmpty)
                Padding(padding: const EdgeInsets.symmetric(vertical: 12), child: Text(s.noRewardActivity)),
              for (final row in ledger)
                ListTile(
                  leading: const Icon(Icons.card_giftcard_outlined),
                  title: Text(row['description'] as String? ?? s.rewardCredit),
                  trailing: Text(currency.format((row['amount'] as num?)?.toDouble() ?? 0)),
                ),
              const SizedBox(height: 20),
              Text(s.expiredCoupons, style: Theme.of(context).textTheme.titleMedium),
              if (expiredCoupons.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: Text(s.noExpiredCoupons),
                ),
              for (final coupon in expiredCoupons)
                ListTile(
                  leading: const Icon(Icons.event_busy_outlined),
                  title: Text(coupon['code'] as String? ?? ''),
                  subtitle: Text(coupon['name'] as String? ?? ''),
                  trailing: Text(s.adminExpired),
                ),
              for (final coupon in redeemedCoupons)
                ListTile(
                  leading: const Icon(Icons.check_circle_outline),
                  title: Text(coupon['code'] as String? ?? ''),
                  subtitle: Text(coupon['name'] as String? ?? ''),
                  trailing: Text(s.redeemedStatus),
                ),
              const SizedBox(height: 20),
              Text(s.redemptionHistory, style: Theme.of(context).textTheme.titleMedium),
              if (redemptions.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: Text(s.noRedemptionHistory),
                ),
              for (final redemption in redemptions)
                ListTile(
                  leading: const Icon(Icons.confirmation_number_outlined),
                  title: Text(redemption['coupon_code'] as String? ?? ''),
                  subtitle: Text(redemption['target_service'] as String? ?? ''),
                  trailing: Text(redemption['reversed'] == true
                      ? s.reversedStatus
                      : s.redeemedStatus),
                ),
            ],
          ),
        );
      },
    );
  }

  Widget _metric(String label, String value) => SizedBox(
        width: 180,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: const TextStyle(color: Colors.black54)),
            const SizedBox(height: 4),
            Text(value, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
          ],
        ),
      );
}
