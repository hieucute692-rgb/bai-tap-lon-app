import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:provider/provider.dart';

import '../data/json_subject_store.dart';
import '../domain/question.dart';
import 'question_bank_controller.dart';
import 'settings_controller.dart';
import 'settings_screen.dart';

class AiImportSheet extends StatefulWidget {
  const AiImportSheet({super.key});

  @override
  State<AiImportSheet> createState() => _AiImportSheetState();
}

class _AiImportSheetState extends State<AiImportSheet> {
  PlatformFile? _pickedFile;
  bool _createNewSubject = false;
  final TextEditingController _newSubjectCtrl = TextEditingController();
  bool _isSubmitting = false;
  String? _errorText;
  String? _selectedSubjectId;

  @override
  void initState() {
    super.initState();
    final bankCtrl = context.read<QuestionBankController>();
    final initialSub = bankCtrl.currentSubject ??
        (bankCtrl.subjects.isNotEmpty ? bankCtrl.subjects.first : null);
    _selectedSubjectId = initialSub?.id;
    if (_selectedSubjectId == null) {
      _createNewSubject = true;
    }
  }

  @override
  void dispose() {
    _newSubjectCtrl.dispose();
    super.dispose();
  }

  String? _resolveSelectedSubjectId(List<SubjectItem> subjects) {
    if (subjects.isEmpty) return null;
    if (_selectedSubjectId != null &&
        subjects.any((sub) => sub.id == _selectedSubjectId)) {
      return _selectedSubjectId;
    }
    return subjects.first.id;
  }

  Future<void> _pickFile() async {
    setState(() => _errorText = null);

    final files = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: const [
        'jpg',
        'jpeg',
        'png',
        'webp',
        'pdf',
        'txt',
      ],
    );

