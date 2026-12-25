import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import 'admin_api.dart';
import '../../l10n/app_localizations.dart';

class RevenueRewardsView extends StatefulWidget {
  const RevenueRewardsView({
    super.key,
    required this.api,
    required this.rewards,
    this.canManage = false,
  });
  final AdminApi api;
  final bool rewards;
  final bool canManage;

  @override
  State<RevenueRewardsView> createState() => _RevenueRewardsViewState();
}

class _RevenueRewardsViewState extends State<RevenueRewardsView> {
  late Future<Map<String, dynamic>> _future;
  Future<Map<String, dynamic>>? _campaignsFuture;
  Future<Map<String, dynamic>>? _feeConfigFuture;
  Future<Map<String, dynamic>>? _paymentsFuture;
  AppLocalizations get s => AppLocalizations.of(context);

  @override
  void initState() {
    super.initState();
    _refreshData();
  }

  @override
  void didUpdateWidget(covariant RevenueRewardsView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.rewards != widget.rewards || oldWidget.api != widget.api) {
      _refreshData();
    }
  }

  void _refreshData() {
    _campaignsFuture = null;
    _feeConfigFuture = null;
    _paymentsFuture = null;
    _future = widget.rewards
        ? widget.api.readRevenue('admin/rewards')
        : widget.api.readRevenue('admin/revenue');
  }

  void _reload() => setState(_refreshData);

  Future<void> _verifyBookingPayment(Map<String, dynamic> row) async {
    final demo = row['fee_collection_mode'] == 'demo';
    final reference = TextEditingController();
    final accepted = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(demo ? 'Verify demo booking' : 'Verify received booking fee'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          Text('Amount: ₹${((row['accepted_fee_paise'] as int) / 100).toStringAsFixed(2)}'),
          Text(demo ? 'No money is transferred or counted as genuine revenue.'
              : 'Confirm only after checking the exact amount in the receiving bank account.'),
          if (!demo) TextField(controller: reference,
            decoration: const InputDecoration(labelText: 'Bank transaction reference')),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Verify')),
        ],
      ),
    );
    final ref = reference.text.trim();
    reference.dispose();
    if (accepted != true || !mounted) return;
    if (!demo && ref.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Bank reference required.')));
      return;
    }
    try {
      await widget.api.postRevenue('admin/booking-payments/${row['request_id']}/verify', {
        'amount_paise': row['accepted_fee_paise'], 'reference': ref,
      });
      if (mounted) _reload();
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not verify this booking payment.')));
    }
  }

  Future<void> _showFeeDialog() async {
    final fee = TextEditingController();
    final society = TextEditingController();
    final reason = TextEditingController();
    final saved = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(s.updatePlatformFee),
        scrollable: true,
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: fee,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: InputDecoration(labelText: s.hhHousehold, prefixText: '₹ '),
            ),
            TextField(
              controller: society,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: InputDecoration(labelText: s.societyBooking, prefixText: '₹ '),
            ),
            TextField(
              controller: reason,
              decoration: InputDecoration(labelText: s.changeReason),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: Text(s.cancel)),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: Text(s.save)),
        ],
      ),
    );
    if (saved != true) return;
    final amount = double.tryParse(fee.text.trim());
    final groupAmount = double.tryParse(society.text.trim());
    if (amount == null || !amount.isFinite || amount < 0 ||
        groupAmount == null || !groupAmount.isFinite || groupAmount < 0 ||
        reason.text.trim().length < 3) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(s.enterValidFee)),
      );
      return;
    }
    try {
      await widget.api.postRevenue('admin/fee-config',
          {'fee_amount': amount, 'society_fee_amount': groupAmount,
           'reason': reason.text.trim()});
      if (!mounted) return;
      _reload();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(s.platformFeeUpdated)),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(s.couldNotUpdateFee)),
      );
    }
  }

  Future<void> _showPaymentDialog() async {
    final trader = TextEditingController();
    final amount = TextEditingController();
    final reference = TextEditingController();
    final notes = TextEditingController();
    final paymentDate = TextEditingController(
      text: DateTime.now().toLocal().toIso8601String().split('T').first,
    );
    DateTime selectedPaymentDate = DateTime.now();
    final saved = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(s.recordManualPayment),
        content: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            TextField(controller: trader, decoration: InputDecoration(labelText: s.traderId)),
            TextField(
              controller: amount,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: InputDecoration(labelText: s.amountInr, prefixText: '₹ '),
            ),
            TextField(controller: reference, decoration: InputDecoration(labelText: s.paymentReference)),
            TextField(controller: notes, decoration: InputDecoration(labelText: s.notesOptional)),
            TextField(
              controller: paymentDate,
              readOnly: true,
              decoration: InputDecoration(labelText: s.paymentDate),
              onTap: () async {
                final picked = await showDatePicker(
                  context: context,
                  initialDate: selectedPaymentDate,
                  firstDate: DateTime(2000),
                  lastDate: DateTime.now(),
                );
                if (picked != null) {
                  selectedPaymentDate = picked;
                  paymentDate.text = picked.toIso8601String().split('T').first;
                }
              },
            ),
          ]),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: Text(s.cancel)),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: Text(s.record)),
        ],
      ),
    );
    if (saved != true) return;
    final value = double.tryParse(amount.text.trim());
    if (trader.text.trim().isEmpty || value == null || value <= 0 || reference.text.trim().isEmpty) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(s.paymentRequiredFields)),
      );
      return;
    }
    if (selectedPaymentDate.isAfter(DateTime.now().add(const Duration(days: 1)))) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(s.paymentDateFuture)),
      );
      return;
    }
    try {
      await widget.api.postRevenue('admin/payments', {
        'trader_id': trader.text.trim(),
        'amount': value,
        'payment_reference': reference.text.trim(),
        'payment_date':
            selectedPaymentDate.toUtc().toIso8601String(),
        if (notes.text.trim().isNotEmpty) 'notes': notes.text.trim(),
      });
      if (!mounted) return;
      _reload();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(s.manualPaymentRecorded)),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(s.couldNotRecordPayment)),
      );
    }
  }

  Future<void> _toggleCoupon(String couponId, bool active) async {
    try {
      await widget.api.postRevenue('admin/coupons/$couponId/status', {'active': !active});
      if (!mounted) return;
      _reload();
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(s.couldNotChangeCoupon)),
      );
    }
  }

  Future<void> _toggleCampaign(String campaignId, bool active) async {
    try {
      await widget.api.postRevenue(
        'admin/campaigns/$campaignId/status',
        {'active': !active},
      );
      if (!mounted) return;
      _reload();
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(s.couldNotChangeCampaign)),
      );
    }
  }

  Future<void> _reversePayment(String paymentId) async {
    final reason = TextEditingController();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(s.reversePayment),
        content: TextField(
          controller: reason,
          decoration: InputDecoration(labelText: s.reversalReason),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: Text(s.cancel)),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: Text(s.reverse)),
        ],
      ),
    );
    if (confirmed != true || reason.text.trim().length < 3) return;
    try {
      await widget.api.postRevenue('admin/payments/$paymentId/reverse',
          {'reason': reason.text.trim()});
      if (!mounted) return;
      _reload();
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(s.couldNotReversePayment)),
      );
    }
  }

  Future<void> editCampaign(Map<String, dynamic> campaign) async {
    final name = TextEditingController(text: campaign['name'] as String? ?? '');
    final description =
        TextEditingController(text: campaign['description'] as String? ?? '');
    final reward = TextEditingController(
      text: ((campaign['reward_amount'] as num?)?.toDouble() ?? 0).toString(),
    );
    final saved = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(s.editRewardCampaign),
        content: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            TextField(controller: name, decoration: InputDecoration(labelText: s.campaignName)),
            TextField(controller: description, decoration: InputDecoration(labelText: s.description)),
            TextField(
              controller: reward,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: InputDecoration(labelText: s.rewardAmount, prefixText: '₹ '),
            ),
          ]),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: Text(s.cancel)),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: Text(s.save)),
        ],
      ),
    );
    if (saved != true) return;
    final amount = double.tryParse(reward.text.trim());
    if (name.text.trim().isEmpty ||
        description.text.trim().isEmpty ||
        amount == null ||
        amount < 0) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(s.enterValidCampaign)),
      );
      return;
    }
    try {
      await widget.api.postRevenue(
        'admin/campaigns/${campaign['campaign_id']}',
        {
          'campaign_key': campaign['campaign_key'],
          'name': name.text.trim(),
          'description': description.text.trim(),
          'campaign_type': campaign['campaign_type'] ?? 'credit',
          'reward_amount': amount,
          'active': campaign['active'] == true,
          'eligible_activities':
              (campaign['eligible_activities'] as List<dynamic>? ?? const []).cast<String>(),
          'issuance_limit': campaign['issuance_limit'],
          'per_user_limit': campaign['per_user_limit'] ?? 1,
          'starts_at':
              campaign['starts_at']?.toString() ??
              DateTime.now().toUtc().toIso8601String(),
          'expires_at': campaign['expires_at']?.toString(),
        },
      );
      if (!mounted) return;
      _reload();
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(s.couldNotUpdateCampaign)),
      );
    }
  }

  Future<void> _showCampaignDialog() async {
    final key = TextEditingController();
    final name = TextEditingController();
    final description = TextEditingController();
    final reward = TextEditingController();
    final saved = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(s.createRewardCampaign),
        content: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            TextField(controller: key, decoration: InputDecoration(labelText: s.campaignKey)),
            TextField(controller: name, decoration: InputDecoration(labelText: s.campaignName)),
            TextField(controller: description, decoration: InputDecoration(labelText: s.description)),
            TextField(
              controller: reward,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: InputDecoration(labelText: s.rewardAmount, prefixText: '₹ '),
            ),
          ]),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: Text(s.cancel)),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: Text(s.create)),
        ],
      ),
    );
    if (saved != true) return;
    final amount = double.tryParse(reward.text.trim());
    if (!RegExp(r'^[a-z0-9_]+$').hasMatch(key.text.trim()) ||
        name.text.trim().isEmpty ||
        description.text.trim().isEmpty ||
        amount == null ||
        amount < 0) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(s.enterValidCampaign)),
      );
      return;
    }

    if (key.text.trim() == 'ewaste_champion') {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(s.ewasteActivationEvidence)),
      );
      return;
    }
    try {
      await widget.api.postRevenue('admin/campaigns', {
        'campaign_key': key.text.trim(),
        'name': name.text.trim(),
        'description': description.text.trim(),
        'campaign_type': 'credit',
        'reward_amount': amount,
        'active': true,
        'eligible_activities': ['confirmed_collection'],
        'per_user_limit': 1,
        'starts_at': DateTime.now().toUtc().toIso8601String(),
      });
      if (!mounted) return;
      _reload();
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(s.couldNotCreateCampaign)),
      );
    }
  }

  Future<void> editCoupon(Map<String, dynamic> coupon) async {
    final name = TextEditingController(text: coupon['name'] as String? ?? '');
    final discount = TextEditingController(
      text: ((coupon['discount_value'] as num?)?.toDouble() ?? 0).toString(),
    );
    final totalLimit = TextEditingController(
      text: coupon['total_usage_limit']?.toString() ?? '',
    );
    final perUserLimit = TextEditingController(
      text: (coupon['per_user_limit'] ?? 1).toString(),
    );
    final service = TextEditingController(
      text: ((coupon['eligible_services'] as List<dynamic>? ?? const []).firstOrNull?.toString() ??
          'future_pickup'),
    );
    var discountType = coupon['discount_type'] as String? ?? 'percentage';
    var startDate = DateTime.tryParse(coupon['starts_at']?.toString() ?? '') ?? DateTime.now();
    var expiryDate =
        DateTime.tryParse(coupon['expires_at']?.toString() ?? '') ??
            DateTime.now().add(const Duration(days: 30));
    final saved = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(s.editCoupon),
        content: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            TextField(controller: name, decoration: InputDecoration(labelText: s.couponName)),
            DropdownButtonFormField<String>(
              initialValue: discountType,
              decoration: InputDecoration(labelText: s.discountType),
              items: [
                DropdownMenuItem(value: 'percentage', child: Text(s.percentage)),
                DropdownMenuItem(value: 'fixed', child: Text(s.fixedPromotionalValue)),
              ],
              onChanged: (value) {
                if (value != null) discountType = value;
              },
            ),
            TextField(
              controller: discount,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: InputDecoration(labelText: s.discountValue),
            ),
            TextField(controller: totalLimit, keyboardType: TextInputType.number,
                decoration: InputDecoration(labelText: s.totalUsageLimit)),
            TextField(controller: perUserLimit, keyboardType: TextInputType.number,
                decoration: InputDecoration(labelText: s.perUserLimit)),
            TextField(controller: service,
                decoration: InputDecoration(labelText: s.eligibleScrapWiseService)),
            TextButton.icon(
              onPressed: () async {
                final picked = await showDatePicker(
                  context: context,
                  initialDate: expiryDate,
                  firstDate: DateTime.now(),
                  lastDate: DateTime.now().add(const Duration(days: 3650)),
                );
                if (picked != null) expiryDate = picked;
              },
              icon: const Icon(Icons.calendar_month_outlined),
              label: Text(s.chooseExpiryDate),
            ),
          ]),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: Text(s.cancel)),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: Text(s.save)),
        ],
      ),
    );
    if (saved != true) return;
    final value = double.tryParse(discount.text.trim());
    final total = int.tryParse(totalLimit.text.trim());
    final perUser = int.tryParse(perUserLimit.text.trim());
    if (name.text.trim().isEmpty ||
        value == null ||
        value <= 0 ||
        (discountType == 'percentage' && value > 100) ||
        perUser == null ||
        perUser < 1 ||
        service.text.trim().isEmpty ||
        expiryDate.isBefore(startDate)) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(s.enterValidCoupon)),
      );
      return;
    }
    try {
      await widget.api.postRevenue('admin/coupons/${coupon['coupon_id']}', {
        'name': name.text.trim(),
        'description': coupon['description'] ?? '',
        'discount_type': discountType,
        'discount_value': value,
        'active': coupon['active'] == true,
        'starts_at': startDate.toUtc().toIso8601String(),
        'expires_at': expiryDate.toUtc().toIso8601String(),
        if (total != null) 'total_usage_limit': total,
        'per_user_limit': perUser,
        'eligible_services': [service.text.trim()],
      });
      if (!mounted) return;
      _reload();
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(s.couldNotUpdateCoupon)),
      );
    }
  }

  Future<void> _showCouponDialog() async {
    final code = TextEditingController();
    final name = TextEditingController();
    final discount = TextEditingController();
    final totalLimit = TextEditingController();
    final perUserLimit = TextEditingController(text: '1');
    var discountType = 'percentage';
    var startDate = DateTime.now();
    var expiryDate = DateTime.now().add(const Duration(days: 30));
    final service = TextEditingController(text: 'future_pickup');
    final saved = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(s.createCoupon),
        content: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            TextField(controller: code, decoration: InputDecoration(labelText: s.couponCode)),
            TextField(controller: name, decoration: InputDecoration(labelText: s.couponName)),
            DropdownButtonFormField<String>(
              initialValue: discountType,
              decoration: InputDecoration(labelText: s.discountType),
              items: [
                DropdownMenuItem(value: 'percentage', child: Text(s.percentage)),
                DropdownMenuItem(value: 'fixed', child: Text(s.fixedPromotionalValue)),
              ],
              onChanged: (value) {
                if (value != null) discountType = value;
              },
            ),
            TextField(
              controller: discount,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: InputDecoration(labelText: s.discountValue),
            ),
            TextField(controller: totalLimit, keyboardType: TextInputType.number,
                decoration: InputDecoration(labelText: s.totalUsageLimit)),
            TextField(controller: perUserLimit, keyboardType: TextInputType.number,
                decoration: InputDecoration(labelText: s.perUserLimit)),
            TextField(controller: service,
                decoration: InputDecoration(labelText: s.eligibleScrapWiseService)),
            TextButton.icon(
              onPressed: () async {
                final picked = await showDatePicker(
                  context: context,
                  initialDate: expiryDate,
                  firstDate: DateTime.now(),
                  lastDate: DateTime.now().add(const Duration(days: 3650)),
                );
                if (picked != null) expiryDate = picked;
              },
              icon: const Icon(Icons.calendar_month_outlined),
              label: Text(s.chooseExpiryDate),
            ),
          ]),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: Text(s.cancel)),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: Text(s.create)),
        ],
      ),
    );
    if (saved != true) return;
    final value = double.tryParse(discount.text.trim());
    final total = int.tryParse(totalLimit.text.trim());
    final perUser = int.tryParse(perUserLimit.text.trim());
    if (code.text.trim().length < 3 || name.text.trim().isEmpty ||
        value == null || value <= 0 ||
        (discountType == 'percentage' && value > 100) ||
        perUser == null || perUser < 1 ||
        service.text.trim().isEmpty ||
        expiryDate.isBefore(startDate)) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(s.enterValidCoupon)),
      );
      return;
    }
    try {
      await widget.api.postRevenue('admin/coupons', {
        'code': code.text.trim(),
        'name': name.text.trim(),
        'discount_type': discountType,
        'discount_value': value,
        'active': true,
        'starts_at': startDate.toUtc().toIso8601String(),
        'expires_at': expiryDate.toUtc().toIso8601String(),
        if (total != null) 'total_usage_limit': total,
        'per_user_limit': perUser,
        'eligible_services': [service.text.trim()],
      });
      if (!mounted) return;
      _reload();
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(s.couldNotCreateCoupon)),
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
          return Center(child: Text(widget.rewards
              ? s.couldNotLoadRewards
              : s.couldNotLoadRevenue));
        }
        final data = snapshot.data!;
        if (widget.rewards) {
          final issued = (data['issued_rewards'] as List<dynamic>? ?? const [])
              .cast<Map<String, dynamic>>();
          final redemptions = (data['redemptions'] as List<dynamic>? ?? const [])
              .cast<Map<String, dynamic>>();
          final coupons = (data['coupons'] as List<dynamic>? ?? const [])
              .cast<Map<String, dynamic>>();
          return ListView(
            padding: const EdgeInsets.all(20),
            children: [
              Row(
                children: [
                  Expanded(child: Text(s.rewardsManagement,
                      style: Theme.of(context).textTheme.headlineSmall)),
                  FilledButton.icon(
                    onPressed: widget.canManage ? _showCampaignDialog : null,
                    icon: const Icon(Icons.add),
                    label: Text(s.campaign),
                  ),
                  const SizedBox(width: 8),
                  FilledButton.icon(
                    onPressed: widget.canManage ? _showCouponDialog : null,
                    icon: const Icon(Icons.confirmation_number_outlined),
                    label: Text(s.coupon),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Text(s.campaigns, style: Theme.of(context).textTheme.titleMedium),
              FutureBuilder<Map<String, dynamic>>(
                future: _campaignsFuture ??= widget.api.readRevenue('admin/campaigns'),
                builder: (context, campaignSnapshot) {
                  if (campaignSnapshot.connectionState == ConnectionState.waiting) {
                    return const LinearProgressIndicator();
                  }
                  if (campaignSnapshot.hasError) {
                    return Text(s.couldLoadCampaigns);
                  }
                  final campaigns =
                      (campaignSnapshot.data!['campaigns'] as List<dynamic>? ?? const [])
                          .cast<Map<String, dynamic>>();
                  if (campaigns.isEmpty) return Text(s.noCampaigns);
                  return Column(
                    children: [
                      for (final campaign in campaigns)
                        ListTile(
                          leading: Icon(campaign['active'] == true
                              ? Icons.check_circle_outline
                              : Icons.cancel_outlined),
                          title: Text(campaign['name'] as String? ?? ''),
                          subtitle: Text(campaign['description'] as String? ?? ''),
                          trailing: campaign['campaign_key'] == 'ewaste_champion'
                              ? Text(s.inactiveUntilVerified)
                              : Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                  FilledButton.tonal(
                                    onPressed: widget.canManage
                                        ? () => editCampaign(campaign)
                                        : null,
                                    child: Text(s.edit),
                                  ),
                                  const SizedBox(width: 8),
                                  FilledButton.tonal(
                                    onPressed: widget.canManage
                                        ? () => _toggleCampaign(
                                            campaign['campaign_id'] as String,
                                            campaign['active'] == true,
                                          )
                                        : null,
                                    child: Text(
                                      campaign['active'] == true ? s.deactivate : s.activate,
                                    ),
                                  ),
                                  ],
                                ),
                        ),
                    ],
                  );
                },
              ),
              const SizedBox(height: 16),
              Text(s.availableCoupons, style: Theme.of(context).textTheme.titleMedium),
              if (coupons.isEmpty) Text(s.noCouponsAvailable),
              for (final coupon in coupons)
                ListTile(
                  leading: const Icon(Icons.confirmation_number_outlined),
                  title: Text(coupon['code'] as String? ?? ''),
                  subtitle: Text(coupon['name'] as String? ?? ''),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      FilledButton.tonal(
                        onPressed: widget.canManage ? () => editCoupon(coupon) : null,
                        child: Text(s.edit),
                      ),
                      const SizedBox(width: 8),
                      FilledButton.tonal(
                        onPressed: widget.canManage
                            ? () => _toggleCoupon(
                                coupon['coupon_id'] as String,
                                coupon['active'] == true,
                              )
                            : null,
                        child: Text(coupon['active'] == true ? s.deactivate : s.activate),
                      ),
                    ],
                  ),
                ),
              const SizedBox(height: 16),
              Text(s.rewardHistory, style: Theme.of(context).textTheme.titleMedium),
              if (issued.isEmpty) Text(s.noRewardsIssued),
              for (final row in issued)
                ListTile(
                  leading: const Icon(Icons.card_giftcard_outlined),
                  title: Text(row['description'] as String? ?? 'Reward'),
                  subtitle: Text(row['household_id'] as String? ?? ''),
                  trailing: Text(currency.format((row['amount'] as num?)?.toDouble() ?? 0)),
                ),
              const SizedBox(height: 16),
              Text(s.couponRedemptionHistory,
    style: Theme.of(context).textTheme.titleMedium),
              if (redemptions.isEmpty) Text(s.noCouponRedemptions),
              for (final row in redemptions)
                ListTile(
                  leading: const Icon(Icons.confirmation_number_outlined),
                  title: Text(row['coupon_code'] as String? ?? ''),
                  subtitle: Text(row['target_service'] as String? ?? ''),
                  trailing: Text(row['reversed'] == true
                      ? s.reversedStatus
                      : s.redeemedStatus),
                ),
            ],
          );
        }
        final byType = data['assessed_by_booking_type'] as Map<String, dynamic>? ?? const {};
        final outstanding = (data['outstanding_trader_balances'] as List<dynamic>? ?? const [])
            .cast<Map<String, dynamic>>();
        return ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Text(s.revenueManagement, style: Theme.of(context).textTheme.headlineSmall),
            const SizedBox(height: 8),
            const Text("New separate booking fees are paid directly to ScrapWise. Previous deduction-based pickups retain their original settlement."),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                FilledButton.tonalIcon(
                  onPressed: widget.canManage ? _showFeeDialog : null,
                  icon: const Icon(Icons.tune),
                  label: Text(s.platformFees),
                ),
                FilledButton.icon(
                  onPressed: widget.canManage ? _showPaymentDialog : null,
                  icon: const Icon(Icons.payments_outlined),
                  label: Text(s.recordManualPayment),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Wrap(spacing: 12, runSpacing: 12, children: [
              _metric(context, s.assessedRevenue,
                  currency.format((data['assessed_revenue'] as num?)?.toDouble() ?? 0)),
              _metric(context, s.hhHousehold, currency.format(byType['household'] ?? 0)),
              _metric(context, s.societyBooking, currency.format(byType['society'] ?? 0)),
              if ((data['legacy_assessed'] as num? ?? 0) > 0)
                _metric(context, s.legacyTraderFee, currency.format(data['legacy_assessed'])),
              _metric(context, s.genuinelyPaid,
                  currency.format((data['paid_revenue'] as num?)?.toDouble() ?? 0)),
              _metric(context, s.outstandingBalance,
                  currency.format((data['pending_revenue'] as num?)?.toDouble() ?? 0)),
              _metric(context, s.completedPickups,
                  '${data['total_completed_pickups'] ?? 0}'),
              _metric(context, s.feeAssessments,
                  '${data['fee_assessment_count'] ?? 0}'),
              _metric(context, s.paymentRecords,
                  '${data['payment_record_count'] ?? 0}'),
            ]),
            const SizedBox(height: 20),
            Text('Booking fee payments', style: Theme.of(context).textTheme.titleMedium),
            Text('Direct booking revenue: ${currency.format(data['direct_booking_paid'] ?? 0)}'),
            if ((data['demo_booking_verified'] as num? ?? 0) > 0)
              Text('Verified demo fees (not genuine revenue): ${currency.format(data['demo_booking_verified'])}'),
            for (final row in (data['booking_payment_queue'] as List? ?? const []).whereType<Map<String, dynamic>>())
              ListTile(
                title: Text(row['request_id'].toString()),
                subtitle: Text("${row['fee_collection_mode'] == 'demo' ? 'DEMO · ' : ''}${currency.format((row['accepted_fee_paise'] as int) / 100)} · Awaiting verification"),
                trailing: FilledButton.tonal(
                  onPressed: widget.canManage ? () => _verifyBookingPayment(row) : null,
                  child: Text(row['fee_collection_mode'] == 'demo' ? 'Verify demo' : 'Verify payment'),
                ),
              ),
            const SizedBox(height: 20),
            Text(s.feeConfiguration, style: Theme.of(context).textTheme.titleMedium),
            FutureBuilder<Map<String, dynamic>>(
              future: _feeConfigFuture ??= widget.api.readRevenue('admin/fee-config'),
              builder: (context, feeSnapshot) {
                if (feeSnapshot.connectionState == ConnectionState.waiting) {
                  return const LinearProgressIndicator();
                }
                if (feeSnapshot.hasError) return Text(s.couldLoadFeeConfiguration);
                final current = feeSnapshot.data!['current'] as Map<String, dynamic>? ?? const {};
                final history =
                    (feeSnapshot.data!['history'] as List<dynamic>? ?? const [])
                        .cast<Map<String, dynamic>>();
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('${s.hhHousehold} · ${currency.format(current['fee_amount'] ?? 0)}'),
                    Text('${s.societyBooking} · ${currency.format(current['society_fee_amount'] ?? 0)}'),
                    for (final row in history)
                      ListTile(
                        dense: true,
                        title: Text('${s.feeConfiguration} #${row['config_version']}'),
                        subtitle: Text([
                          row['change_reason'] as String? ?? '',
                          if (row['fee_payer'] == 'household') ...[
                            '${s.hhHousehold} · ${currency.format(row['fee_amount'])}',
                            '${s.societyBooking} · ${currency.format(row['society_fee_amount'])}',
                          ] else
                            '${s.legacyTraderFee} · ${currency.format(row['fee_amount'])}',
                        ].join('\n')),
                      ),
                  ],
                );
              },
            ),
            const SizedBox(height: 20),
            Text(s.manualPaymentHistory, style: Theme.of(context).textTheme.titleMedium),
            FutureBuilder<Map<String, dynamic>>(
              future: _paymentsFuture ??= widget.api.readRevenue('admin/payments'),
              builder: (context, paymentSnapshot) {
                if (paymentSnapshot.connectionState == ConnectionState.waiting) {
                  return const LinearProgressIndicator();
                }
                if (paymentSnapshot.hasError) return Text(s.couldNotLoadPayments);
                final payments =
                    (paymentSnapshot.data!['items'] as List<dynamic>? ?? const [])
                        .cast<Map<String, dynamic>>();
                if (payments.isEmpty) return Text(s.noPaymentRecords);
                return Column(
                  children: [
                    for (final payment in payments)
                      ListTile(
                        leading: const Icon(Icons.payments_outlined),
                        title: Text(payment['payment_reference'] as String? ?? ''),
                        subtitle: Text(payment['reversed'] == true
                            ? s.reversedStatus
                            : s.recordedPayment),
                        trailing: payment['reversed'] == true
                            ? Text(currency.format((payment['amount'] as num?)?.toDouble() ?? 0))
                            : Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(currency.format((payment['amount'] as num?)?.toDouble() ?? 0)),
                                  const SizedBox(width: 8),
                                  TextButton(
                                    onPressed: widget.canManage
                                        ? () => _reversePayment(
                                            payment['payment_id'] as String,
                                          )
                                        : null,
                                    child: Text(s.reverse),
                                  ),
                                ],
                              ),
                      ),
                  ],
                );
              },
            ),
            const SizedBox(height: 20),
            Text(s.monthlyAssessedRevenue, style: Theme.of(context).textTheme.titleMedium),
            for (final entry
                in (data['monthly_assessed'] as Map<String, dynamic>? ?? const {}).entries)
              ListTile(
                dense: true,
                title: Text(entry.key),
                trailing: Text(currency.format((entry.value as num?)?.toDouble() ?? 0)),
              ),
            if ((data['monthly_assessed'] as Map<String, dynamic>? ?? const {}).isEmpty)
              Text(s.noMonthlyAnalytics),
            const SizedBox(height: 12),
            Text(s.monthlyCollectedRevenue, style: Theme.of(context).textTheme.titleMedium),
            for (final entry
                in (data['monthly_collected'] as Map<String, dynamic>? ?? const {}).entries)
              ListTile(
                dense: true,
                title: Text(entry.key),
                trailing: Text(currency.format((entry.value as num?)?.toDouble() ?? 0)),
              ),
            if ((data['monthly_collected'] as Map<String, dynamic>? ?? const {}).isEmpty)
              Text(s.noMonthlyAnalytics),
            const SizedBox(height: 20),
            Text(s.settlementDue, style: Theme.of(context).textTheme.titleMedium),
            if (outstanding.isEmpty) Text(s.noOutstandingBalances),
            for (final row in outstanding)
              ListTile(
                leading: const Icon(Icons.storefront_outlined),
                title: Text(row['trader_name'] as String? ?? row['trader_id'] as String? ?? ''),
                subtitle: Text(row['trader_id'] as String? ?? ''),
                trailing: Text(currency.format((row['balance'] as num?)?.toDouble() ?? 0)),
              ),
          ],
        );
      },
    );
  }

  Widget _metric(BuildContext context, String label, String value) => Card(
        child: SizedBox(
          width: 180,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: const TextStyle(color: Colors.black54)),
                const SizedBox(height: 6),
                Text(value, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
              ],
            ),
          ),
        ),
      );
}
