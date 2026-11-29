import 'dart:math';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';

import '../../l10n/app_localizations.dart';
import '../household/models/scrap_material.dart';

typedef _Row = Map<String, dynamic>;
List<_Row> _rows(Object? source) =>
    source is List ? source.whereType<_Row>().toList() : const [];
String _kg(Object? grams) =>
    grams is num ? (grams / 1000).toStringAsFixed(3) : '';
String _day(DateTime date) => date.toIso8601String().split('T').first;

class InventoryWorkspace extends StatefulWidget {
  const InventoryWorkspace({super.key, required this.dio, this.admin = false});

  final Dio dio;
  final bool admin;

  @override
  State<InventoryWorkspace> createState() => _InventoryWorkspaceState();
}

class _InventoryWorkspaceState extends State<InventoryWorkspace> {
  int _tab = 0;
  int _offset = 0;
  String? _material;
  ScrapMaterialCategory? _category;
  bool _stockOnly = true;
  String _trader = '';
  DateTimeRange? _period;
  late Future<_Row> _data = _load();

  AppLocalizations get _s => AppLocalizations.of(context);
  String get _path =>
      '/api/platform/${widget.admin ? 'admin' : 'trader'}/inventory';

  Future<_Row> _load() async =>
      (await widget.dio.get<_Row>(_path, queryParameters: {
        'offset': _offset,
        if (_material != null) 'material': _material,
        if (_category != null) 'category': _category!.name,
        if (_trader.isNotEmpty && widget.admin) 'trader_id': _trader,
        if (_period case final range?) ...{
          'start': _day(range.start),
          'end': _day(range.end),
        },
        if (_tab >= 2) 'kind': ['receipt', 'out', 'adjustment'][_tab - 2],
      }))
          .data!;

  void _refresh({bool reset = false}) => setState(() {
        if (reset) _offset = 0;
        _data = _load();
      });

