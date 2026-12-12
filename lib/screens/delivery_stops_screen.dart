import 'package:flutter/material.dart';
import 'package:trailer_loading_app/database/app_repository.dart';
import 'package:trailer_loading_app/database/database_helper.dart';
import 'package:trailer_loading_app/models/app_models.dart';

class DeliveryStopsScreen extends StatefulWidget {
  const DeliveryStopsScreen({
    required this.trailerId,
    this.repository,
    super.key,
  });

  final int trailerId;
  final AppRepository? repository;

  @override
  State<DeliveryStopsScreen> createState() => _DeliveryStopsScreenState();
}

class _DeliveryStopsScreenState extends State<DeliveryStopsScreen> {
  static const List<String> _statuses = [
    'Delivered',
    'Undelivered',
    'Returned',
  ];

  List<DeliveryStopWithPallets> _stops = [];
  bool _isLoading = true;
  Object? _loadError;
  final Set<int> _updatingPalletIds = {};

  @override
  void initState() {
    super.initState();
    _loadStops();
  }

  Future<void> _loadStops() async {
    setState(() {
      _isLoading = true;
      _loadError = null;
    });

    try {
      final stops = await (widget.repository ?? DatabaseHelper.instance)
          .getDeliveryStopsWithPallets(widget.trailerId);
      if (!mounted) return;
      setState(() {
        _stops = stops;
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

  Future<void> _updatePalletStatus(Pallet pallet, String status) async {
    setState(() => _updatingPalletIds.add(pallet.palletId));

    try {
      await (widget.repository ?? DatabaseHelper.instance).updatePalletStatus(
        palletId: pallet.palletId,
        status: status,
        lastUpdatedDate: DateTime.now(),
      );
      if (!mounted) return;
      setState(() {
        for (final stop in _stops) {
          final index = stop.pallets.indexWhere(
            (item) => item.palletId == pallet.palletId,
          );
          if (index != -1) {
            stop.pallets[index] = Pallet(
              palletId: pallet.palletId,
              stopId: pallet.stopId,
              status: status,
              lastUpdatedDate: DateTime.now(),
              side: pallet.side,
              position: pallet.position,
              stackLevel: pallet.stackLevel,
              palletNumber: pallet.palletNumber,
            );
            break;
          }
        }
      });
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not update pallet status: $error')),
      );
    } finally {
      if (mounted) {
        setState(() => _updatingPalletIds.remove(pallet.palletId));
      }
    }
  }

  String _displayStatus(String status) {
    return switch (status.toLowerCase()) {
      'delivered' => 'Delivered',
      'returned' => 'Returned',
      _ => 'Undelivered',
    };
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('Delivery Stops - Trailer ${widget.trailerId}'),
        actions: [
          IconButton(
            tooltip: 'Arrange pallet layout',
            onPressed: () => Navigator.pushNamed(
              context,
              '/pallet-layout',
              arguments: widget.trailerId,
            ),
            icon: const Icon(Icons.view_quilt),
          ),
          IconButton(
            tooltip: 'Manage leftover pallets',
            onPressed: () => Navigator.pushNamed(context, '/rollover'),
            icon: const Icon(Icons.swap_horiz),
          ),
        ],
      ),
      body: _buildBody(),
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
            Text('Could not load delivery stops: $_loadError'),
            const SizedBox(height: 8),
            OutlinedButton(onPressed: _loadStops, child: const Text('Retry')),
          ],
        ),
      );
    }
    if (_stops.isEmpty) {
      return const Center(child: Text('No delivery stops for this trailer.'));
    }

    return ListView.builder(
      padding: const EdgeInsets.all(12),
      itemCount: _stops.length,
      itemBuilder: (context, index) {
        final stop = _stops[index];
        return Card(
          child: ExpansionTile(
            key: PageStorageKey<int>(stop.stop.stopId),
            title: Text(stop.stop.address),
            subtitle: Text('${stop.pallets.length} pallets'),
            children: stop.pallets.isEmpty
                ? [const ListTile(title: Text('No pallets at this stop.'))]
                : stop.pallets.map(_buildPalletTile).toList(),
          ),
        );
      },
    );
  }

  Widget _buildPalletTile(Pallet pallet) {
    final isUpdating = _updatingPalletIds.contains(pallet.palletId);
    return ListTile(
      title: Text('Pallet ${pallet.palletId}'),
      subtitle: Text(
        isUpdating
            ? 'Updating...'
            : 'Last updated: ${pallet.lastUpdatedDate.toLocal()}',
      ),
      trailing: DropdownButton<String>(
        value: _displayStatus(pallet.status),
        items: _statuses
            .map(
              (status) => DropdownMenuItem(value: status, child: Text(status)),
            )
            .toList(),
        onChanged: isUpdating
            ? null
            : (status) {
                if (status != null) _updatePalletStatus(pallet, status);
              },
      ),
    );
  }
}
