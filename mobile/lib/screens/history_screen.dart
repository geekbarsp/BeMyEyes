import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/app_provider.dart';

class HistoryScreen extends StatefulWidget {
  const HistoryScreen({super.key});
  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  String query = '';
  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppProvider>();
    final records = app.history
        .where((item) => '${item.mode} ${item.question ?? ''} ${item.response}'
            .toLowerCase()
            .contains(query.toLowerCase()))
        .toList();
    return Scaffold(
      appBar: AppBar(title: const Text('History'), actions: [
        IconButton(
            tooltip: 'Clear all history',
            icon: const Icon(Icons.delete_sweep),
            onPressed: app.history.isEmpty
                ? null
                : () async {
                    final confirmed = await showDialog<bool>(
                        context: context,
                        builder: (_) => AlertDialog(
                                title: const Text('Clear history?'),
                                content: const Text('This cannot be undone.'),
                                actions: [
                                  TextButton(
                                      onPressed: () =>
                                          Navigator.pop(context, false),
                                      child: const Text('Cancel')),
                                  FilledButton(
                                      onPressed: () =>
                                          Navigator.pop(context, true),
                                      child: const Text('Clear'))
                                ]));
                    if (confirmed == true) await app.clearHistory();
                  })
      ]),
      body: Column(children: [
        Padding(
            padding: const EdgeInsets.all(12),
            child: TextField(
                decoration: const InputDecoration(
                    prefixIcon: Icon(Icons.search),
                    labelText: 'Search history',
                    border: OutlineInputBorder()),
                onChanged: (value) => setState(() => query = value))),
        Expanded(
            child: records.isEmpty
                ? const Center(child: Text('No matching history.'))
                : ListView.builder(
                    itemCount: records.length,
                    itemBuilder: (_, index) {
                      final item = records[index];
                      return Semantics(
                          container: true,
                          label:
                              '${item.mode}, ${item.timestamp}, ${item.response}',
                          child: Card(
                              child: ListTile(
                            title: Text(item.mode),
                            subtitle: Text(
                                '${item.question == null ? '' : '${item.question}\n'}${item.response}\n${item.timestamp.toLocal()}'),
                            isThreeLine: true,
                            onTap: () => app.speak(item.response),
                            trailing: IconButton(
                                tooltip: 'Delete this record',
                                onPressed: () => app.deleteRecord(item.id),
                                icon: const Icon(Icons.delete)),
                          )));
                    },
                  )),
      ]),
    );
  }
}
