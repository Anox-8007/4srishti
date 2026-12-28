import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../app_version.dart';
import '../avatar.dart';
import '../gemini.dart';
import '../pdf/output.dart';
import '../profile.dart';
import '../storage.dart';
import '../sync/cloud_sync.dart';
import '../widgets.dart';
import 'account_section.dart';
import 'setup_screen.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  late final TextEditingController _key;
  late final TextEditingController _model;
  late final TextEditingController _grade;
  final _newSubject = TextEditingController();
  late ChildProfile _child;
  final _name = TextEditingController();
  final _school = TextEditingController();
  final _section = TextEditingController();
  bool _showKey = false;

  @override
  void initState() {
    super.initState();
    _showChild();
    _key = TextEditingController(text: store.apiKey);
    _model = TextEditingController(text: store.model);
    _grade = TextEditingController(text: store.gradeTag);
  }

  void _showChild() {
    _child = store.profile;
    _name.text = _child.name;
    _school.text = _child.school;
    _section.text = _child.section;
  }

  Future<void> _saveChild() async {
    FocusScope.of(context).unfocus();
    await store.updateSettings(
      profile: _child.copyWith(name: _name.text, school: _school.text, section: _section.text, setupDone: true),
    );
    if (!mounted) return;
    setState(_showChild);
    showMessage(context, 'Saved');
  }

  @override
  void dispose() {
    _name.dispose();
    _school.dispose();
    _section.dispose();
    _key.dispose();
    _model.dispose();
    _grade.dispose();
    _newSubject.dispose();
    super.dispose();
  }

  Future<void> _saveAi() async {
    await store.updateSettings(apiKey: _key.text, model: _model.text);
    if (mounted) showMessage(context, 'Saved');
  }

  Future<void> _test() async {
    await store.updateSettings(apiKey: _key.text, model: _model.text);
    if (!mounted) return;
    final ok = await runWithProgress(context, 'Checking the connection to Gemini…', () async {
      await Gemini(store.apiKey, store.model).testConnection();
      return true;
    });
    if (ok == true && mounted) showMessage(context, 'Gemini is connected');
  }

  Future<void> _saveGrade() async {
    if (_grade.text.trim().isEmpty) return;
    final changed = _grade.text.trim() != store.gradeTag;
    await store.updateSettings(gradeTag: _grade.text);
    if (mounted) {
      showMessage(context, changed ? 'Switched to ${store.gradeTag}. Other years stay saved.' : 'Saved');
    }
  }

  Future<void> _addSubject() async {
    final s = _newSubject.text.trim();
    if (s.isEmpty || store.subjects.contains(s)) return;
    await store.updateSettings(subjects: [...store.subjects, s]);
    _newSubject.clear();
    setState(() {});
  }

  Future<void> _removeSubject(String s) async {
    if (store.subjects.length <= 1) return;
    final ok = await confirm(context, 'Hide $s?', 'Its chapters and formats stay saved and come back if you add the subject again.', action: 'Hide');
    if (!ok) return;
    await store.updateSettings(subjects: store.subjects.where((e) => e != s).toList());
    setState(() {});
  }

  Future<void> _export() async {
    final name = 'srishti-backup-${DateTime.now().toIso8601String().substring(0, 10)}.json';
    try {
      final ok = await saveTextFile(store.exportBackup(), name);
      if (ok && mounted) showMessage(context, 'Backup saved');
    } catch (e) {
      if (mounted) showMessage(context, 'Couldn\'t save the backup: $e');
    }
  }

  Future<void> _import() async {
    final r = await FilePicker.platform.pickFiles(type: FileType.custom, allowedExtensions: const ['json'], withData: true);
    final bytes = r?.files.firstOrNull?.bytes;
    if (bytes == null || !mounted) return;
    final ok = await confirm(context, 'Restore backup?', cloud.signedIn
        ? 'This replaces everything in the app with the backup\'s contents, in your Google Drive and on your other devices too.'
        : 'This replaces everything in the app with the backup\'s contents.', action: 'Restore');
    if (!ok) return;
    try {
      await store.importBackup(utf8.decode(bytes));
      if (mounted) {
        _grade.text = store.gradeTag;
        _model.text = store.model;
        _showChild();
        showMessage(context, 'Backup restored');
        setState(() {});
      }
    } catch (e) {
      if (mounted) showMessage(context, 'Couldn\'t restore: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = TextStyle(color: theme.colorScheme.onSurfaceVariant, fontSize: 13);
    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const AccountSection(),
          const Divider(height: 40),
          Text('Your child', style: theme.textTheme.titleMedium),
          const SizedBox(height: 12),
          TextField(
            controller: _name,
            maxLength: maxNameLength,
            autocorrect: false,
            textCapitalization: TextCapitalization.words,
            decoration: const InputDecoration(labelText: 'First name', counterText: ''),
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 12),
          AvatarPicker(child: _child.copyWith(name: _name.text), onChanged: (c) => setState(() => _child = c)),
          const SizedBox(height: 16),
          PaperDetailsFields(school: _school, section: _section),
          const SizedBox(height: 6),
          Text('The school, name and class are printed at the top of each question paper. Anything left blank isn\'t printed.', style: muted),
          const SizedBox(height: 10),
          FilledButton(onPressed: _saveChild, child: const Text('Save')),
          const Divider(height: 40),
          Text('AI service', style: theme.textTheme.titleMedium),
          const SizedBox(height: 4),
          Text('Get a free key at aistudio.google.com/apikey and paste it here. It stays on this device.', style: muted),
          const SizedBox(height: 4),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: () {
                Clipboard.setData(const ClipboardData(text: 'https://aistudio.google.com/apikey'));
                showMessage(context, 'Link copied. Open it in your browser.');
              },
              icon: const Icon(Icons.link, size: 18),
              label: const Text('Copy the link'),
            ),
          ),
          TextField(
            controller: _key,
            obscureText: !_showKey,
            autocorrect: false,
            enableSuggestions: false,
            decoration: InputDecoration(
              labelText: 'Gemini API key',
              border: const OutlineInputBorder(),
              suffixIcon: IconButton(
                tooltip: _showKey ? 'Hide key' : 'Show key',
                icon: Icon(_showKey ? Icons.visibility_off_outlined : Icons.visibility_outlined),
                onPressed: () => setState(() => _showKey = !_showKey),
              ),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _model,
            autocorrect: false,
            decoration: const InputDecoration(
              labelText: 'Model',
              helperText: 'gemini-flash-latest always uses Google\'s newest Flash model',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 12),
          Row(children: [
            Expanded(child: OutlinedButton(onPressed: _test, child: const Text('Test connection'))),
            const SizedBox(width: 12),
            Expanded(child: FilledButton(onPressed: _saveAi, child: const Text('Save'))),
          ]),
          const Divider(height: 40),
          Text('School year', style: theme.textTheme.titleMedium),
          const SizedBox(height: 4),
          Text('Chapters, formats and papers are tagged with this. Change it next year and the old year is kept aside.', style: muted),
          const SizedBox(height: 8),
          Row(children: [
            Expanded(
              child: TextField(
                controller: _grade,
                decoration: const InputDecoration(labelText: 'Grade and board', border: OutlineInputBorder()),
              ),
            ),
            const SizedBox(width: 12),
            FilledButton(onPressed: _saveGrade, child: const Text('Save')),
          ]),
          const Divider(height: 40),
          Text('Subjects', style: theme.textTheme.titleMedium),
          const SizedBox(height: 8),
          Wrap(spacing: 8, runSpacing: 4, children: [
            for (final s in store.subjects) InputChip(label: Text(s), onDeleted: () => _removeSubject(s)),
          ]),
          const SizedBox(height: 8),
          Row(children: [
            Expanded(
              child: TextField(
                controller: _newSubject,
                decoration: const InputDecoration(labelText: 'Add a subject', border: OutlineInputBorder()),
                onSubmitted: (_) => _addSubject(),
              ),
            ),
            const SizedBox(width: 12),
            OutlinedButton(onPressed: _addSubject, child: const Text('Add')),
          ]),
          const Divider(height: 40),
          Text('Backup', style: theme.textTheme.titleMedium),
          const SizedBox(height: 4),
          Text('Save a backup file now and then, and keep it somewhere safe. Without a Google sign-in, everything lives only on this device. The API key isn\'t included.', style: muted),
          const SizedBox(height: 8),
          Row(children: [
            Expanded(child: OutlinedButton.icon(onPressed: _export, icon: const Icon(Icons.download_outlined), label: const Text('Save backup'))),
            const SizedBox(width: 12),
            Expanded(child: OutlinedButton.icon(onPressed: _import, icon: const Icon(Icons.upload_outlined), label: const Text('Restore'))),
          ]),
          const SizedBox(height: 32),
          Text(versionLabel, style: muted, textAlign: TextAlign.center),
        ],
      ),
    );
  }
}
