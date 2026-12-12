import 'package:flutter/material.dart';
import 'package:trailer_loading_app/database/app_repository.dart';
import 'package:trailer_loading_app/database/database_helper.dart';
import 'package:trailer_loading_app/models/app_models.dart';

class TrailerSelectionScreen extends StatefulWidget {
  const TrailerSelectionScreen({
    required this.onProceed,
    this.repository,
    super.key,
  });

  final ValueChanged<int> onProceed;
  final AppRepository? repository;

  @override
  State<TrailerSelectionScreen> createState() => _TrailerSelectionScreenState();
}

class _TrailerSelectionScreenState extends State<TrailerSelectionScreen> {
  final TextEditingController _locationController = TextEditingController();

  List<Trailer> _trailers = [];
  List<TractorUnit> _tractorUnits = [];
  Trailer? _selectedTrailer;
  int? _selectedTractorUnitId;
  bool _defaultRun = false;
  bool _isLoading = true;
  bool _isProceeding = false;
  Object? _loadError;

  @override
  void initState() {
    super.initState();
    _loadTrailers();
  }

  @override
  void dispose() {
    _locationController.dispose();
    super.dispose();
  }

  Future<void> _loadTrailers() async {
    setState(() {
      _isLoading = true;
      _loadError = null;
    });

    try {
      final repository = widget.repository ?? DatabaseHelper.instance;
      final trailers = await repository.getTrailers();
      final tractorUnits = await repository.getTractorUnits();
      if (!mounted) return;
      setState(() {
        _trailers = trailers;
        _tractorUnits = tractorUnits;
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

  void _selectTrailer(Trailer trailer) {
    setState(() {
      _selectedTrailer = trailer;
      _selectedTractorUnitId = trailer.tractorUnitId;
      _defaultRun = trailer.defaultRun;
      _locationController.text = trailer.currentLocation;
    });
  }

  Future<void> _proceed() async {
    final trailer = _selectedTrailer;
    if (trailer == null || _isProceeding) return;

    setState(() => _isProceeding = true);
    try {
      final repository = widget.repository ?? DatabaseHelper.instance;
      await repository.updateTrailerSettings(
        trailerId: trailer.id,
        defaultRun: _defaultRun,
        currentLocation: _locationController.text,
      );
      await repository.setTrailerTractorUnit(
        trailerId: trailer.id,
        tractorUnitId: _selectedTractorUnitId,
        changedAt: DateTime.now(),
      );
      if (!mounted) return;
      widget.onProceed(trailer.id);
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not save trailer settings: $error')),
      );
    } finally {
      if (mounted) setState(() => _isProceeding = false);
    }
  }

  Future<void> _openRollover() async {
    await Navigator.pushNamed(context, '/rollover');
    if (mounted) await _loadTrailers();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Select Trailer'),
        actions: [
          IconButton(
            tooltip: 'Manage fleet and history',
            onPressed: () async {
              await Navigator.pushNamed(context, '/fleet-history');
              if (mounted) await _loadTrailers();
            },
            icon: const Icon(Icons.history),
          ),
          IconButton(
            tooltip: 'Manage leftover pallets',
            onPressed: _openRollover,
            icon: const Icon(Icons.swap_horiz),
          ),
        ],
      ),
      body: _buildBody(),
      bottomNavigationBar: SafeArea(
        minimum: const EdgeInsets.all(16),
        child: FilledButton(
          onPressed: _selectedTrailer == null || _isProceeding
              ? null
              : _proceed,
          child: _isProceeding
              ? const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Text('Proceed to Stops'),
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
            Text('Could not load trailers: $_loadError'),
            const SizedBox(height: 8),
            OutlinedButton(
              onPressed: _loadTrailers,
              child: const Text('Retry'),
            ),
          ],
        ),
      );
    }

    if (_trailers.isEmpty) {
      return const Center(child: Text('No trailers available.'));
    }

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text('Choose a trailer', style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 8),
        ..._trailers.map(
          (trailer) => Card(
            child: RadioListTile<Trailer>(
              value: trailer,
              groupValue: _selectedTrailer,
              title: Text(trailer.trailerName),
              subtitle: Text('Trailer ID: ${trailer.id}'),
              onChanged: (selected) {
                if (selected != null) _selectTrailer(selected);
              },
            ),
          ),
        ),
        if (_selectedTrailer != null) ...[
          const SizedBox(height: 16),
          DropdownButtonFormField<int?>(
            key: const Key('selected-trailer-tractor'),
            value: _selectedTractorUnitId,
            decoration: const InputDecoration(
              labelText: 'Assigned tractor unit',
              border: OutlineInputBorder(),
            ),
            items: [
              const DropdownMenuItem<int?>(
                value: null,
                child: Text('No tractor assigned'),
              ),
              ..._tractorUnits.map(
                (unit) => DropdownMenuItem<int?>(
                  value: unit.id,
                  child: Text('${unit.registration} · ${unit.status}'),
                ),
              ),
            ],
            onChanged: (id) => setState(() => _selectedTractorUnitId = id),
          ),
          const SizedBox(height: 12),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Default run'),
            value: _defaultRun,
            onChanged: (value) => setState(() => _defaultRun = value),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _locationController,
            decoration: const InputDecoration(
              labelText: 'Current location',
              border: OutlineInputBorder(),
            ),
          ),
        ],
      ],
    );
  }
}
