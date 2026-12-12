import 'package:flutter/material.dart';
import 'package:trailer_loading_app/database/app_repository.dart';
import 'package:trailer_loading_app/database/database_helper.dart';
import 'package:trailer_loading_app/models/app_models.dart';

class PalletLayoutScreen extends StatefulWidget {
  const PalletLayoutScreen({
    required this.trailerId,
    this.repository,
    super.key,
  });

  final int trailerId;
  final AppRepository? repository;

  @override
  State<PalletLayoutScreen> createState() => _PalletLayoutScreenState();
}

class _PalletLayoutScreenState extends State<PalletLayoutScreen> {
  static const _sides = ['Driver Side', 'Passenger Side'];
  static const _positions = ['Bulkhead', 'Belly', 'Tail'];

  List<Pallet> _pallets = [];
  bool _isLoading = true;
  bool _isSaving = false;
  Object? _loadError;

  AppRepository get _repository => widget.repository ?? DatabaseHelper.instance;

  @override
  void initState() {
    super.initState();
    _loadPallets();
  }

  Future<void> _loadPallets() async {
    setState(() {
      _isLoading = true;
      _loadError = null;
    });

    try {
      final stops = await _repository.getDeliveryStopsWithPallets(
        widget.trailerId,
      );
      final pallets = Pallet.orderForLoading(
        stops.expand((stop) => stop.pallets),
      );
      if (!mounted) return;
      setState(() {
        _pallets = pallets;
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

  void _replacePallet(Pallet updatedPallet) {
    setState(() {
      final index = _pallets.indexWhere(
        (pallet) => pallet.palletId == updatedPallet.palletId,
      );
      _pallets[index] = updatedPallet;
    });
  }

  void _movePallet(int index, int offset) {
    final targetIndex = index + offset;
    if (targetIndex < 0 || targetIndex >= _pallets.length) return;

    setState(() {
      final pallet = _pallets.removeAt(index);
      _pallets.insert(targetIndex, pallet);
      for (var palletIndex = 0; palletIndex < _pallets.length; palletIndex++) {
        final item = _pallets[palletIndex];
        _pallets[palletIndex] = Pallet(
          palletId: item.palletId,
          stopId: item.stopId,
          status: item.status,
          lastUpdatedDate: item.lastUpdatedDate,
          side: item.side,
          position: item.position,
          stackLevel: item.stackLevel,
          palletNumber: palletIndex + 1,
        );
      }
    });
  }

  Future<void> _saveLayout() async {
    setState(() => _isSaving = true);
    try {
      for (final pallet in _pallets) {
        await _repository.updatePalletLayout(
          palletId: pallet.palletId,
          side: pallet.side,
          position: pallet.position,
          stackLevel: pallet.stackLevel,
          palletNumber: pallet.palletNumber,
        );
      }
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Pallet layout saved.')));
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not save pallet layout: $error')),
      );
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('Pallet Layout - Trailer ${widget.trailerId}'),
      ),
      body: _buildBody(),
      bottomNavigationBar: _isLoading || _loadError != null
          ? null
          : SafeArea(
              minimum: const EdgeInsets.all(12),
              child: FilledButton.icon(
                onPressed: _isSaving ? null : _saveLayout,
                icon: _isSaving
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.save),
                label: Text(_isSaving ? 'Saving...' : 'Save Layout'),
              ),
            ),
    );
  }

  Widget _buildBody() {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_loadError != null) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('Could not load pallet layout: $_loadError'),
            const SizedBox(height: 8),
            OutlinedButton(onPressed: _loadPallets, child: const Text('Retry')),
          ],
        ),
      );
    }
    if (_pallets.isEmpty) {
      return const Center(child: Text('No pallets to arrange.'));
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 4),
      children: [
        const Padding(
          padding: EdgeInsets.only(bottom: 8),
          child: Text(
            'Load sequence 1 is loaded first; the highest number unloads first (LIFO).',
          ),
        ),
        for (var index = 0; index < _pallets.length; index++)
          _buildPalletCard(index),
      ],
    );
  }

  Widget _buildPalletCard(int index) {
    final pallet = _pallets[index];
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Load #${pallet.palletNumber} · Pallet ${pallet.palletId}',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
                IconButton(
                  tooltip: 'Move earlier in loading sequence',
                  onPressed: _isSaving || index == 0
                      ? null
                      : () => _movePallet(index, -1),
                  icon: const Icon(Icons.arrow_upward),
                ),
                IconButton(
                  tooltip: 'Move later in loading sequence',
                  onPressed: _isSaving || index == _pallets.length - 1
                      ? null
                      : () => _movePallet(index, 1),
                  icon: const Icon(Icons.arrow_downward),
                ),
              ],
            ),
            DropdownButtonFormField<String>(
              value: pallet.position,
              decoration: const InputDecoration(labelText: 'Zone'),
              items: _positions
                  .map(
                    (position) => DropdownMenuItem(
                      value: position,
                      child: Text(position),
                    ),
                  )
                  .toList(),
              onChanged: _isSaving
                  ? null
                  : (position) {
                      if (position != null) {
                        _replacePallet(
                          Pallet(
                            palletId: pallet.palletId,
                            stopId: pallet.stopId,
                            status: pallet.status,
                            lastUpdatedDate: pallet.lastUpdatedDate,
                            side: pallet.side,
                            position: position,
                            stackLevel: pallet.stackLevel,
                            palletNumber: pallet.palletNumber,
                          ),
                        );
                      }
                    },
            ),
            DropdownButtonFormField<String>(
              value: pallet.side,
              decoration: const InputDecoration(labelText: 'Trailer side'),
              items: _sides
                  .map(
                    (side) => DropdownMenuItem(value: side, child: Text(side)),
                  )
                  .toList(),
              onChanged: _isSaving
                  ? null
                  : (side) {
                      if (side != null) {
                        _replacePallet(
                          Pallet(
                            palletId: pallet.palletId,
                            stopId: pallet.stopId,
                            status: pallet.status,
                            lastUpdatedDate: pallet.lastUpdatedDate,
                            side: side,
                            position: pallet.position,
                            stackLevel: pallet.stackLevel,
                            palletNumber: pallet.palletNumber,
                          ),
                        );
                      }
                    },
            ),
            DropdownButtonFormField<int>(
              value: pallet.stackLevel ?? 0,
              decoration: const InputDecoration(labelText: 'Stack level'),
              items: [
                const DropdownMenuItem<int>(
                  value: 0,
                  child: Text('Not stacked'),
                ),
                for (var level = 1; level <= _pallets.length; level++)
                  DropdownMenuItem<int>(
                    value: level,
                    child: Text('Level $level'),
                  ),
              ],
              onChanged: _isSaving
                  ? null
                  : (selectedLevel) {
                      _replacePallet(
                        Pallet(
                          palletId: pallet.palletId,
                          stopId: pallet.stopId,
                          status: pallet.status,
                          lastUpdatedDate: pallet.lastUpdatedDate,
                          side: pallet.side,
                          position: pallet.position,
                          stackLevel: selectedLevel == 0 ? null : selectedLevel,
                          palletNumber: pallet.palletNumber,
                        ),
                      );
                    },
            ),
          ],
        ),
      ),
    );
  }
}
