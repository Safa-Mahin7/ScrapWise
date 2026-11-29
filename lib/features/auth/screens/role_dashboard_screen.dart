import '../../maps/collection_map.dart';
import '../../household/models/pickup_booking_model.dart';
import 'collection_operations.dart';
import '../../prices/market_price_management.dart';
import '../../household/screens/prices/scrap_price_board_sheet.dart';
import 'package:flutter/material.dart';
import '../../../core/network/api_client.dart';
import '../../../l10n/app_localizations.dart';
import '../../admin/managed_invitation_dialog.dart';
import '../services/session_controller.dart';

class RoleDashboardScreen extends StatefulWidget {
  const RoleDashboardScreen({super.key, required this.role, this.session});

  final String role;
  final SessionController? session;

  @override
  State<RoleDashboardScreen> createState() => _RoleDashboardScreenState();
}

class _RoleDashboardScreenState extends State<RoleDashboardScreen> {
  late final _session = widget.session ?? SessionController.instance;
  late Future<List<dynamic>> _pending = _load();
  bool _signingOut = false;

  Future<List<dynamic>> _load() async {
    final response =
        await ApiClient.instance.dio.get<List<dynamic>>('/api/pickups/pending');
    return response.data!;
  }

  Future<void> _signOut() async {
    if (_signingOut) return;
    setState(() => _signingOut = true);
    try {
      await _session.signOut();
    } catch (_) {
      // The local credentials are already cleared.
    } finally {
      if (mounted) setState(() => _signingOut = false);
    }
  }

  void _inviteCollector() => showDialog<bool>(
        context: context,
        builder: (_) => ManagedInvitationDialog(
          submit: (data) async =>
              (await ApiClient.instance.dio.post<Map<String, dynamic>>(
            '/api/auth/collector/invitations',
            data: data,
          ))
                  .data!,
        ),
      );

  @override
  Widget build(BuildContext context) {
    final s = AppLocalizations.of(context);
    final trader = widget.role == 'trader';
    final user = _session.user;
    final name = user?['full_name'] as String? ?? '';

    return Scaffold(
      backgroundColor: const Color(0xfffaf8f0),
      appBar: AppBar(
        title: Text(trader ? s.adminTraders : s.adminCollectors),
        actions: [
          if (trader)
            IconButton(
              tooltip: s.priceManagement,
              onPressed: () =>
                  MarketPriceManagement.show(context, admin: false),
              icon: const Icon(Icons.edit_note),
            ),
          IconButton(
            tooltip: s.hhPrices,
            onPressed: () => ScrapPriceBoardSheet.show(context),
            icon: const Icon(Icons.price_change_outlined),
          ),
          IconButton(
            tooltip: s.adminSignOut,
            onPressed: _signingOut ? null : _signOut,
            icon: const Icon(Icons.logout),
          ),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 860),
            child: ListView(
              padding: const EdgeInsets.all(24),
              children: [
                if (name.isNotEmpty)
                  Text(s.hhGreeting(name),
                      style: Theme.of(context).textTheme.headlineMedium),
                if (user?['mobile'] case final String mobile) Text(mobile),
                const SizedBox(height: 16),
                if (trader)
                  Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: FilledButton.icon(
                      onPressed: _inviteCollector,
                      label: Text(s.adminInvite),
                      icon: const Icon(Icons.person_add_alt_outlined),
                    ),
                  ),
                if (trader)
                  OutlinedButton.icon(
                    onPressed: () async {
                      await Navigator.of(context).push<void>(MaterialPageRoute(
                        builder: (_) => const TraderOpportunities(),
                      ));
                      if (mounted) setState(() => _pending = _load());
                    },
                    icon: const Icon(Icons.playlist_add_check),
                    label: Text(s.collectionOpportunities),
                  ),
                const SizedBox(height: 18),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(s.hhPickups,
                      style: Theme.of(context).textTheme.titleLarge),
                  trailing: IconButton(
                    tooltip: s.hhRefresh,
                    onPressed: () => setState(() => _pending = _load()),
                    icon: const Icon(Icons.refresh),
                  ),
                ),
                FutureBuilder(
                  future: _pending,
                  builder: (context, snapshot) {
                    if (snapshot.connectionState != ConnectionState.done) {
                      return const LinearProgressIndicator();
                    }
                    final pickups = snapshot.data;
                    if (pickups == null) return Text(s.adminFailure);
                    if (pickups.isEmpty) return Text(s.adminEmpty);
                    return Column(
                      children: [
                        SizedBox(
                          height: 280,
                          child: CollectionMap(
                            pickups: pickups
                                .cast<Map<String, dynamic>>()
                                .map(PickupBookingResponse.fromJson)
                                .toList(),
                          ),
                        ),
                        for (final pickup in pickups)
                          ListTile(
                            leading: const Icon(Icons.inventory_2_outlined),
                            title:
                                Text(pickup['locality_id']?.toString() ?? ''),
                            subtitle: Text([
                              pickup['preferred_date'],
                              if (pickup['materials']
                                  case final List<dynamic> materials)
                                materials.join(', '),
                            ].whereType<String>().join(' · ')),
                            trailing: Text(s.hhAssigned),
                            onTap: trader || user?['user_id'] is! String
                                ? null
                                : () async {
                                    final recorded = await showWeighingForm(
                                      context,
                                      pickup as Map<String, dynamic>,
                                      user!['user_id'] as String,
                                    );
                                    if (recorded && mounted) {
                                      setState(() => _pending = _load());
                                    }
                                  },
                          ),
                      ],
                    );
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