  @override
  Widget build(BuildContext context) {
    final labels = [
      _s.inventoryStock,
      _s.inventoryAwaiting,
      _s.inventoryIn,
      _s.inventoryOut,
      _s.inventoryAdjust
    ];
    return FutureBuilder<_Row>(
      future: _data,
      builder: (context, state) {
        final data = state.data;
        final awaiting = _tab == 1 && !widget.admin;
        final available =
            data != null && state.connectionState == ConnectionState.done;
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Wrap(
                spacing: 12,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  if (!widget.admin)
                    for (final (index, label) in labels.indexed)
                      ChoiceChip(
                          label: Text(label),
                          selected: index == _tab,
                          onSelected: (_) {
                            _tab = index;
                            _refresh(reset: true);
                          }),
                  IconButton(
                      onPressed: _refresh,
                      tooltip: _s.hhRefresh,
                      icon: const Icon(Icons.refresh)),
                ]),
            const SizedBox(height: 10),
            Wrap(
                spacing: 12,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  SizedBox(
                      width: 225,
                      child: DropdownButtonFormField<String>(
                        initialValue: _material ?? '',
                        isExpanded: true,
                        decoration:
                            InputDecoration(labelText: _s.traderDeskMaterial),
                        items: [
                          DropdownMenuItem(value: '', child: Text(_s.adminAll)),
                          for (final material
                              in ScrapMaterial.standardMaterials)
                            DropdownMenuItem(
                                value: material.id.toLowerCase(),
                                child: Text(material.name,
                                    overflow: TextOverflow.ellipsis)),
                        ],
                        onChanged: (value) {
                          _material = value == '' ? null : value;
                          _refresh(reset: true);
                        },
                      )),
                  SizedBox(
                    width: 190,
                    child: DropdownButtonFormField<String>(
                      initialValue: _category?.name ?? '',
                      isExpanded: true,
                      decoration:
                          InputDecoration(labelText: _s.platformCategory),
                      items: [
                        DropdownMenuItem(value: '', child: Text(_s.adminAll)),
                        for (final category in ScrapMaterialCategory.values)
                          DropdownMenuItem(
                              value: category.name,
                              child: Text(bookingCategoryLabel(_s, category),
                                  overflow: TextOverflow.ellipsis)),
                      ],
                      onChanged: (value) {
                        _category = ScrapMaterialCategory.values
                            .where((item) => item.name == value)
                            .firstOrNull;
                        _refresh(reset: true);
                      },
                    ),
                  ),
                  if (widget.admin)
                    SizedBox(
                        width: 225,
                        child: TextField(
                          decoration:
                              InputDecoration(labelText: _s.adminTraders),
                          onSubmitted: (value) {
                            _trader = value.trim();
                            _refresh(reset: true);
                          },
                        )),
                  if (!awaiting)
                    TextButton.icon(
                      icon: const Icon(Icons.date_range_outlined),
                      label: Text(_period == null
                          ? _s.adminDate
                          : '${_day(_period!.start)} – ${_day(_period!.end)}'),
                      onPressed: () async {
                        final range = await showDateRangePicker(
                            context: context,
                            firstDate: DateTime(2000),
                            lastDate: DateTime(2100),
                            initialDateRange: _period);
                        if (range != null && mounted) {
                          _period = range;
                          _refresh(reset: true);
                        }
                      },
                    ),
                  if (_period != null)
                    IconButton(
                      tooltip:
                          MaterialLocalizations.of(context).deleteButtonTooltip,
                      onPressed: () {
                        _period = null;
                        _refresh(reset: true);
                      },
                      icon: const Icon(Icons.clear),
                    ),
                ]),
            const SizedBox(height: 12),
            if (state.connectionState != ConnectionState.done)
              const LinearProgressIndicator(),
            if (state.hasError) Text(_s.adminFailure),
            if (available) ...[
              if (_tab == 0) ..._overview(data),
              if (awaiting) ..._awaiting(data),
              if (widget.admin || _tab >= 2) ..._ledger(data),
              if (!widget.admin && _tab >= 3)
                Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: FilledButton.icon(
                      onPressed: () =>
                          _showMovement(_tab == 3 ? 'out' : 'adjustment'),
                      icon: const Icon(Icons.add),
                      label: Text(labels[_tab]),
                    )),
              if (awaiting || widget.admin || _tab >= 2)
                Row(mainAxisAlignment: MainAxisAlignment.end, children: [
                  IconButton(
                      tooltip: _s.adminPrevious,
                      icon: const Icon(Icons.chevron_left),
                      onPressed: _offset == 0
                          ? null
                          : () {
                              _offset -= 25;
                              _refresh();
                            }),
                  IconButton(
                      tooltip: _s.adminNext,
                      icon: const Icon(Icons.chevron_right),
                      onPressed:
                          data[awaiting ? 'pending_has_more' : 'has_more'] ==
                                  true
                              ? () {
                                  _offset += 25;
                                  _refresh();
                                }
                              : null),
                ]),
            ],
          ],
        );
      },
    );
  }

  List<Widget> _overview(_Row data) {
    final materials = ScrapMaterial.standardMaterials.where((row) =>
        (_category == null || row.category == _category) &&
        (_material == null || row.id.toLowerCase() == _material));
    final categories = {
      for (final row in materials) row.id.toLowerCase(): row.category
    };
    final balances = _rows(data['balances'])
        .where((row) => categories.containsKey(row['material_id']))
        .toList()
      ..sort((a, b) => (b['grams'] as num).compareTo(a['grams'] as num));
    final total =
        balances.fold<num>(0, (sum, row) => sum + (row['grams'] as num));
    final existing = {for (final row in balances) row['material_id']: row};
    final register = _stockOnly
        ? balances.where((row) => (row['grams'] as num) > 0).toList()
        : [
            for (final material in materials)
              existing[material.id.toLowerCase()] ??
                  {
                    'material_id': material.id.toLowerCase(),
                    'grams': 0,
                  },
          ];
    final pending = data['pending_summary'] as _Row? ?? {};
    Widget trendRows(String title, List<_Row> rows) => ExpansionTile(
          title: Text(title),
          children: [
            if (rows.isEmpty) ListTile(title: Text(_s.adminEmpty)),
            for (final row in rows)
              ListTile(
                  dense: true,
                  title: Text(_kind((row['_id'] as _Row?)?['kind'])),
                  subtitle:
                      Text((row['_id'] as _Row?)?['date']?.toString() ?? ''),
                  trailing: Text(_s.collectionWeightValue(_kg(row['grams'])))),
          ],
        );
    return [
      ListTile(
        title: Text(_s.inventoryStock),
        subtitle: Text(widget.admin
            ? "${_s.adminTraders} · ${data['trader_count']}"
            : _s.priceIndicative),
        trailing: Text(_s.collectionWeightValue(_kg(total))),
      ),
      ListTile(
          title: Text(_s.inventoryAwaiting),
          subtitle: Text(_s.collectionWeightValue(_kg(pending['grams'] ?? 0))),
          trailing: Text((pending['count'] ?? 0).toString())),
      ListTile(
          title: Text(_s.inventoryOut),
          trailing:
              Text(_s.collectionWeightValue(_kg(data['outgoing_grams'] ?? 0)))),
      Align(
          alignment: AlignmentDirectional.centerStart,
          child: FilterChip(
              label: Text(_s.inventoryStock),
              selected: _stockOnly,
              onSelected: (value) => setState(() => _stockOnly = value))),
      if (register.isEmpty) Text(_s.adminEmpty),
      for (final row in register)
        Builder(builder: (context) {
          final id = row['material_id'];
          final grams = row['grams'] as num;
          final price = row['price'] as _Row?;
          final rate = price?['rate_per_kg'];
          final estimate = row['estimated_paise'];
          final resale = price?['market_stage'] == 'trader_selling';
          final category = categories[id];
          return ListTile(
            title: Text(bookingMaterialLabel(id.toString())),
            subtitle:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              LinearProgressIndicator(value: total == 0 ? 0 : grams / total),
              if (category != null) Text(bookingCategoryLabel(_s, category)),
              Text(rate is num && estimate is num
                  ? "${resale ? _s.inventoryEstimate : _s.inventoryProcurement} · ₹${(estimate / 100).toStringAsFixed(2)}\n${_s.pricePerKg(rate.toString())} · ${price?['effective_date']} · ${price?['source_name']}"
                  : _s.priceUnavailable),
              if (row['updated_at'] case final String updated)
                Text(updated.split('T').first),
            ]),
            trailing: Text(_s.collectionWeightValue(_kg(grams))),
          );
        }),
      trendRows(_s.inventoryTrends, _rows(data['trends'])),
      trendRows(_s.traderDeskWeekly, _rows(data['weekly'])),
      ExpansionTile(title: Text(_s.adminCollectors), children: [
        for (final row in _rows(data['collector_contributions']))
          ListTile(
              dense: true,
              title: Text(row['_id'].toString()),
              trailing: Text(_s.collectionWeightValue(_kg(row['grams'])))),
      ]),
    ];
  }

  String _kind(Object? kind) => switch (kind) {
        'receipt' => _s.inventoryIn,
        'out' => _s.inventoryOut,
        _ => _s.inventoryAdjust,
      };

  List<Widget> _awaiting(_Row data) => [
        if (_rows(data['pending']).isEmpty) Text(_s.adminEmpty),
        for (final row in _rows(data['pending']))
          ListTile(
            title: Text(bookingMaterialLabel(row['material_id'].toString())),
            subtitle: Text(
                "${row['transaction_id']} · ${row['collector_id']}\n${_s.collectionWeightValue(_kg(row['remaining_grams']))}"),
            trailing: IconButton(
              tooltip: _s.inventoryIn,
              icon: const Icon(Icons.move_to_inbox_outlined),
              onPressed: () => _showMovement('receipt', row),
            ),
          ),
      ];

  List<Widget> _ledger(_Row data) {
    final items = _rows(data['items']);
    return [
      if (items.isEmpty) Text(_s.adminEmpty),
      for (final row in items)
        ListTile(
          leading: Icon(row['requires_reconciliation'] == true
              ? Icons.warning_amber
              : Icons.receipt_long_outlined),
          title: Text(bookingMaterialLabel(row['material_id'].toString())),
          subtitle: Text([
            _kind(row['kind']),
            row['movement_date'],
            if (widget.admin) row['trader_id'],
            if (row['requires_reconciliation'] == true) _s.inventoryReconcile,
            if (row['reason'] case final String reason when reason.isNotEmpty)
              reason,
          ].join(' · ')),
          trailing: Text(_s.collectionWeightValue(_kg(row['delta_grams']))),
        ),
    ];
  }

  Future<void> _showMovement(String kind, [_Row? source]) async {
    final changed = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) =>
          _MovementDialog(dio: widget.dio, kind: kind, source: source),
    );
    if (changed == true && mounted) _refresh(reset: true);
  }
}

