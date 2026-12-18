import 'package:health_samsung_scan/app.dart';
import 'package:health_samsung_scan/di/app_dependencies.dart';
import 'package:health_samsung_scan/infrastructure/background/background_sync_runner.dart';
import 'package:material_ui/material_ui.dart';
import 'package:workmanager/workmanager.dart';

@pragma('vm:entry-point')
void callbackDispatcher() {
  Workmanager().executeTask((taskName, inputData) async {
    const runner = BackgroundSyncRunner();
    return runner.execute();
  });
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Workmanager().initialize(callbackDispatcher);
  final dependencies = AppDependencies.createProduction();
  runApp(HealthSamsungScanApp(dependencies: dependencies));
}
