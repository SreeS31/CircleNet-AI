import 'package:flutter/material.dart';
import '../../../core/network/myaaptha_api.dart';

class LaunchBoardScreen extends StatefulWidget {
  const LaunchBoardScreen({super.key, required this.api});
  final MyAapthaApi api;
  @override
  State<LaunchBoardScreen> createState() => _LaunchBoardState();
}

class _LaunchBoardState extends State<LaunchBoardScreen> {
  Map<String, dynamic>? board;
  bool busy = false;
  String? error, notice;
  String query = '';
  final idea = TextEditingController();
  List<Map<String, dynamic>> get modules => (board?['modules'] as List? ?? [])
      .map((v) => Map<String, dynamic>.from(v as Map))
      .toList();
  List<Map<String, dynamic>> get tasks => (board?['tasks'] as List? ?? [])
      .map((v) => Map<String, dynamic>.from(v as Map))
      .toList();
  @override
  void initState() {
    super.initState();
    run(load);
  }

  @override
  void dispose() {
    idea.dispose();
    super.dispose();
  }

  Future<void> load() async {
    final session = await widget.api.sessionProfile();
    if (session['role'] != 'ADMIN') {
      throw StateError('Administrator access required');
    }
    final value = await widget.api.launchBoard();
    if (mounted) setState(() => board = value);
  }

