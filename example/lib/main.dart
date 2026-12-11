import 'package:device_profile_kit/device_profile_kit.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await DeviceProfile.i.init(delegate: const _LogDelegate());
  runApp(const ExampleApp());
}

class _LogDelegate extends DeviceProfileDelegate {
  const _LogDelegate();

  @override
  void onProfileChanged(DeviceProfileState state, DeviceProfileReason reason) => debugPrint('${reason.name}: $state');

  @override
  void onError(String code, Object error, StackTrace stack) => debugPrint('$code: $error');
}

class ExampleApp extends StatelessWidget {
  const ExampleApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      home: Scaffold(
        appBar: AppBar(title: const Text('Device profile')),
        body: DeviceProfileBuilder(
          builder: (context, state) => ListView(
            scrollCacheExtent: ScrollCacheExtent.pixels(state.listCacheExtent),
            children: [
              ListTile(title: const Text('Tier'), trailing: Text('${state.tier.name} (base ${state.baseTier.name})')),
              ListTile(title: const Text('Motion'), trailing: Text(state.motion.name)),
              for (final feature in DeviceFeature.values) ListTile(title: Text(feature.name), trailing: Text(state.allows(feature) ? 'on' : 'off')),
              ListTile(title: const Text('Image cache'), trailing: Text('${state.imageCacheBytes >> 20} MB / ${state.imageCacheCount}')),
              ListTile(title: const Text('Disk cache'), trailing: Text('${state.diskCacheBytes >> 20} MB${state.lowStorage ? ' (low storage)' : ''}')),
              ListTile(title: const Text('Specs'), subtitle: Text('${state.specs}')),
              const DeviceFeatureGate(
                feature: DeviceFeature.decorativeMotion,
                fallback: ListTile(title: Text('Decorative motion is off')),
                child: LinearProgressIndicator(),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