class _MovementDialog extends StatefulWidget {
  const _MovementDialog({required this.dio, required this.kind, this.source});
  final Dio dio;
  final String kind;
  final _Row? source;

  @override
  State<_MovementDialog> createState() => _MovementDialogState();
}

class _MovementDialogState extends State<_MovementDialog> {
  final _form = GlobalKey<FormState>();
  String? _material;
  String _purpose = 'sale';
  String _direction = 'add';
  String _quantity = '', _reason = '', _reference = '', _rate = '';
  DateTime _date = DateTime.now();
  bool _busy = false, _failed = false;
  _Row? _submitted;
  late final _operation =
      List.generate(24, (_) => Random.secure().nextInt(16).toRadixString(16))
          .join();

  Future<void> _save() async {
    if (_busy ||
        (_submitted == null && !(_form.currentState?.validate() ?? false))) {
      return;
    }
    _form.currentState?.save();
    final source = widget.source;
    final kind = widget.kind;
    final payload = _submitted ??= {
      'operation_id': _operation,
      'kind': kind,
      'material_id': source?['material_id'] ?? _material,
      'kg': _quantity,
      'movement_date': _day(_date),
      'reason': _reason,
      'reference': _reference,
      if (source != null) ...{
        'transaction_id': source['transaction_id'],
        'line': source['line']
      },
      if (kind == 'out') 'purpose': _purpose,
      if (kind == 'adjustment') 'direction': _direction,
      if (kind == 'out' && _purpose == 'sale' && _rate.isNotEmpty)
        'selling_rate': _rate,
    };
    setState(() {
      _busy = true;
      _failed = false;
    });
    try {
      await widget.dio.post<void>('/api/platform/trader/inventory/movements',
          data: payload);
      if (mounted) Navigator.pop(context, true);
    } on DioException catch (error) {
      if (mounted) {
        setState(() {
          _busy = false;
          _failed = true;
          if ([404, 409, 422].contains(error.response?.statusCode)) {
            _submitted = null;
          }
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = AppLocalizations.of(context);
    final kind = widget.kind;
    final source = widget.source;
    final enabled = !_busy && _submitted == null;
    return PopScope(
        canPop: !_busy,
        child: AlertDialog(
          scrollable: true,
          title: Text(kind == 'receipt'
              ? s.inventoryIn
              : kind == 'out'
                  ? s.inventoryOut
                  : s.inventoryAdjust),
          content: SizedBox(
              width: 430,
              child: Form(
                  key: _form,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (source != null)
                        Text(
                            "${bookingMaterialLabel(source['material_id'].toString())} · ${s.collectionWeightValue(_kg(source['remaining_grams']))}")
                      else
                        DropdownButtonFormField<String>(
                          initialValue: _material,
                          isExpanded: true,
                          decoration:
                              InputDecoration(labelText: s.traderDeskMaterial),
                          validator: (value) =>
                              value == null ? s.priceInvalid : null,
                          onChanged:
                              enabled ? (value) => _material = value : null,
                          items: [
                            for (final row in ScrapMaterial.standardMaterials)
                              DropdownMenuItem(
                                  value: row.id.toLowerCase(),
                                  child: Text(row.name))
                          ],
                        ),
                      TextFormField(
                        enabled: enabled,
                        keyboardType: const TextInputType.numberWithOptions(
                            decimal: true),
                        decoration:
                            InputDecoration(labelText: s.inventoryQuantity),
                        validator: (value) {
                          final raw = value?.trim() ?? '';
                          return RegExp(r'^\d+(\.\d{1,3})?$').hasMatch(raw) &&
                                  (double.tryParse(raw) ?? 0) > 0
                              ? null
                              : s.priceInvalid;
                        },
                        onSaved: (value) => _quantity = value!.trim(),
                      ),
                      if (kind == 'out')
                        DropdownButtonFormField<String>(
                          initialValue: _purpose,
                          isExpanded: true,
                          decoration: InputDecoration(labelText: s.priceReason),
                          items: [
                            DropdownMenuItem(
                                value: 'sale', child: Text(s.inventorySale)),
                            DropdownMenuItem(
                                value: 'transfer',
                                child: Text(s.inventoryTransfer)),
                            DropdownMenuItem(
                                value: 'recycling_handover',
                                child: Text(s.inventoryHandover)),
                          ],
                          onChanged: enabled
                              ? (value) => setState(() => _purpose = value!)
                              : null,
                        ),
                      if (kind == 'adjustment')
                        DropdownButtonFormField<String>(
                          initialValue: _direction,
                          items: [
                            DropdownMenuItem(
                                value: 'add', child: Text(s.inventoryAdd)),
                            DropdownMenuItem(
                                value: 'remove',
                                child: Text(s.inventoryRemove)),
                          ],
                          onChanged:
                              enabled ? (value) => _direction = value! : null,
                        ),
                      if (kind == 'out' && _purpose == 'sale')
                        TextFormField(
                          enabled: enabled,
                          keyboardType: const TextInputType.numberWithOptions(
                              decimal: true),
                          decoration:
                              InputDecoration(labelText: s.collectionRate),
                          onSaved: (value) => _rate = value?.trim() ?? '',
                        ),
                      TextFormField(
                        enabled: enabled,
                        maxLength: 500,
                        decoration: InputDecoration(labelText: s.priceReason),
                        validator: (value) => kind == 'adjustment' &&
                                (value?.trim().isEmpty ?? true)
                            ? s.priceInvalid
                            : null,
                        onSaved: (value) => _reason = value?.trim() ?? '',
                      ),
                      if (source == null)
                        TextFormField(
                            enabled: enabled,
                            maxLength: 200,
                            decoration: InputDecoration(
                                labelText: s.inventoryReference),
                            onSaved: (value) =>
                                _reference = value?.trim() ?? ''),
                      TextButton(
                        onPressed: !enabled
                            ? null
                            : () async {
                                final date = await showDatePicker(
                                    context: context,
                                    initialDate: _date,
                                    firstDate: DateTime(2000),
                                    lastDate: DateTime(2100));
                                if (date != null && mounted) {
                                  setState(() => _date = date);
                                }
                              },
                        child:
                            Text("${s.inventorySelectedDate} · ${_day(_date)}"),
                      ),
                      if (_failed) Text(s.adminFailure),
                    ],
                  ))),
          actions: [
            TextButton(
                onPressed: _busy ? null : () => Navigator.pop(context),
                child:
                    Text(MaterialLocalizations.of(context).cancelButtonLabel)),
            FilledButton(
                onPressed: _busy ? null : _save,
                child: Text(MaterialLocalizations.of(context).saveButtonLabel)),
          ],
        ));
  }
}
