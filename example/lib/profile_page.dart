import 'dart:convert';

import 'package:device_profile_kit/device_profile_kit.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

const _json = JsonEncoder.withIndent('  ');

/// The live profile and specs as JSON, with buttons to see other tiers.
class ProfilePage extends StatelessWidget {
  const ProfilePage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Device profile')),
      body: DeviceProfileBuilder(
        builder: (context, state) {
          final profile = state.toJson()..remove(DeviceProfileJsonKeys.specs);
          return ListView(
            padding: const EdgeInsets.all(16),
            scrollCacheExtent: ScrollCacheExtent.pixels(state.listCacheExtent),
            children: [
              const _TierButtons(),
              _Section(title: 'Profile', body: _json.convert(profile)),
              _Section(title: 'Specs', body: _json.convert(state.specs.toJson())),
            ],
          );
        },
      ),
    );
  }
}

class _TierButtons extends StatelessWidget {
  const _TierButtons();

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 8,
      children: [
        for (final tier in DeviceTier.values)
          OutlinedButton(
            onPressed: () => DeviceProfile.i.override(tier: tier),
            child: Text(tier.name),
          ),
        FilledButton(onPressed: DeviceProfile.i.clearOverride, child: const Text('clear')),
      ],
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({required this.title, required this.body});

  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: Theme.of(context).textTheme.titleMedium),
          SelectableText(body, style: const TextStyle(fontFamily: 'monospace', fontSize: 12)),
        ],
      ),
    );
  }
}
