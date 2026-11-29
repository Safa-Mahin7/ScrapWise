import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../household_strings.dart';
import '../../models/pickup_booking_model.dart';
import '../../models/scrap_material.dart';
import '../../models/scrap_price_model.dart';
import 'household_illustration.dart';
import 'my_pickups_tab.dart';

class HomeTab extends StatelessWidget {
  const HomeTab({
    super.key,
    required this.firstName,
    required this.onCollection,
    required this.onEWaste,
    required this.onPrices,
    required this.onGuide,
    required this.onActivity,
    required this.pickups,
    required this.transactions,
    required this.prices,
    required this.priceChanges,
    required this.onOpenPickup,
  });

  final String firstName;
  final VoidCallback onCollection, onEWaste, onPrices, onGuide, onActivity;
  final Future<List<PickupBookingResponse>> pickups;
  final Future<List<Map<String, dynamic>>> transactions;
  final Future<List<ScrapPriceItem>> prices;
  final Future<Map<String, double>> priceChanges;
  static const previewMaterialIds = ['newspaper', 'cardboard', 'glass'];
  final ValueChanged<PickupBookingResponse> onOpenPickup;

  static const _forest = Color(0xff173d2f);
  static const _sage = Color(0xffe5f0e5);
  static const _blue = Color(0xffe8f1f8);
  static const _amber = Color(0xfffbf1df);
  static const _lavender = Color(0xfff1ebf8);

  @override
  Widget build(BuildContext context) => FutureBuilder(
        future: pickups,
        builder: (context, pickupData) => FutureBuilder(
          future: transactions,
          builder: (context, transactionData) => FutureBuilder(
            future: prices,
            builder: (context, priceData) => _page(
              context,
              pickupData,
              transactionData,
              priceData,
            ),
          ),
        ),
      );