    if (files.isNotEmpty) {
      setState(() => _pickedFile = files.first);
    }
  }

  Future<void> _submit() async {
    final settings = context.read<SettingsController>();
    final bankCtrl = context.read<QuestionBankController>();
    final s = settings.strings;

    final endpoint = settings.aiImportUrl;
    if (endpoint.isEmpty) {
      setState(() => _errorText = s.aiEndpointNotConfigured);
      return;
    }
    if (_pickedFile == null) {
      setState(() => _errorText = s.noFileSelected);
      return;
    }

    final newSubjectName = _newSubjectCtrl.text.trim();
    final resolvedSubjectId = _resolveSelectedSubjectId(bankCtrl.subjects);

    if (_createNewSubject && newSubjectName.isEmpty) {
      setState(() => _errorText = s.subjectName);
      return;
    }
    if (!_createNewSubject && resolvedSubjectId == null) {
      setState(() => _errorText = s.selectSubject);
      return;
    }

    setState(() {
      _selectedSubjectId = resolvedSubjectId;
      _isSubmitting = true;
      _errorText = null;
    });

    try {
      final existingSubject = _createNewSubject
          ? null
          : bankCtrl.subjects.firstWhere(
            (sub) => sub.id == resolvedSubjectId,
        orElse: () => throw StateError('Không tìm thấy môn học đã chọn'),
      );

      final subjectName =
      _createNewSubject ? newSubjectName : existingSubject!.name;

      final uri = Uri.parse(endpoint);
      final req = http.MultipartRequest('POST', uri);
      req.fields['subject_name'] = subjectName;

      final file = _pickedFile!;
      final List<int> fileBytes = await file.readAsBytes();

      req.files.add(
        http.MultipartFile.fromBytes(
          'file',
          fileBytes,
          filename: file.name,
        ),
      );

      final streamed = await req.send().timeout(const Duration(seconds: 90));
      final body = await streamed.stream.bytesToString();
      if (streamed.statusCode != 200) {
        throw Exception('Server lỗi (${streamed.statusCode}): $body');
      }

      final decoded = jsonDecode(body);
      final rawList = decoded is List
          ? decoded
          : (decoded is Map<String, dynamic> && decoded['questions'] is List
          ? decoded['questions'] as List<dynamic>
          : throw const FormatException('Phản hồi JSON không hợp lệ'));

      if (rawList.isEmpty) {
        throw const FormatException('AI không trích xuất được câu hỏi nào');
      }

      SubjectItem targetSubject;
      if (_createNewSubject) {
        await bankCtrl.createSubject(subjectName, switchToNew: true);
        targetSubject = bankCtrl.currentSubject!;
      } else {
        targetSubject = existingSubject!;
      }

      final existing = await bankCtrl.loadQuestionsFor(targetSubject);
      var nextId = existing.isEmpty
          ? 1
          : (existing.map((q) => q.id).reduce((a, b) => a > b ? a : b) + 1);

      var addedCount = 0;
      for (final item in rawList) {
        if (item is! Map<String, dynamic>) continue;
        final normalized = _normalizeQuestionMap(item, nextId++);
        final question = Question.fromJson(normalized);
        await bankCtrl.upsertQuestion(targetSubject, question);
        addedCount++;
      }

      await bankCtrl.load(targetSubject: targetSubject);

      if (!mounted) return;
      Navigator.of(context).pop();
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(s.aiImportSuccess(addedCount, targetSubject.name)),
          ),
        );
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isSubmitting = false;
        _errorText = e.toString();
      });
    }
  }

  Map<String, dynamic> _normalizeQuestionMap(
      Map<String, dynamic> raw,
      int fallbackId,
      ) {
    List<String> fourOptions(dynamic value) {
      final list = value is List ? value.map((e) => '$e').toList() : <String>[];
      while (list.length < 4) {
        list.add('');
      }
      return list.take(4).toList();
    }

    final rawCorrect = raw['correct_index'];
    final correctIndex =
    (rawCorrect is int && rawCorrect >= 0 && rawCorrect <= 3) ? rawCorrect : 0;

    return <String, dynamic>{
      'id': fallbackId,
      'block_id': raw['block_id'] is int ? raw['block_id'] : 1,
      'block_name_vi': '${raw['block_name_vi'] ?? 'Tổng hợp'}',
      'block_name_en': '${raw['block_name_en'] ?? 'General'}',
      'question_vi': '${raw['question_vi'] ?? raw['question_en'] ?? ''}',
      'question_en': '${raw['question_en'] ?? raw['question_vi'] ?? ''}',
      'options_vi': fourOptions(raw['options_vi'] ?? raw['options_en']),
      'options_en': fourOptions(raw['options_en'] ?? raw['options_vi']),
      'correct_index': correctIndex,
      'explanation_vi': '${raw['explanation_vi'] ?? ''}',
      'explanation_en': '${raw['explanation_en'] ?? ''}',
    };
  }

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsController>();
    final bankCtrl = context.watch<QuestionBankController>();
    final s = settings.strings;
    final validSelectedId = _resolveSelectedSubjectId(bankCtrl.subjects);

    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          8,
          20,
          MediaQuery.of(context).viewInsets.bottom + 20,
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                s.importWithAi,
                style: Theme.of(context)
                    .textTheme
                    .titleLarge
                    ?.copyWith(fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 12),
              if (settings.aiImportUrl.isEmpty)
                Card(
                  color: Theme.of(context).colorScheme.errorContainer,
                  child: ListTile(
                    title: Text(s.aiEndpointNotConfigured),
                    trailing: TextButton(
                      onPressed: () {
                        Navigator.of(context).pop();
                        Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => const SettingsScreen(),
                          ),
                        );
                      },
                      child: Text(s.settings),
                    ),
                  ),
                ),
              OutlinedButton.icon(
                onPressed: _isSubmitting ? null : _pickFile,
                icon: const Icon(Icons.upload_file_rounded),
                label: Text(_pickedFile?.name ?? s.pickSourceFile),
              ),
              const SizedBox(height: 14),
              Text(
                s.targetSubjectMode,
                style: Theme.of(context).textTheme.labelLarge,
              ),
              const SizedBox(height: 6),
              SegmentedButton<bool>(
                segments: [
                  ButtonSegment(
                    value: false,
                    label: Text(s.existingSubjectOption),
                  ),
                  ButtonSegment(
                    value: true,
                    label: Text(s.newSubjectOption),
                  ),
                ],
                selected: {_createNewSubject},
                onSelectionChanged: _isSubmitting
                    ? null
                    : (sel) => setState(() => _createNewSubject = sel.first),
              ),
              const SizedBox(height: 12),
              if (_createNewSubject)
                TextField(
                  controller: _newSubjectCtrl,
                  enabled: !_isSubmitting,
                  decoration: InputDecoration(
                    labelText: s.subjectName,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                )
              else
                DropdownButtonFormField<String>(
                  key: ValueKey(validSelectedId),
                  initialValue: validSelectedId,
                  decoration: InputDecoration(
                    labelText: s.selectSubject,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  items: bankCtrl.subjects
                      .map(
                        (sub) => DropdownMenuItem<String>(
                      value: sub.id,
                      child: Text(sub.name),
                    ),
                  )
                      .toList(),
                  onChanged: _isSubmitting
                      ? null
                      : (val) => setState(() => _selectedSubjectId = val),
                ),
              if (_errorText != null) ...[
                const SizedBox(height: 10),
                Text(
                  _errorText!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ],
              if (_isSubmitting) ...[
                const SizedBox(height: 14),
                const LinearProgressIndicator(),
                const SizedBox(height: 8),
                Text(
                  s.aiProcessingNote,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: _isSubmitting ? null : _submit,
                icon: const Icon(Icons.auto_awesome_rounded),
                label: Text(s.startAiImport),
              ),
            ],
          ),
        ),
      ),
    );
  }
}