  Future<void> run(Future<void> Function() work) async {
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await work();
    } catch (e) {
      if (mounted) setState(() => error = e.toString());
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> addIdea() async {
    final text = await showDialog<String>(
        context: context,
        builder: (context) => AlertDialog(
                title: const Text('Add an idea'),
                content: SizedBox(
                    width: 520,
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                      TextField(
                          controller: idea,
                          maxLength: 8000,
                          maxLines: 6,
                          decoration: const InputDecoration(
                              labelText: 'Your task or idea')),
                      Text(board?['aiConfigured'] == true
                          ? 'Refining sends your idea and related task context to the configured AI provider.'
                          : 'AI is not configured. A structured draft is still available.')
                    ])),
                actions: [
                  TextButton(
                      onPressed: () => Navigator.pop(context),
                      child: const Text('Cancel')),
                  FilledButton(
                      onPressed: () => Navigator.pop(context, idea.text.trim()),
                      child: const Text('Refine & check'))
                ]));
    if (text == null || text.isEmpty) return;
    await run(() async {
      final proposal = await widget.api.analyzeLaunchIdea(text);
      if (!mounted) return;
      setState(() => busy = false);
      final matches = (proposal['matches'] as List)
          .map((v) => Map<String, dynamic>.from(v as Map))
          .toList();
      final choice = await showDialog<String>(
          context: context,
          builder: (context) => AlertDialog(
                  title: const Text('Review suggested task'),
                  content: SizedBox(
                      width: 580,
                      child: SingleChildScrollView(
                          child: Column(
                              mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                            Text(proposal['notice'] as String),
                            for (final match in matches)
                              ListTile(
                                  title: Text(
                                      '${(match['task'] as Map)['title']}'),
                                  subtitle: Text('${match['reason']}'),
                                  trailing: TextButton(
                                      onPressed: () => Navigator.pop(context,
                                          '${(match['task'] as Map)['key']}'),
                                      child: Text(
                                          proposal['mode'] == 'DUPLICATE'
                                              ? 'Open'
                                              : 'Update')))
                          ]))),
                  actions: [
                    TextButton(
                        onPressed: () => Navigator.pop(context),
                        child: const Text('Cancel')),
                    if (proposal['mode'] != 'DUPLICATE')
                      FilledButton(
                          onPressed: () => Navigator.pop(context, 'new'),
                          child: const Text('Separate task'))
                  ]));
      if (choice == null || !mounted) return;
      final suggested = Map<String, dynamic>.from(proposal['draft'] as Map);
      if (choice == 'new') {
        await editTask(suggested, isNew: true);
        return;
      }
      final existing = Map<String, dynamic>.from(
          matches.firstWhere((m) => (m['task'] as Map)['key'] == choice)['task']
              as Map);
      if (proposal['mode'] != 'DUPLICATE') {
        existing['status'] = 'BACKLOG';
        for (final key in [
          'brief',
          'acceptance',
          'recommendations',
          'questions'
        ]) {
          existing[key] =
              '${existing[key] ?? ''}\n\nProposed change\n${suggested[key] ?? ''}';
        }
        existing['brief'] = '${existing['brief']}\n\nNew request\n$text';
      }
      await editTask(existing);
    });
  }

  Future<void> editTask(Map<String, dynamic> task, {bool isNew = false}) async {
    final result = await Navigator.push<bool>(
        context,
        MaterialPageRoute(
            builder: (_) => _LaunchTaskEditor(
                api: widget.api, task: task, modules: modules, isNew: isNew)));
    if (result == true) {
      await run(load);
      if (mounted) {
        setState(() => notice =
            isNew ? 'Task added.' : 'Existing task updated; history retained.');
      }
    }
  }

  Future<void> editModule([Map<String, dynamic>? module]) async {
    final name = TextEditingController(text: module?['name'] as String? ?? ''),
        summary =
            TextEditingController(text: module?['summary'] as String? ?? '');
    final value = await showDialog<Map<String, dynamic>>(
        context: context,
        builder: (context) => AlertDialog(
                title: Text(module == null ? 'Add module' : 'Edit module'),
                content: SingleChildScrollView(
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                  TextField(
                      controller: name,
                      maxLength: 160,
                      decoration:
                          const InputDecoration(labelText: 'Module name')),
                  TextField(
                      controller: summary,
                      maxLength: 4000,
                      maxLines: 4,
                      decoration: const InputDecoration(labelText: 'Scope'))
                ])),
                actions: [
                  TextButton(
                      onPressed: () => Navigator.pop(context),
                      child: const Text('Cancel')),
                  FilledButton(
                      onPressed: () {
                        if (name.text.trim().isNotEmpty) {
                          Navigator.pop(context, {
                            'name': name.text.trim(),
                            'summary': summary.text,
                            'version': module?['version'] ?? 0
                          });
                        }
                      },
                      child: const Text('Save'))
                ]));
    name.dispose();
    summary.dispose();
    if (value != null) {
      await run(() async {
        await widget.api
            .saveLaunchModule(value, key: module?['key'] as String?);
        await load();
      });
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
      appBar: AppBar(title: const Text('Launch board'), actions: [
        IconButton(
            tooltip: 'Refresh',
            onPressed: busy ? null : () => run(load),
            icon: const Icon(Icons.refresh))
      ]),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        if (busy) const LinearProgressIndicator(),
        if (error != null)
          Text(error!, style: const TextStyle(color: Colors.red)),
        if (notice != null) Text(notice!),
        Wrap(spacing: 8, children: [
          FilledButton.icon(
              onPressed: busy || board == null ? null : addIdea,
              icon: const Icon(Icons.add),
              label: const Text('Add idea')),
          OutlinedButton(
              onPressed: busy || board == null ? null : editModule,
              child: const Text('Add module'))
        ]),
        const SizedBox(height: 12),
        TextField(
            decoration: const InputDecoration(
                labelText: 'Search tasks', prefixIcon: Icon(Icons.search)),
            onChanged: (v) => setState(() => query = v.toLowerCase())),
        const SizedBox(height: 8),
        const Text(
            'Historical tasks need current verification. Saving work does not implement or deploy it.',
            style: TextStyle(fontSize: 12)),
        for (final module in modules)
          Card(
              child: ExpansionTile(
                  title: Text('${module['name']}'),
                  subtitle: Text(
                      '${tasks.where((t) => t['moduleKey'] == module['key']).length} tasks'),
                  children: [
                ListTile(
                    title: Text('${module['summary']}'),
                    trailing: IconButton(
                        tooltip: 'Edit module',
                        onPressed: busy ? null : () => editModule(module),
                        icon: const Icon(Icons.edit_outlined))),
                for (final task in tasks.where((t) =>
                    t['moduleKey'] == module['key'] &&
                    '${t['title']} ${t['brief']} ${t['owner']}'
                        .toLowerCase()
                        .contains(query)))
                  ListTile(
                      title: Text('${task['title']}'),
                      subtitle: Text('${task['status']} · ${task['owner']}'),
                      onTap: busy ? null : () => editTask(task))
              ]))
      ]));
}

class _LaunchTaskEditor extends StatefulWidget {
  const _LaunchTaskEditor(
      {required this.api,
      required this.task,
      required this.modules,
      required this.isNew});
  final MyAapthaApi api;
  final Map<String, dynamic> task;
  final List<Map<String, dynamic>> modules;
  final bool isNew;
  @override
  State<_LaunchTaskEditor> createState() => _LaunchTaskEditorState();
}

class _LaunchTaskEditorState extends State<_LaunchTaskEditor> {
  late Map<String, dynamic> draft;
  final fields = <String, TextEditingController>{};
  bool busy = false;
  String? error;
  @override
  void initState() {
    super.initState();
    draft = Map.of(widget.task);
    for (final key in [
      'title',
      'owner',
      'brief',
      'acceptance',
      'recommendations',
      'questions'
    ]) {
      fields[key] = TextEditingController(text: '${draft[key] ?? ''}');
    }
  }

