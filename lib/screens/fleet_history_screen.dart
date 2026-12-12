import 'package:flutter/material.dart';
import 'package:trailer_loading_app/database/app_repository.dart';
import 'package:trailer_loading_app/database/database_helper.dart';
import 'package:trailer_loading_app/models/app_models.dart';

class FleetHistoryScreen extends StatefulWidget {
  const FleetHistoryScreen({this.repository, super.key});

  final AppRepository? repository;

  @override
  State<FleetHistoryScreen> createState() => _FleetHistoryScreenState();
}

class _FleetHistoryScreenState extends State<FleetHistoryScreen> {
  AppRepository get _repository => widget.repository ?? DatabaseHelper.instance;

  List<Trailer> _trailers = [];
  List<TractorUnit> _tractorUnits = [];
  List<PalletWithTrailer> _pallets = [];
  final Set<int> _selectedPalletIds = {};
  bool _showHistorical = false;
  bool _isLoading = true;
  Object? _loadError;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _isLoading = true;
      _loadError = null;
      _selectedPalletIds.clear();
    });
    try {
      final values = await Future.wait([
        _repository.getTrailers(includeInactive: true),
        _repository.getTractorUnits(includeInactive: true),
        _repository.getManagedPallets(includeInactive: true),
      ]);
      if (!mounted) return;
      setState(() {
        _trailers = values[0] as List<Trailer>;
        _tractorUnits = values[1] as List<TractorUnit>;
        _pallets = values[2] as List<PalletWithTrailer>;
        _isLoading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loadError = error;
        _isLoading = false;
      });
    }
  }

  List<Trailer> get _visibleTrailers => _trailers
      .where(
        (item) => _showHistorical
            ? item.isArchived || item.isDeleted
            : !item.isArchived && !item.isDeleted,
      )
      .toList();

  List<TractorUnit> get _visibleTractorUnits => _tractorUnits
      .where(
        (item) => _showHistorical
            ? item.isArchived || item.isDeleted
            : !item.isArchived && !item.isDeleted,
      )
      .toList();

  List<PalletWithTrailer> get _visiblePallets => _pallets.where((item) {
    final inactive =
        item.pallet.isArchived ||
        item.pallet.isDeleted ||
        item.isTrailerInactive;
    return _showHistorical ? inactive : !inactive;
  }).toList();

  Future<void> _perform(
    Future<void> Function() action, {
    required String successMessage,
  }) async {
    try {
      await action();
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(successMessage)));
      await _load();
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text('Operation failed: $error')));
    }
  }

  Future<bool> _confirm(String title, String message) async =>
      await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(title),
          content: Text(message),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Continue'),
            ),
          ],
        ),
      ) ??
      false;

  Future<List<String>?> _showForm({
    required String title,
    required String firstLabel,
    required String firstValue,
    String? secondLabel,
    String secondValue = '',
  }) async {
    return showDialog<List<String>>(
      context: context,
      builder: (context) => _FleetFormDialog(
        title: title,
        firstLabel: firstLabel,
        firstValue: firstValue,
        secondLabel: secondLabel,
        secondValue: secondValue,
      ),
    );
  }

  Future<void> _createTrailer() async {
    final values = await _showForm(
      title: 'Add trailer',
      firstLabel: 'Trailer name',
      firstValue: '',
    );
    if (values == null || values.first.isEmpty) return;
    await _perform(() async {
      await _repository.createTrailer(
        trailerName: values.first,
        defaultRun: false,
        currentLocation: '',
      );
    }, successMessage: 'Trailer added.');
  }

  Future<void> _editTractor(TractorUnit? unit) async {
    final values = await _showForm(
      title: unit == null ? 'Add tractor unit' : 'Edit tractor unit',
      firstLabel: 'Registration',
      firstValue: unit?.registration ?? '',
      secondLabel: 'Current status',
      secondValue: unit?.status ?? 'Available',
    );
    if (values == null || values.first.isEmpty || values[1].isEmpty) return;
    await _perform(
      () async {
        if (unit == null) {
          await _repository.createTractorUnit(
            registration: values.first,
            status: values[1],
          );
        } else {
          await _repository.updateTractorUnit(
            tractorUnitId: unit.id,
            registration: values.first,
            status: values[1],
            changedAt: DateTime.now(),
          );
        }
      },
      successMessage: unit == null
          ? 'Tractor unit added.'
          : 'Tractor unit updated.',
    );
  }

  Future<void> _changePallets(String action) async {
    final ids = _selectedPalletIds.toList();
    if (ids.isEmpty) return;
    final approved = await _confirm(
      '$action ${ids.length == 1 ? 'pallet' : 'pallets'}?',
      action == 'Delete'
          ? 'The selected pallet records will be removed from active use but kept in history.'
          : 'The selected pallet records will be archived and remain restorable.',
    );
    if (!approved) return;
    await _perform(
      () async {
        switch (action) {
          case 'Delete':
            await _repository.deletePallets(ids);
            break;
          case 'Archive':
            await _repository.archivePallets(ids);
            break;
        }
      },
      successMessage:
          '${ids.length} pallet(s) ${action == 'Delete' ? 'deleted' : 'archived'}.',
    );
  }

  Future<void> _showPalletHistory(int palletId) async {
    try {
      final events = await _repository.getPalletHistory(palletId);
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text('Pallet $palletId history'),
          content: SizedBox(
            width: 420,
            child: events.isEmpty
                ? const Text('No history recorded.')
                : ListView(
                    shrinkWrap: true,
                    children: events
                        .map(
                          (event) => ListTile(
                            contentPadding: EdgeInsets.zero,
                            title: Text(event.eventType.replaceAll('_', ' ')),
                            subtitle: Text(
                              '${event.occurredAt.toLocal()}\n'
                              'Status: ${event.palletStatus}\n'
                              'Trailer: ${event.trailerName} '
                              '(#${event.trailerId ?? '—'})\n'
                              'Tractor: ${event.tractorRegistration ?? 'None'}',
                            ),
                            isThreeLine: true,
                          ),
                        )
                        .toList(),
                  ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Close'),
            ),
          ],
        ),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not load pallet history: $error')),
      );
    }
  }

  @override
  Widget build(BuildContext context) => DefaultTabController(
    length: 3,
    child: Scaffold(
      appBar: AppBar(
        title: const Text('Fleet & History'),
        actions: [
          IconButton(
            key: const Key('historical-records-toggle'),
            tooltip: _showHistorical ? 'Show active records' : 'Show history',
            onPressed: () => setState(() {
              _showHistorical = !_showHistorical;
              _selectedPalletIds.clear();
            }),
            icon: Icon(_showHistorical ? Icons.inventory_2 : Icons.history),
          ),
        ],
        bottom: const TabBar(
          tabs: [
            Tab(text: 'Trailers'),
            Tab(text: 'Pallets'),
            Tab(text: 'Tractors'),
          ],
        ),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _loadError != null
          ? Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text('Could not load fleet records: $_loadError'),
                  const SizedBox(height: 8),
                  OutlinedButton(onPressed: _load, child: const Text('Retry')),
                ],
              ),
            )
          : TabBarView(
              children: [_buildTrailers(), _buildPallets(), _buildTractors()],
            ),
    ),
  );

  Widget _buildTrailers() {
    final trailers = _visibleTrailers;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        if (!_showHistorical)
          Align(
            alignment: Alignment.centerRight,
            child: FilledButton.icon(
              key: const Key('add-trailer-button'),
              onPressed: _createTrailer,
              icon: const Icon(Icons.add),
              label: const Text('Add trailer'),
            ),
          ),
        if (trailers.isEmpty)
          Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text(
                _showHistorical ? 'No historical trailers.' : 'No trailers.',
              ),
            ),
          ),
        ...trailers.map(
          (trailer) => Card(
            child: Column(
              children: [
                ListTile(
                  title: Text(trailer.trailerName),
                  subtitle: Text(
                    'Trailer ID: ${trailer.id}'
                    '${trailer.isDeleted ? ' · Deleted' : ''}'
                    '${trailer.isArchived ? ' · Archived' : ''}',
                  ),
                ),
                if (!_showHistorical)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: DropdownButtonFormField<int?>(
                      key: Key('trailer-tractor-${trailer.id}'),
                      value: trailer.tractorUnitId,
                      decoration: const InputDecoration(
                        labelText: 'Assigned tractor unit',
                      ),
                      items: [
                        const DropdownMenuItem<int?>(
                          value: null,
                          child: Text('No tractor assigned'),
                        ),
                        ..._tractorUnits
                            .where(
                              (unit) => !unit.isArchived && !unit.isDeleted,
                            )
                            .map(
                              (unit) => DropdownMenuItem<int?>(
                                value: unit.id,
                                child: Text(unit.registration),
                              ),
                            ),
                      ],
                      onChanged: (id) => _perform(
                        () => _repository.setTrailerTractorUnit(
                          trailerId: trailer.id,
                          tractorUnitId: id,
                          changedAt: DateTime.now(),
                        ),
                        successMessage: 'Tractor assignment updated.',
                      ),
                    ),
                  ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: OverflowBar(
                    alignment: MainAxisAlignment.end,
                    children: _showHistorical
                        ? [
                            TextButton.icon(
                              onPressed: () => _perform(
                                () => _repository.restoreTrailer(trailer.id),
                                successMessage: 'Trailer restored.',
                              ),
                              icon: const Icon(Icons.restore),
                              label: const Text('Restore'),
                            ),
                          ]
                        : [
                            TextButton.icon(
                              onPressed: () => _perform(
                                () => _repository.archiveTrailer(trailer.id),
                                successMessage: 'Trailer archived.',
                              ),
                              icon: const Icon(Icons.archive_outlined),
                              label: const Text('Archive'),
                            ),
                            TextButton.icon(
                              onPressed: () async {
                                if (await _confirm(
                                  'Delete trailer?',
                                  'The trailer will be removed from active use. Its pallets and history will be retained.',
                                )) {
                                  await _perform(
                                    () => _repository.deleteTrailer(trailer.id),
                                    successMessage: 'Trailer deleted.',
                                  );
                                }
                              },
                              icon: const Icon(Icons.delete_outline),
                              label: const Text('Delete'),
                            ),
                          ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildPallets() {
    final pallets = _visiblePallets;
    return Column(
      children: [
        if (!_showHistorical && _selectedPalletIds.isNotEmpty)
          Wrap(
            spacing: 8,
            children: [
              TextButton.icon(
                onPressed: () => _changePallets('Archive'),
                icon: const Icon(Icons.archive_outlined),
                label: Text('Archive (${_selectedPalletIds.length})'),
              ),
              TextButton.icon(
                onPressed: () => _changePallets('Delete'),
                icon: const Icon(Icons.delete_outline),
                label: Text('Delete (${_selectedPalletIds.length})'),
              ),
            ],
          ),
        Expanded(
          child: pallets.isEmpty
              ? Center(
                  child: Text(
                    _showHistorical ? 'No historical pallets.' : 'No pallets.',
                  ),
                )
              : ListView.builder(
                  padding: const EdgeInsets.all(12),
                  itemCount: pallets.length,
                  itemBuilder: (context, index) {
                    final item = pallets[index];
                    final pallet = item.pallet;
                    final inactive =
                        pallet.isArchived ||
                        pallet.isDeleted ||
                        item.isTrailerInactive;
                    return Card(
                      child: ListTile(
                        leading: _showHistorical
                            ? null
                            : Checkbox(
                                key: Key('select-pallet-${pallet.palletId}'),
                                value: _selectedPalletIds.contains(
                                  pallet.palletId,
                                ),
                                onChanged: (selected) => setState(() {
                                  if (selected == true) {
                                    _selectedPalletIds.add(pallet.palletId);
                                  } else {
                                    _selectedPalletIds.remove(pallet.palletId);
                                  }
                                }),
                              ),
                        title: Text(
                          'Pallet ${pallet.palletId} · ${pallet.status}',
                        ),
                        subtitle: Text(
                          '${item.trailerName} · ${item.address}'
                          '${pallet.isDeleted ? ' · Deleted' : ''}'
                          '${pallet.isArchived ? ' · Archived' : ''}'
                          '${item.isTrailerInactive ? ' · Trailer inactive' : ''}',
                        ),
                        isThreeLine: true,
                        trailing: Wrap(
                          spacing: 4,
                          children: [
                            IconButton(
                              key: Key('pallet-history-${pallet.palletId}'),
                              tooltip: 'View pallet history',
                              onPressed: () =>
                                  _showPalletHistory(pallet.palletId),
                              icon: const Icon(Icons.history),
                            ),
                            if (_showHistorical && inactive)
                              IconButton(
                                tooltip: 'Restore pallet',
                                onPressed: () => _perform(
                                  () => _repository.restorePallets([
                                    pallet.palletId,
                                  ]),
                                  successMessage: 'Pallet restored.',
                                ),
                                icon: const Icon(Icons.restore),
                              ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }

  Widget _buildTractors() {
    final units = _visibleTractorUnits;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        if (!_showHistorical)
          Align(
            alignment: Alignment.centerRight,
            child: FilledButton.icon(
              key: const Key('add-tractor-button'),
              onPressed: () => _editTractor(null),
              icon: const Icon(Icons.add),
              label: const Text('Add tractor unit'),
            ),
          ),
        if (units.isEmpty)
          Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text(
                _showHistorical
                    ? 'No historical tractor units.'
                    : 'No tractor units.',
              ),
            ),
          ),
        ...units.map(
          (unit) => Card(
            child: ListTile(
              title: Text(unit.registration),
              subtitle: Text(
                'Status: ${unit.status}'
                '${unit.isDeleted ? ' · Deleted' : ''}'
                '${unit.isArchived ? ' · Archived' : ''}',
              ),
              trailing: _showHistorical
                  ? IconButton(
                      tooltip: 'Restore tractor unit',
                      onPressed: () => _perform(
                        () => _repository.restoreTractorUnit(unit.id),
                        successMessage: 'Tractor unit restored.',
                      ),
                      icon: const Icon(Icons.restore),
                    )
                  : PopupMenuButton<String>(
                      onSelected: (action) async {
                        if (action == 'edit') {
                          await _editTractor(unit);
                          return;
                        }
                        final isDelete = action == 'delete';
                        if (await _confirm(
                          isDelete
                              ? 'Delete tractor unit?'
                              : 'Archive tractor unit?',
                          'It will be removed from active use and can be restored from history.',
                        )) {
                          await _perform(
                            () => isDelete
                                ? _repository.deleteTractorUnit(unit.id)
                                : _repository.archiveTractorUnit(unit.id),
                            successMessage: isDelete
                                ? 'Tractor unit deleted.'
                                : 'Tractor unit archived.',
                          );
                        }
                      },
                      itemBuilder: (context) => const [
                        PopupMenuItem(value: 'edit', child: Text('Edit')),
                        PopupMenuItem(value: 'archive', child: Text('Archive')),
                        PopupMenuItem(value: 'delete', child: Text('Delete')),
                      ],
                    ),
            ),
          ),
        ),
      ],
    );
  }
}

class _FleetFormDialog extends StatefulWidget {
  const _FleetFormDialog({
    required this.title,
    required this.firstLabel,
    required this.firstValue,
    required this.secondLabel,
    required this.secondValue,
  });

  final String title;
  final String firstLabel;
  final String firstValue;
  final String? secondLabel;
  final String secondValue;

  @override
  State<_FleetFormDialog> createState() => _FleetFormDialogState();
}

class _FleetFormDialogState extends State<_FleetFormDialog> {
  late final TextEditingController _firstController;
  late final TextEditingController _secondController;

  @override
  void initState() {
    super.initState();
    _firstController = TextEditingController(text: widget.firstValue);
    _secondController = TextEditingController(text: widget.secondValue);
  }

  @override
  void dispose() {
    _firstController.dispose();
    _secondController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.title),
    content: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        TextField(
          controller: _firstController,
          autofocus: true,
          decoration: InputDecoration(labelText: widget.firstLabel),
        ),
        if (widget.secondLabel != null)
          TextField(
            controller: _secondController,
            decoration: InputDecoration(labelText: widget.secondLabel),
          ),
      ],
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      FilledButton(
        onPressed: () => Navigator.pop(context, [
          _firstController.text.trim(),
          _secondController.text.trim(),
        ]),
        child: const Text('Save'),
      ),
    ],
  );
}