  Widget _page(
    BuildContext context,
    AsyncSnapshot<List<PickupBookingResponse>> pickups,
    AsyncSnapshot<List<Map<String, dynamic>>> transactions,
    AsyncSnapshot<List<ScrapPriceItem>> prices,
  ) {
    final s = householdStrings(context);
    final locale = Localizations.localeOf(context).toLanguageTag();
    final money =
        NumberFormat.currency(locale: locale, symbol: '₹', decimalDigits: 2);
    final rates = (prices.data ?? const <ScrapPriceItem>[])
        .where((item) => item.marketStage == 'household_buying')
        .toList()
      ..sort((a, b) => b.lastUpdated.compareTo(a.lastUpdated));
    final latest = rates.firstOrNull;
    final priceState = latest == null
        ? s.hhHomeUnavailable
        : latest.stale
            ? s.priceStale
            : s.hhHomeCurrent;
    final services = [
      (
        s.hhCollection,
        s.hhCollectionHelp,
        HouseholdScene.collection,
        _sage,
        onCollection
      ),
      (s.hhEWaste, s.hhEWasteHelp, HouseholdScene.devices, _blue, onEWaste),
      (s.hhPrices, s.hhPricesHelp, HouseholdScene.prices, _amber, onPrices),
      (s.hhGuide, s.hhGuideHelp, HouseholdScene.guide, _lavender, onGuide),
    ];

    return LayoutBuilder(builder: (context, bounds) {
      final wide = bounds.maxWidth >= 800;
      final inset = wide ? 30.0 : 16.0;
      return ListView(
        key: const ValueKey('household-home-scroll'),
        padding: EdgeInsets.fromLTRB(inset, 18, inset, 32),
        children: [
          _hero(context, wide),
          if ([
            pickups.connectionState,
            transactions.connectionState,
            prices.connectionState
          ].contains(ConnectionState.waiting))
            const LinearProgressIndicator(minHeight: 2),
          const SizedBox(height: 20),
          _heading(context, s.hhExplore),
          const SizedBox(height: 10),
          _grid(
              wide,
              services
                  .map((row) => _card(
                        title: row.$1,
                        text: row.$2,
                        scene: row.$3,
                        accent: row.$4,
                        onTap: row.$5,
                      ))
                  .toList()),
          const SizedBox(height: 20),
          if (wide)
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                    child: _pricePreview(context, rates, priceState, money)),
                const SizedBox(width: 14),
                Expanded(child: _activity(context, pickups, transactions)),
              ],
            )
          else ...[
            _pricePreview(context, rates, priceState, money),
            const SizedBox(height: 14),
            _activity(context, pickups, transactions),
          ],
        ],
      );
    });
  }

  Widget _hero(BuildContext context, bool wide) {
    final s = householdStrings(context);
    final photo = Image.asset(
      'assets/household/sorted-recyclables.jpg',
      fit: BoxFit.cover,
      alignment: const Alignment(0, .35),
      excludeFromSemantics: true,
    );
    final intro = Padding(
      padding: EdgeInsets.all(wide ? 26 : 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(firstName.isEmpty ? s.hhHousehold : s.hhGreeting(firstName),
              style: const TextStyle(
                  color: Color(0xffcde1cb), fontWeight: FontWeight.w600)),
          const SizedBox(height: 6),
          Text(s.hhHeroTitle,
              style: TextStyle(
                color: Colors.white,
                fontSize: wide ? 36 : 27,
                fontWeight: FontWeight.w700,
                height: 1.15,
              )),
          const SizedBox(height: 7),
          Text(s.hhHeroHelp, style: const TextStyle(color: Color(0xffe6efe5))),
          const SizedBox(height: 14),
          FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: _amber,
              foregroundColor: _forest,
              minimumSize: const Size(0, 44),
            ),
            onPressed: onCollection,
            icon: const Icon(Icons.calendar_today_outlined, size: 16),
            label: Text(s.hhSchedule),
          ),
        ],
      ),
    );
    return LayoutBuilder(
        builder: (context, bounds) => ClipRRect(
              borderRadius: BorderRadius.circular(15),
              child: ColoredBox(
                color: _forest,
                child: wide
                    ? Stack(children: [
                        FractionallySizedBox(widthFactor: .63, child: intro),
                        PositionedDirectional(
                          end: 0,
                          top: 0,
                          bottom: 0,
                          width: bounds.maxWidth * .37,
                          child: photo,
                        ),
                      ])
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                            intro,
                            SizedBox(height: 105, child: photo),
                          ]),
              ),
            ));
  }

  Widget _grid(bool wide, List<Widget> cards) => LayoutBuilder(
        builder: (context, bounds) {
          final cols = wide
              ? 4
              : bounds.maxWidth >= 340
                  ? 2
                  : 1;
          return Column(
            children: [
              for (var offset = 0; offset < cards.length; offset += cols) ...[
                if (offset != 0) const SizedBox(height: 10),
                IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (var column = 0; column < cols; column++) ...[
                        if (column != 0) const SizedBox(width: 10),
                        Expanded(child: cards[offset + column]),
                      ],
                    ],
                  ),
                ),
              ],
            ],
          );
        },
      );

  Widget _card({
    required String title,
    required String text,
    required HouseholdScene scene,
    required Color accent,
    required VoidCallback onTap,
  }) =>
      Material(
        color: accent,
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: BorderSide(color: _forest.withValues(alpha: .10))),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          hoverColor: _forest.withValues(alpha: .08),
          focusColor: _forest.withValues(alpha: .10),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 15),
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Expanded(
                    child: SizedBox(
                  height: 78,
                  child: HouseholdIllustration(scene),
                )),
                const Icon(Icons.arrow_forward, color: _forest, size: 17),
              ]),
              const SizedBox(height: 5),
              Text(title,
                  style: const TextStyle(
                    color: _forest,
                    fontWeight: FontWeight.w700,
                    fontSize: 16,
                  )),
              const SizedBox(height: 3),
              Text(text,
                  style: const TextStyle(
                    color: _forest,
                    fontWeight: FontWeight.w400,
                    fontSize: 13,
                  )),
            ]),
          ),
        ),
      );

  Widget _heading(BuildContext context, String title) => Text(title,
      style: Theme.of(context).textTheme.titleLarge?.copyWith(
            color: _forest,
            fontWeight: FontWeight.w700,
          ));

  Widget _panel(
    BuildContext context,
    String title, {
    required List<Widget> children,
    String? action,
    VoidCallback? onTap,
  }) =>
      DecoratedBox(
        decoration: BoxDecoration(
          color: Colors.white,
          border: Border.all(color: const Color(0xffdce4d9)),
          borderRadius: BorderRadius.circular(13),
        ),
        child: Padding(
          padding: const EdgeInsets.all(15),
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            _heading(context, title),
            const SizedBox(height: 10),
            ...children,
            if (onTap != null)
              Align(
                alignment: AlignmentDirectional.centerEnd,
                child: TextButton(onPressed: onTap, child: Text(action!)),
              ),
          ]),
        ),
      );

  Widget _pricePreview(BuildContext context, List<ScrapPriceItem> rates,
      String state, NumberFormat money) {
    final s = householdStrings(context);
    final latest = rates.firstOrNull;
    final effective = DateTime.tryParse(latest?.effectiveDate ?? '');
    final dates = MaterialLocalizations.of(context);
    final previews = {
      for (final id in previewMaterialIds)
        id: rates.where((row) => row.materialId == id).firstOrNull,
    };
    return _panel(
      context,
      s.hhPrices,
      action: s.hhHomeAllPrices,
      onTap: onPrices,
      children: [
        Text([
          state,
          if (effective != null)
            '${s.hhHomePriceDate} · ${dates.formatMediumDate(effective)}'
        ].join('  ·  ')),
        for (final id in previewMaterialIds)
          if (ScrapMaterial.standardMaterials
                  .where((m) => m.id == id)
                  .firstOrNull
              case final material?)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 7),
              child: Row(
                children: [
                  Icon(material.icon, color: _forest, size: 21),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(material.name),
                  ),
                  const SizedBox(width: 8),
                  Flexible(
                    child: FutureBuilder(
                      future: priceChanges,
                      builder: (context, snapshot) {
                        final rate = previews[id];
                        if (rate == null) {
                          return Align(
                            alignment: AlignmentDirectional.centerEnd,
                            child: Text(s.priceUnavailable,
                                textAlign: TextAlign.end),
                          );
                        }
                        final change = snapshot.data?[id];
                        return Align(
                          alignment: AlignmentDirectional.centerEnd,
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Text(
                                  s.pricePerKg(
                                      NumberFormat.decimalPatternDigits(
                                    locale: money.locale,
                                    decimalDigits: 2,
                                  ).format(rate.indicativeRatePerKg)),
                                  textAlign: TextAlign.end),
                              if (rate.stale)
                                Text(s.priceStale,
                                    textAlign: TextAlign.end,
                                    style:
                                        Theme.of(context).textTheme.bodySmall),
                              if (change != null && change.abs() >= .005)
                                Text(
                                    '${change > 0 ? '+' : '−'}${money.format(change.abs())}',
                                    textAlign: TextAlign.end,
                                    style:
                                        Theme.of(context).textTheme.bodySmall),
                            ],
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
        Text(s.hhHomeRateNote, style: Theme.of(context).textTheme.bodySmall),
      ],
    );
  }

  Widget _activity(
    BuildContext context,
    AsyncSnapshot<List<PickupBookingResponse>> pickups,
    AsyncSnapshot<List<Map<String, dynamic>>> transactions,
  ) {
    final s = householdStrings(context);
    final dates = MaterialLocalizations.of(context);
    final events = <(DateTime, String, String, IconData, VoidCallback)>[
      for (final pickup in pickups.data ?? const <PickupBookingResponse>[])
        if (pickup.createdAt case final created?)
          (
            created,
            s.hhHomeRequested,
            pickupStatus(context, pickup),
            Icons.inventory_2_outlined,
            () => onOpenPickup(pickup)
          ),
      for (final pickup in pickups.data ?? const <PickupBookingResponse>[])
        if (pickup.assignedAt case final assigned?)
          (
            assigned,
            s.hhAssigned,
            pickupStatus(context, pickup),
            Icons.local_shipping_outlined,
            () => onOpenPickup(pickup)
          ),
      for (final tx in transactions.data ?? const <Map<String, dynamic>>[])
        if (_transactionTime(tx) case final time?)
          (
            time,
            tx['transaction_status'] == 'confirmed'
                ? s.hhHomeConfirmed
                : recordStatus(context, tx['transaction_status']),
            '',
            Icons.receipt_long_outlined,
            onActivity
          ),
    ]..sort((a, b) => b.$1.compareTo(a.$1));
    return _panel(
      context,
      s.hhRecent,
      action: s.hhHomeAllActivity,
      onTap: onActivity,
      children: [
        if (events.isEmpty)
          if (pickups.hasError || transactions.hasError)
            Text(s.hhHomeUnavailable)
          else if (pickups.hasData && transactions.hasData)
            if (pickups.data!.isEmpty && transactions.data!.isEmpty) ...[
              const SizedBox(
                  height: 60,
                  child: HouseholdIllustration(HouseholdScene.collection)),
              Text(s.hhNoPickups),
            ] else
              Text(s.hhHomeUnavailable),
        for (final (time, title, status, icon, open) in events.take(4))
          InkWell(
            onTap: open,
            child: IntrinsicHeight(
              child: Row(children: [
                SizedBox(
                  width: 38,
                  child: Column(children: [
                    const SizedBox(height: 6),
                    CircleAvatar(
                        radius: 15,
                        backgroundColor: _sage,
                        child: Icon(icon, color: _forest, size: 15)),
                    const Expanded(
                        child: VerticalDivider(
                            color: Color(0xffc5d9c7), thickness: 1)),
                  ]),
                ),
                const SizedBox(width: 8),
                Expanded(
                    child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 7),
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(title,
                            style:
                                const TextStyle(fontWeight: FontWeight.w700)),
                        Text([
                          dates.formatMediumDate(time.toLocal()),
                          dates.formatTimeOfDay(
                              TimeOfDay.fromDateTime(time.toLocal())),
                          if (status.isNotEmpty) status,
                        ].join(' · ')),
                      ]),
                )),
              ]),
            ),
          ),
      ],
    );
  }

  static DateTime? _transactionTime(Map<String, dynamic> tx) {
    final key = switch (tx['transaction_status']) {
      'confirmed' => 'confirmed_at',
      'disputed' => 'disputed_at',
      _ => 'weighed_at',
    };
    final value = tx[key];
    return value is String ? DateTime.tryParse(value) : null;
  }
}
