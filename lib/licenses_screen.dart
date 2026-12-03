import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

class LicensesScreen extends StatefulWidget {
  const LicensesScreen({super.key});

  @override
  State<LicensesScreen> createState() => _LicensesScreenState();
}

class _LicensesScreenState extends State<LicensesScreen> {
  late final _licenses = _loadLicenses();
  String _query = '';

  Future<Map<String, List<LicenseEntry>>> _loadLicenses() async {
    final packages = <String, List<LicenseEntry>>{};
    await for (final entry in LicenseRegistry.licenses) {
      for (final name in entry.packages) {
        (packages[name] ??= []).add(entry);
      }
    }
    final names = packages.keys.toList()
      ..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
    return {for (final name in names) name: packages[name]!};
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Open-source licenses')),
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
                            title: Text(name),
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
      appBar: AppBar(title: Text(name)),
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
