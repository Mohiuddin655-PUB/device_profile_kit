import 'package:device_profile_kit/device_profile_kit.dart';
import 'package:flutter/material.dart';

import 'profile_page.dart';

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
  Widget build(BuildContext context) => const MaterialApp(home: ProfilePage());
}