  @override
  void dispose() {
    for (final c in fields.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> save() async {
    if (fields['title']!.text.trim().isEmpty ||
        fields['brief']!.text.trim().isEmpty) {
      setState(() => error = 'Title and implementation brief are required.');
      return;
    }
    setState(() => busy = true);
    try {
      for (final e in fields.entries) {
        draft[e.key] = e.value.text;
      }
      await widget.api.saveLaunchTask(draft,
          key: widget.isNew ? null : draft['key'] as String);
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) setState(() => error = e.toString());
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
      appBar:
          AppBar(title: Text(widget.isNew ? 'Review new task' : 'Edit task')),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        if (error != null)
          Text(error!, style: const TextStyle(color: Colors.red)),
        for (final key in ['title', 'owner'])
          Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: TextField(
                  controller: fields[key],
                  maxLength: key == 'title' ? 240 : 160,
                  decoration: InputDecoration(
                      labelText: key == 'title' ? 'Title' : 'Owner'))),
        DropdownButtonFormField<String>(
            initialValue: draft['moduleKey'] as String,
            decoration: const InputDecoration(labelText: 'Module'),
            isExpanded: true,
            items: widget.modules
                .map((m) => DropdownMenuItem(
                    value: m['key'] as String, child: Text('${m['name']}')))
                .toList(),
            onChanged: busy ? null : (v) => draft['moduleKey'] = v),
        const SizedBox(height: 12),
        DropdownButtonFormField<String>(
            initialValue: draft['status'] as String,
            decoration: const InputDecoration(labelText: 'Status'),
            items: [
              'BACKLOG',
              'READY',
              'IN_PROGRESS',
              'BLOCKED',
              'DONE',
              'BASELINE_REVIEW'
            ].map((s) => DropdownMenuItem(value: s, child: Text(s))).toList(),
            onChanged: busy ? null : (v) => draft['status'] = v),
        const SizedBox(height: 12),
        DropdownButtonFormField<String>(
            initialValue: draft['priority'] as String,
            decoration: const InputDecoration(labelText: 'Priority'),
            items: ['LOW', 'NORMAL', 'HIGH', 'URGENT']
                .map((s) => DropdownMenuItem(value: s, child: Text(s)))
                .toList(),
            onChanged: busy ? null : (v) => draft['priority'] = v),
        ExpansionTile(title: const Text('Original idea'), children: [
          Padding(
              padding: const EdgeInsets.all(12),
              child: Text('${draft['originalIdea']}'))
        ]),
        for (final entry in {
          'brief': 'Implementation brief',
          'acceptance': 'Acceptance criteria & verification',
          'recommendations': 'Optional improvements',
          'questions': 'Questions & dependencies'
        }.entries)
          Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: TextField(
                  controller: fields[entry.key],
                  maxLength: entry.key == 'questions' ? 8000 : 12000,
                  minLines: 3,
                  maxLines: 10,
                  decoration: InputDecoration(labelText: entry.value))),
        FilledButton(
            onPressed: busy ? null : save,
            child: Text(busy ? 'Saving…' : 'Save task')),
        if (!widget.isNew)
          TextButton(
              onPressed: busy
                  ? null
                  : () async {
                      try {
                        final history = await widget.api
                            .launchTaskHistory(draft['key'] as String);
                        if (!context.mounted) return;
                        await showDialog<void>(
                            context: context,
                            builder: (context) => AlertDialog(
                                    title: const Text('Previous versions'),
                                    content: SizedBox(
                                        width: 540,
                                        child: SingleChildScrollView(
                                            child: Column(
                                                mainAxisSize: MainAxisSize.min,
                                                children: [
                                              if (history.isEmpty)
                                                const Text(
                                                    'No previous versions.'),
                                              for (final h in history)
                                                ExpansionTile(
                                                    title: Text(
                                                        'Version ${(h['snapshot'] as Map)['version']}'),
                                                    subtitle: Text('${h['changedAt']}'),
                                                    children: [
                                                      Text(
                                                          '${(h['snapshot'] as Map)['brief']}')
                                                    ])
                                            ]))),
                                    actions: [
                                      TextButton(
                                          onPressed: () =>
                                              Navigator.pop(context),
                                          child: const Text('Close'))
                                    ]));
                      } catch (e) {
                        if (mounted) setState(() => error = e.toString());
                      }
                    },
              child: const Text('Change history'))
      ]));
}
