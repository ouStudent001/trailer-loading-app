import 'package:flutter/material.dart';
import 'package:trailer_loading_app/database/app_repository.dart';
import 'package:trailer_loading_app/database/database_helper.dart';
import 'package:trailer_loading_app/screens/delivery_stops_screen.dart';
import 'package:trailer_loading_app/screens/fleet_history_screen.dart';
import 'package:trailer_loading_app/screens/pallet_layout_screen.dart';
import 'package:trailer_loading_app/screens/rollover_screen.dart';
import 'package:trailer_loading_app/screens/trailer_selection_screen.dart';

abstract final class AppRoutes {
  static const trailerSelection = '/';
  static const deliveryStops = '/delivery-stops';
  static const palletLayout = '/pallet-layout';
  static const rollover = '/rollover';
  static const fleetHistory = '/fleet-history';
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await DatabaseHelper.instance.initialize();
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({this.repository, super.key});

  final AppRepository? repository;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Trailer Loading',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.blue),
        useMaterial3: true,
      ),
      initialRoute: AppRoutes.trailerSelection,
      onGenerateRoute: (settings) =>
          _onGenerateRoute(settings, repository: repository),
    );
  }
}

Route<dynamic> _onGenerateRoute(
  RouteSettings settings, {
  AppRepository? repository,
}) {
  switch (settings.name) {
    case AppRoutes.trailerSelection:
      return MaterialPageRoute<void>(
        builder: (context) => TrailerSelectionScreen(
          repository: repository,
          onProceed: (trailerId) => Navigator.of(
            context,
          ).pushNamed(AppRoutes.deliveryStops, arguments: trailerId),
        ),
        settings: settings,
      );
    case AppRoutes.deliveryStops:
      final trailerId = settings.arguments;
      if (trailerId is! int) {
        throw ArgumentError(
          'The ${AppRoutes.deliveryStops} route requires an integer trailerId.',
        );
      }
      return MaterialPageRoute<void>(
        builder: (_) =>
            DeliveryStopsScreen(trailerId: trailerId, repository: repository),
        settings: settings,
      );
    case AppRoutes.rollover:
      return MaterialPageRoute<void>(
        builder: (_) => RolloverScreen(repository: repository),
        settings: settings,
      );
    case AppRoutes.fleetHistory:
      return MaterialPageRoute<void>(
        builder: (_) => FleetHistoryScreen(repository: repository),
        settings: settings,
      );
    case AppRoutes.palletLayout:
      final trailerId = settings.arguments;
      if (trailerId is! int) {
        throw ArgumentError(
          'The ${AppRoutes.palletLayout} route requires an integer trailerId.',
        );
      }
      return MaterialPageRoute<void>(
        builder: (_) =>
            PalletLayoutScreen(trailerId: trailerId, repository: repository),
        settings: settings,
      );
    default:
      throw ArgumentError('Unknown route: ${settings.name}');
  }
}
