import 'package:flutter/material.dart';
import 'package:trailer_loading_app/database/app_repository.dart';
import 'package:trailer_loading_app/database/database_helper.dart';
import 'package:trailer_loading_app/models/app_models.dart';

class RolloverScreen extends StatefulWidget {
  const RolloverScreen({this.repository, super.key});

  final AppRepository? repository;

  @override
  State<RolloverScreen> createState() => _RolloverScreenState();
}

class _RolloverScreenState extends State<RolloverScreen> {
  final Set<int> _selectedPalletIds = {};
  final TextEditingController _newTrailerNameController =
      TextEditingController();
  final TextEditingController _newTrailerLocationController =
      TextEditingController();
  final TextEditingController _createTrailerNameController =
      TextEditingController();
  final TextEditingController _createTrailerLocationController =
      TextEditingController();
  final TextEditingController _palletIdController = TextEditingController();
  final TextEditingController _palletAddressController =
      TextEditingController();

  List<PalletWithTrailer> _leftoverPallets = [];
  List<Trailer> _trailers = [];
  int? _targetTrailerId;
  int? _palletTrailerId;
  bool _createNewTrailer = false;
  bool _newTrailerDefaultRun = false;
  bool _createdTrailerDefaultRun = false;
  String _newPalletStatus = 'Undelivered';
  bool _isLoading = true;
  bool _isSaving = false;
  bool _isCreatingTrailer = false;
  bool _isAddingPallet = false;
  Object? _loadError;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  @override
  void dispose() {
    _newTrailerNameController.dispose();
    _newTrailerLocationController.dispose();
    _createTrailerNameController.dispose();
    _createTrailerLocationController.dispose();
    _palletIdController.dispose();
    _palletAddressController.dispose();
    super.dispose();
  }

