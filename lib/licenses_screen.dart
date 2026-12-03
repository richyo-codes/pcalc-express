import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import 'app_brand.dart';
import 'window_drag_controller.dart';

class LicensesScreen extends StatefulWidget {
  const LicensesScreen({super.key});

  @override
  State<LicensesScreen> createState() => _LicensesScreenState();
}

class _LicensesScreenState extends State<LicensesScreen> {
  late final _licenses = _loadLicenses();
  final _types = <String, Set<String>>{};
  String _query = '';

  Future<Map<String, List<LicenseEntry>>> _loadLicenses() async {
    final packages = <String, List<LicenseEntry>>{};
    await for (final entry in LicenseRegistry.licenses) {
      final text = entry is LicenseEntryWithLineBreaks
          ? entry.text
          : entry.paragraphs.map((p) => p.text).join(' ');
      final types = _noticeTypes(text);
      for (final name in entry.packages) {
        (packages[name] ??= []).add(entry);
        (_types[name] ??= <String>{}).addAll(types);
      }
    }
    final names = packages.keys.toList()
      ..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
    return {for (final name in names) name: packages[name]!};
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: WindowChromeHeader(
        leading: const BackButton(),
        title: const AppTitleLabel(section: 'Open-source licenses'),
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: TextField(
                    decoration: const InputDecoration(
                      labelText: 'Find a package',
                      prefixIcon: Icon(Icons.search),
                    ),
                    onChanged: (value) =>
                        setState(() => _query = value.trim().toLowerCase()),
                  ),
                ),
                const Padding(
                  padding: EdgeInsetsDirectional.fromSTEB(16, 0, 56, 4),
                  child: Row(
                    children: [
                      Expanded(flex: 3, child: Text('Package')),
                      Expanded(flex: 2, child: Text('License type')),
                    ],
                  ),
                ),
                Expanded(
                  child: FutureBuilder<Map<String, List<LicenseEntry>>>(
                    future: _licenses,
                    builder: (context, snapshot) {
                      if (snapshot.hasError) {
                        return const Center(
                          child: Text('Could not load the bundled licenses.'),
                        );
                      }
                      final packages = snapshot.data;
                      if (packages == null) {
                        return const Center(child: CircularProgressIndicator());
                      }
                      final names = packages.keys
                          .where((name) => name.toLowerCase().contains(_query))
                          .toList();
                      if (names.isEmpty)
                        return const Center(
                          child: Text('No matching packages'),
                        );
                      return ListView.builder(
                        key: ValueKey(_query),
                        itemCount: names.length,
                        itemBuilder: (context, index) {
                          final name = names[index];
                          return ListTile(
                            title: Row(
                              children: [
                                Expanded(flex: 3, child: Text(name)),
                                Expanded(
                                  flex: 2,
                                  child: Text(
                                    _types[name]!.join(', '),
                                    style: Theme.of(context)
                                        .textTheme
                                        .bodySmall,
                                  ),
                                ),
                              ],
                            ),
                            trailing: const Icon(Icons.chevron_right),
                            onTap: () => Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                builder: (_) => _LicenseReader(
                                  name: name,
                                  entries: packages[name]!,
                                ),
                              ),
                            ),
                          );
                        },
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _LicenseReader extends StatelessWidget {
  const _LicenseReader({required this.name, required this.entries});
  final String name;
  final List<LicenseEntry> entries;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: WindowChromeHeader(
        leading: const BackButton(),
        title: AppTitleLabel(section: name),
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: ListView.separated(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
              itemCount: entries.length,
              separatorBuilder: (_, _) => const Divider(height: 40),
              itemBuilder: (_, index) => SelectableText(
                entries[index].paragraphs.map((p) => p.text).join('\n\n'),
                style: Theme.of(context).textTheme.bodyLarge
                    ?.copyWith(height: 1.5),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

Set<String> _noticeTypes(String text) {
  final spdx = RegExp(
    r'^\s*SPDX-License-Identifier:\s*([^\r\n]+)',
    multiLine: true,
  ).allMatches(text);
  if (spdx.isNotEmpty) return spdx.map((m) => m[1]!.trim()).toSet();
  final words = text.toLowerCase().replaceAll(RegExp(r'\s+'), ' ');
  final labels = <String>{};
  if (words.contains('apache license') && words.contains('version 2.0')) {
    labels.add(
      words.contains('llvm exceptions')
          ? 'Apache 2.0 + LLVM exception'
          : 'Apache 2.0',
    );
  }
  if (words.contains('university of illinois/ncsa')) labels.add('NCSA');
  if (words.contains('permission is hereby granted, free of charge') &&
      words.contains('substantial portions'))
    labels.add('MIT');
  if (words.contains('redistribution and use in source and binary forms') &&
      labels.isEmpty)
    labels.add('BSD-style');
  if (words.contains('zlib license') ||
      words.contains('altered source versions must be plainly marked'))
    labels.add('zlib');
  return labels.isEmpty ? {'See notice'} : labels;
}