  Future<void> _loadData() async {
    setState(() {
      _isLoading = true;
      _loadError = null;
    });

    try {
      final repository = widget.repository ?? DatabaseHelper.instance;
      final results = await Future.wait<Object>([
        repository.getLeftoverPallets(),
        repository.getTrailers(),
      ]);
      if (!mounted) return;
      setState(() {
        _leftoverPallets = filterRolloverPool(
          results[0] as List<PalletWithTrailer>,
        );
        _trailers = results[1] as List<Trailer>;
        if (_targetTrailerId == null && _trailers.isNotEmpty) {
          _targetTrailerId = _trailers.first.id;
        }
        if (_palletTrailerId == null && _trailers.isNotEmpty) {
          _palletTrailerId = _trailers.first.id;
        }
        if (_targetTrailerId != null &&
            !_trailers.any((trailer) => trailer.id == _targetTrailerId)) {
          _targetTrailerId = null;
        }
        if (_palletTrailerId != null &&
            !_trailers.any((trailer) => trailer.id == _palletTrailerId)) {
          _palletTrailerId = null;
        }
        _selectedPalletIds.removeWhere(
          (id) => !_leftoverPallets.any((item) => item.pallet.palletId == id),
        );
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

  Future<void> _confirmRollover() async {
    if (_selectedPalletIds.isEmpty) return;

    final trailerName = _newTrailerNameController.text.trim();
    if (_createNewTrailer && trailerName.isEmpty) {
      _showValidationMessage('Enter a name for the new trailer.');
      return;
    }
    if (!_createNewTrailer && _targetTrailerId == null) {
      _showValidationMessage('Select a destination trailer.');
      return;
    }

    setState(() => _isSaving = true);
    try {
      final targetTrailerId =
          await (widget.repository ?? DatabaseHelper.instance).rolloverPallets(
            palletIds: _selectedPalletIds.toList(),
            targetTrailerId: _createNewTrailer ? null : _targetTrailerId,
            newTrailerName: _createNewTrailer ? trailerName : null,
            newTrailerDefaultRun: _newTrailerDefaultRun,
            newTrailerLocation: _newTrailerLocationController.text.trim(),
            lastUpdatedDate: DateTime.now(),
          );
      if (!mounted) return;

      setState(() {
        _selectedPalletIds.clear();
        _isSaving = false;
        _createNewTrailer = false;
        _targetTrailerId = targetTrailerId;
        _newTrailerNameController.clear();
        _newTrailerLocationController.clear();
        _newTrailerDefaultRun = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Pallets rolled over to trailer $targetTrailerId.'),
        ),
      );
      await _loadData();
    } catch (error) {
      if (!mounted) return;
      setState(() => _isSaving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not confirm rollover: $error')),
      );
    }
  }

  Future<void> _createTrailer() async {
    final name = _createTrailerNameController.text.trim();
    if (name.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Enter a name for the new trailer.')),
      );
      return;
    }

    setState(() => _isCreatingTrailer = true);
    try {
      final repository = widget.repository ?? DatabaseHelper.instance;
      final id = await repository.createTrailer(
        trailerName: name,
        defaultRun: _createdTrailerDefaultRun,
        currentLocation: _createTrailerLocationController.text.trim(),
      );
      final trailers = await repository.getTrailers();
      if (!mounted) return;
      setState(() {
        _trailers = trailers;
        _palletTrailerId = id;
        _targetTrailerId = id;
        _createTrailerNameController.clear();
        _createTrailerLocationController.clear();
        _createdTrailerDefaultRun = false;
        _isCreatingTrailer = false;
      });
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Trailer $name created.')));
    } catch (error) {
      if (!mounted) return;
      setState(() => _isCreatingTrailer = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not create trailer: $error')),
      );
    }
  }

  Future<void> _addPallet() async {
    final palletId = int.tryParse(_palletIdController.text.trim());
    final address = _palletAddressController.text.trim();
    if (_palletTrailerId == null) {
      _showValidationMessage('Create or select a trailer first.');
      return;
    }
    if (palletId == null || palletId <= 0) {
      _showValidationMessage('Enter a positive numeric pallet ID.');
      return;
    }
    if (address.isEmpty) {
      _showValidationMessage('Enter a delivery stop address.');
      return;
    }

    setState(() => _isAddingPallet = true);
    try {
      final repository = widget.repository ?? DatabaseHelper.instance;
      await repository.createPallet(
        trailerId: _palletTrailerId!,
        palletId: palletId,
        address: address,
        status: _newPalletStatus.toLowerCase(),
        lastUpdatedDate: DateTime.now(),
      );
      final leftoverPallets = await repository.getLeftoverPallets();
      if (!mounted) return;
      setState(() {
        _leftoverPallets = filterRolloverPool(leftoverPallets);
        _selectedPalletIds.remove(palletId);
        _palletIdController.clear();
        _palletAddressController.clear();
        _newPalletStatus = 'Undelivered';
        _isAddingPallet = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Pallet $palletId added to the trailer.')),
      );
    } catch (error) {
      if (!mounted) return;
      setState(() => _isAddingPallet = false);
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Could not add pallet: $error')));
    }
  }

  void _showValidationMessage(String message) {
    final messenger = ScaffoldMessenger.of(context);
    messenger.removeCurrentSnackBar();
    messenger.showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Rollover Leftover Pallets')),
      body: _buildBody(),
      bottomNavigationBar: _isLoading || _loadError != null
          ? null
          : SafeArea(
              minimum: const EdgeInsets.all(16),
              child: FilledButton(
                onPressed: _isSaving || _selectedPalletIds.isEmpty
                    ? null
                    : _confirmRollover,
                child: _isSaving
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Text('Confirm Rollover'),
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
            Text('Could not load rollover data: $_loadError'),
            const SizedBox(height: 8),
            OutlinedButton(onPressed: _loadData, child: const Text('Retry')),
          ],
        ),
      );
    }

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        ExpansionTile(
          key: const ValueKey<String>('create-trailer-panel'),
          title: const Text('Create a trailer'),
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              child: Column(
                children: [
                  TextField(
                    key: const Key('create-trailer-name'),
                    controller: _createTrailerNameController,
                    decoration: const InputDecoration(
                      labelText: 'New trailer name',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    key: const Key('create-trailer-location'),
                    controller: _createTrailerLocationController,
                    decoration: const InputDecoration(
                      labelText: 'Current location',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  SwitchListTile(
                    key: const Key('created-trailer-default-run'),
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Default run'),
                    value: _createdTrailerDefaultRun,
                    onChanged: _isCreatingTrailer
                        ? null
                        : (value) =>
                              setState(() => _createdTrailerDefaultRun = value),
                  ),
                  OutlinedButton(
                    onPressed: _isCreatingTrailer ? null : _createTrailer,
                    child: _isCreatingTrailer
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Text('Create Trailer'),
                  ),
                ],
              ),
            ),
          ],
        ),
        ExpansionTile(
          key: const ValueKey<String>('add-pallet-panel'),
          title: const Text('Add a pallet'),
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              child: Column(
                children: [
                  DropdownButtonFormField<int>(
                    key: const Key('pallet-trailer'),
                    value: _palletTrailerId,
                    decoration: const InputDecoration(
                      labelText: 'Trailer for pallet',
                      border: OutlineInputBorder(),
                    ),
                    items: _trailers
                        .map(
                          (trailer) => DropdownMenuItem(
                            value: trailer.id,
                            child: Text(trailer.trailerName),
                          ),
                        )
                        .toList(),
                    onChanged: _trailers.isEmpty || _isAddingPallet
                        ? null
                        : (trailerId) =>
                              setState(() => _palletTrailerId = trailerId),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    key: const Key('pallet-id'),
                    controller: _palletIdController,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Pallet ID',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    key: const Key('pallet-address'),
                    controller: _palletAddressController,
                    decoration: const InputDecoration(
                      labelText: 'Delivery stop address',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    value: _newPalletStatus,
                    decoration: const InputDecoration(
                      labelText: 'Pallet status',
                      border: OutlineInputBorder(),
                    ),
                    items: const ['Undelivered', 'Returned', 'Delivered']
                        .map(
                          (status) => DropdownMenuItem(
                            value: status,
                            child: Text(status),
                          ),
                        )
                        .toList(),
                    onChanged: _isAddingPallet
                        ? null
                        : (status) {
                            if (status != null) {
                              setState(() => _newPalletStatus = status);
                            }
                          },
                  ),
                  const SizedBox(height: 12),
                  OutlinedButton(
                    key: const Key('add-pallet-button'),
                    onPressed: _isAddingPallet ? null : _addPallet,
                    child: _isAddingPallet
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Text('Add Pallet'),
                  ),
                ],
              ),
            ),
          ],
        ),
        const Divider(height: 32),
        Text(
          'Select leftover pallets',
          style: Theme.of(context).textTheme.titleLarge,
        ),
        const SizedBox(height: 8),
        if (_leftoverPallets.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 24),
            child: Center(child: Text('No returned or undelivered pallets.')),
          )
        else
          ..._leftoverPallets.map(_buildPalletCheckbox),
        const Divider(height: 32),
        Text('Destination', style: Theme.of(context).textTheme.titleLarge),
        RadioListTile<bool>(
          contentPadding: EdgeInsets.zero,
          title: const Text('Existing trailer'),
          value: false,
          groupValue: _createNewTrailer,
          onChanged: (value) {
            if (value != null) setState(() => _createNewTrailer = value);
          },
        ),
        if (!_createNewTrailer)
          DropdownButtonFormField<int>(
            value: _targetTrailerId,
            decoration: const InputDecoration(
              labelText: 'Target trailer',
              border: OutlineInputBorder(),
            ),
            items: _trailers
                .map(
                  (trailer) => DropdownMenuItem(
                    value: trailer.id,
                    child: Text(trailer.trailerName),
                  ),
                )
                .toList(),
            onChanged: _trailers.isEmpty
                ? null
                : (trailerId) => setState(() => _targetTrailerId = trailerId),
          ),
        RadioListTile<bool>(
          key: const Key('rollover-create-trailer-option'),
          contentPadding: EdgeInsets.zero,
          title: const Text('Create a new trailer'),
          value: true,
          groupValue: _createNewTrailer,
          onChanged: (value) {
            if (value != null) setState(() => _createNewTrailer = value);
          },
        ),
        if (_createNewTrailer) ...[
          TextField(
            key: const Key('rollover-trailer-name'),
            controller: _newTrailerNameController,
            decoration: const InputDecoration(
              labelText: 'New trailer name',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            key: const Key('rollover-trailer-location'),
            controller: _newTrailerLocationController,
            decoration: const InputDecoration(
              labelText: 'Current location',
              border: OutlineInputBorder(),
            ),
          ),
          SwitchListTile(
            key: const Key('rollover-default-run'),
            contentPadding: EdgeInsets.zero,
            title: const Text('Default run'),
            value: _newTrailerDefaultRun,
            onChanged: (value) => setState(() => _newTrailerDefaultRun = value),
          ),
        ],
      ],
    );
  }

  Widget _buildPalletCheckbox(PalletWithTrailer item) {
    final pallet = item.pallet;
    return CheckboxListTile(
      contentPadding: EdgeInsets.zero,
      value: _selectedPalletIds.contains(pallet.palletId),
      title: Text('Pallet ${pallet.palletId} - ${pallet.status}'),
      subtitle: Text(
        '${item.address}\n${item.trailerName} '
        '(updated ${pallet.lastUpdatedDate.toLocal()})',
      ),
      isThreeLine: true,
      onChanged: (selected) {
        setState(() {
          if (selected ?? false) {
            _selectedPalletIds.add(pallet.palletId);
          } else {
            _selectedPalletIds.remove(pallet.palletId);
          }
        });
      },
    );
  }
}
