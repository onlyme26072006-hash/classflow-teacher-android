import 'dart:convert';
import 'dart:math';

import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../models/classroom_models.dart';
import '../services/random_engine.dart';
import '../services/student_parser.dart';
import '../theme/app_theme.dart';

enum _TeamSubView { roster, syntax, results }

enum _SplitStrategy { byTeamCount, byStudentsPerTeam }

class TeamGeneratorScreen extends StatefulWidget {
  final List<ClassRoster> rosters;
  final String activeRosterId;
  final ValueChanged<List<ClassRoster>> onRostersChanged;
  final ValueChanged<String> onActiveRosterChanged;
  final ValueChanged<List<Student>> onSendStudentsToWheel;

  const TeamGeneratorScreen({
    super.key,
    required this.rosters,
    required this.activeRosterId,
    required this.onRostersChanged,
    required this.onActiveRosterChanged,
    required this.onSendStudentsToWheel,
  });

  @override
  State<TeamGeneratorScreen> createState() => _TeamGeneratorScreenState();
}

class _TeamGeneratorScreenState extends State<TeamGeneratorScreen> {
  final _addNumberController = TextEditingController();
  final _addNameController = TextEditingController();
  final _syntaxController = TextEditingController();
  final _rng = Random();

  _TeamSubView _subView = _TeamSubView.roster;
  _SplitStrategy _strategy = _SplitStrategy.byTeamCount;
  int _teamCount = 4;
  int _studentsPerTeam = 4;
  bool _showNumbers = true;
  bool _assignLeaders = false;

  List<TeamGroup> _generatedTeams = [];
  int _detectedSyntaxCount = 0;

  ClassRoster get _activeRoster {
    return widget.rosters.firstWhere(
      (r) => r.id == widget.activeRosterId,
      orElse: () => widget.rosters.first,
    );
  }

  @override
  void initState() {
    super.initState();
    _syncSyntaxControllerFromRoster();
    _syntaxController.addListener(_onSyntaxTextChanged);
  }

  @override
  void didUpdateWidget(covariant TeamGeneratorScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.activeRosterId != widget.activeRosterId) {
      _syncSyntaxControllerFromRoster();
      _generatedTeams = [];
    }
  }

  @override
  void dispose() {
    _syntaxController.removeListener(_onSyntaxTextChanged);
    _addNumberController.dispose();
    _addNameController.dispose();
    _syntaxController.dispose();
    super.dispose();
  }

  void _syncSyntaxControllerFromRoster() {
    final text = StudentParser.formatAsSyntax(_activeRoster.students);
    _syntaxController.text = text;
    _detectedSyntaxCount = _activeRoster.students.length;
    _suggestNextStudentNumber();
  }

  void _suggestNextStudentNumber() {
    final students = _activeRoster.students;
    final nextNum = students.isEmpty
        ? 1
        : (students.map((s) => s.number).reduce(max) + 1);
    _addNumberController.text = '$nextNum';
  }

  void _onSyntaxTextChanged() {
    final parsed = StudentParser.parse(_syntaxController.text);
    if (parsed.students.length != _detectedSyntaxCount) {
      setState(() => _detectedSyntaxCount = parsed.students.length);
    }
  }

  void _updateActiveStudents(List<Student> updatedStudents) {
    final nextRosters = widget.rosters.map((roster) {
      if (roster.id != _activeRoster.id) return roster;
      return roster.copyWith(
        students: updatedStudents,
        updatedAt: DateTime.now(),
      );
    }).toList();
    widget.onRostersChanged(nextRosters);
    _suggestNextStudentNumber();
  }

  void _addSingleStudent() {
    final name = _addNameController.text.trim();
    if (name.isEmpty) {
      _showMessage('Please enter a student name.');
      return;
    }
    final students = _activeRoster.students;
    final fallbackNo = students.isEmpty
        ? 1
        : students.map((s) => s.number).reduce(max) + 1;
    final number = int.tryParse(_addNumberController.text.trim()) ?? fallbackNo;

    final newStudent = Student(
      id: 'stu_${DateTime.now().microsecondsSinceEpoch}_$number',
      number: number,
      name: name,
      isIncluded: true,
    );
    final updated = [...students, newStudent];
    _updateActiveStudents(updated);
    _addNameController.clear();
    _syntaxController.text = StudentParser.formatAsSyntax(updated);
  }

  void _applySyntaxList() {
    final result = StudentParser.parse(_syntaxController.text);
    if (result.students.isEmpty) {
      _showMessage('No valid student lines detected. Example: 1. Alice Johnson');
      return;
    }
    _updateActiveStudents(result.students);
    HapticFeedback.lightImpact();
    setState(() => _subView = _TeamSubView.roster);
    _showMessage('Updated list with ${result.students.length} students.');
  }

  Future<void> _pasteSyntaxFromClipboard() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    final text = data?.text?.trim() ?? '';
    if (text.isEmpty) {
      _showMessage('Clipboard is empty.');
      return;
    }
    _syntaxController.text = text;
    final parsed = StudentParser.parse(text);
    setState(() => _detectedSyntaxCount = parsed.students.length);
    _showMessage('Pasted ${parsed.students.length} student lines.');
  }

  Future<void> _importFromFile() async {
    try {
      final files = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['txt', 'csv', 'tsv'],
      );
      if (files.isEmpty) return;

      final picked = files.first;
      final bytes = await picked.readAsBytes();
      final content = utf8.decode(bytes, allowMalformed: true);
      if (content.trim().isEmpty) {
        _showMessage('Selected file is empty.');
        return;
      }

      final parsed = StudentParser.parse(content);
      if (parsed.students.isEmpty) {
        _showMessage('Could not parse any student names from ${picked.name}.');
        return;
      }
      _syntaxController.text = StudentParser.formatAsSyntax(parsed.students);
      _updateActiveStudents(parsed.students);
      setState(() => _subView = _TeamSubView.roster);
      _showMessage('Imported ${parsed.students.length} students from ${picked.name}.');
    } catch (e) {
      _showMessage('Could not open file picker. You can paste text in Write Syntax.');
    }
  }

  void _generateTeams() {
    final included = _activeRoster.students.where((s) => s.isIncluded).toList();
    if (included.length < 2) {
      _showMessage('Include at least 2 students to form random teams.');
      return;
    }

    HapticFeedback.mediumImpact();
    final teams = _strategy == _SplitStrategy.byTeamCount
        ? RandomEngine.generateTeamsByCount(
            students: included,
            teamCount: _teamCount,
            assignLeaders: _assignLeaders,
            random: _rng,
          )
        : RandomEngine.generateTeamsBySize(
            students: included,
            studentsPerTeam: _studentsPerTeam,
            assignLeaders: _assignLeaders,
            random: _rng,
          );

    setState(() {
      _generatedTeams = teams;
      _subView = _TeamSubView.results;
    });
  }

  Future<void> _createNewClassDialog() async {
    final controller = TextEditingController();
    final title = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('New Class Roster'),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: const InputDecoration(
            labelText: 'Class Name',
            hintText: 'e.g. Class 9B - Science',
          ),
          onSubmitted: (v) => Navigator.pop(ctx, v.trim()),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, controller.text.trim()),
            child: const Text('Create'),
          ),
        ],
      ),
    );
    if (title == null || title.isEmpty) return;

    final newRoster = ClassRoster(
      id: 'class_${DateTime.now().microsecondsSinceEpoch}',
      title: title,
      students: const [],
      updatedAt: DateTime.now(),
    );
    widget.onRostersChanged([...widget.rosters, newRoster]);
    widget.onActiveRosterChanged(newRoster.id);
    _showMessage('Created "$title". Add students or paste a list!');
  }

  Future<void> _editStudentDialog(Student student) async {
    final numCtrl = TextEditingController(text: '${student.number}');
    final nameCtrl = TextEditingController(text: student.name);
    final updated = await showDialog<Student>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Edit Student'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: numCtrl,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'No.'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: nameCtrl,
              autofocus: true,
              decoration: const InputDecoration(labelText: 'Student Name'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              final n = nameCtrl.text.trim();
              if (n.isEmpty) return;
              Navigator.pop(
                ctx,
                student.copyWith(
                  number: int.tryParse(numCtrl.text.trim()) ?? student.number,
                  name: n,
                ),
              );
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
    if (updated == null) return;
    final list = _activeRoster.students
        .map((s) => s.id == updated.id ? updated : s)
        .toList();
    _updateActiveStudents(list);
    _syntaxController.text = StudentParser.formatAsSyntax(list);
  }

  void _copyTeams() {
    if (_generatedTeams.isEmpty) return;
    final text = RandomEngine.formatTeamsForClipboard(_generatedTeams);
    Clipboard.setData(ClipboardData(text: text));
    _showMessage('Teams copied to clipboard!');
  }

  void _showMessage(String msg) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(msg)));
  }

  @override
  Widget build(BuildContext context) {
    final activeCount = _activeRoster.students.where((s) => s.isIncluded).length;
    final totalCount = _activeRoster.students.length;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Auto Team Generator'),
        actions: [
          IconButton(
            tooltip: 'Import .txt or .csv',
            onPressed: _importFromFile,
            icon: const Icon(Icons.upload_file_rounded),
          ),
          IconButton(
            tooltip: 'Send included students to Spinning Wheel',
            onPressed: activeCount == 0
                ? null
                : () {
                    final activeStudents =
                        _activeRoster.students.where((s) => s.isIncluded).toList();
                    widget.onSendStudentsToWheel(activeStudents);
                  },
            icon: const Icon(Icons.donut_large_rounded),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
            child: Column(
              children: [
                _buildRosterHeaderBar(activeCount, totalCount),
                const SizedBox(height: 10),
                _buildSubViewTabs(),
              ],
            ),
          ),
          Expanded(
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 220),
              child: switch (_subView) {
                _TeamSubView.roster => _buildRosterTab(),
                _TeamSubView.syntax => _buildSyntaxTab(),
                _TeamSubView.results => _buildResultsTab(activeCount),
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRosterHeaderBar(int activeCount, int totalCount) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.lightBorder),
      ),
      child: Row(
        children: [
          const Icon(Icons.school_rounded, color: AppColors.primaryBlue, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: DropdownButtonHideUnderline(
              child: DropdownButton<String>(
                value: _activeRoster.id,
                isDense: true,
                isExpanded: true,
                icon: const Icon(Icons.keyboard_arrow_down_rounded, color: AppColors.primaryBlue),
                style: const TextStyle(
                  color: AppColors.deepNavy,
                  fontWeight: FontWeight.w700,
                  fontSize: 14.5,
                ),
                items: [
                  for (final r in widget.rosters)
                    DropdownMenuItem(
                      value: r.id,
                      child: Text(
                        '${r.title} (${r.students.length})',
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                ],
                onChanged: (id) {
                  if (id != null) widget.onActiveRosterChanged(id);
                },
              ),
            ),
          ),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
            decoration: BoxDecoration(
              color: AppColors.surfaceTint,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(
              '$activeCount/$totalCount',
              style: const TextStyle(
                color: AppColors.primaryBlue,
                fontWeight: FontWeight.w700,
                fontSize: 12.5,
              ),
            ),
          ),
          const SizedBox(width: 6),
          IconButton(
            tooltip: 'Create new class',
            visualDensity: VisualDensity.compact,
            onPressed: _createNewClassDialog,
            icon: const Icon(Icons.add_circle_outline_rounded, color: AppColors.primaryBlue),
          ),
        ],
      ),
    );
  }

  Widget _buildSubViewTabs() {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: AppColors.surfaceTint,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.lightBorder),
      ),
      child: Row(
        children: [
          _SubTabChip(
            label: 'Student List',
            icon: Icons.people_alt_rounded,
            selected: _subView == _TeamSubView.roster,
            onTap: () => setState(() => _subView = _TeamSubView.roster),
          ),
          _SubTabChip(
            label: 'Write Syntax',
            icon: Icons.edit_note_rounded,
            selected: _subView == _TeamSubView.syntax,
            onTap: () {
              _syncSyntaxControllerFromRoster();
              setState(() => _subView = _TeamSubView.syntax);
            },
          ),
          _SubTabChip(
            label: 'Teams (${_generatedTeams.length})',
            icon: Icons.grid_view_rounded,
            selected: _subView == _TeamSubView.results,
            onTap: () => setState(() => _subView = _TeamSubView.results),
          ),
        ],
      ),
    );
  }

  Widget _buildRosterTab() {
    final students = _activeRoster.students;
    return ListView(
      key: const ValueKey('roster_tab'),
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Add Student',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    SizedBox(
                      width: 72,
                      child: TextField(
                        controller: _addNumberController,
                        keyboardType: TextInputType.number,
                        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                        decoration: const InputDecoration(
                          labelText: 'No.',
                          contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: _addNameController,
                        textCapitalization: TextCapitalization.words,
                        decoration: const InputDecoration(
                          labelText: 'Student Name',
                          hintText: 'e.g. Alice Johnson',
                          contentPadding: EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                        ),
                        onSubmitted: (_) => _addSingleStudent(),
                      ),
                    ),
                    const SizedBox(width: 8),
                    FilledButton(
                      onPressed: _addSingleStudent,
                      style: FilledButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                      ),
                      child: const Text('Add'),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    OutlinedButton.icon(
                      onPressed: () {
                        _syncSyntaxControllerFromRoster();
                        setState(() => _subView = _TeamSubView.syntax);
                      },
                      icon: const Icon(Icons.edit_note_rounded, size: 17),
                      label: const Text('Batch Syntax Input'),
                    ),
                    OutlinedButton.icon(
                      onPressed: _importFromFile,
                      icon: const Icon(Icons.upload_file_rounded, size: 17),
                      label: const Text('Import File'),
                    ),
                    OutlinedButton.icon(
                      onPressed: () {
                        final sample = StudentParser.sampleClassStudents();
                        _updateActiveStudents(sample);
                        _syntaxController.text = StudentParser.formatAsSyntax(sample);
                        _showMessage('Loaded 20 sample students.');
                      },
                      icon: const Icon(Icons.auto_fix_high_rounded, size: 17),
                      label: const Text('Sample 20'),
                    ),
                    if (students.isNotEmpty)
                      TextButton(
                        onPressed: () {
                          _updateActiveStudents([]);
                          _syntaxController.clear();
                        },
                        child: const Text('Clear All'),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        if (students.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: _generateTeams,
                icon: const Icon(Icons.shuffle_rounded),
                label: Text(
                  'Generate Random Teams (${students.where((s) => s.isIncluded).length} students)',
                ),
              ),
            ),
          ),
        if (students.isEmpty)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                children: [
                  const Icon(
                    Icons.group_add_rounded,
                    size: 44,
                    color: AppColors.skyBlue,
                  ),
                  const SizedBox(height: 10),
                  Text(
                    'No students in "${_activeRoster.title}" yet',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Add students above, import a file, or switch to Write Syntax to enter "No. Student Name" lines.',
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
          )
        else
          Card(
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 12, 6),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Roster (${students.length})',
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                      ),
                      TextButton(
                        onPressed: () {
                          final allIncluded = students.every((s) => s.isIncluded);
                          _updateActiveStudents([
                            for (final s in students)
                              s.copyWith(isIncluded: !allIncluded),
                          ]);
                        },
                        child: Text(
                          students.every((s) => s.isIncluded)
                              ? 'Uncheck All'
                              : 'Check All',
                        ),
                      ),
                    ],
                  ),
                ),
                const Divider(height: 1, color: AppColors.surfaceTint),
                for (var i = 0; i < students.length; i++) ...[
                  _buildStudentRow(students[i]),
                  if (i < students.length - 1)
                    const Divider(height: 1, indent: 16, endIndent: 16, color: AppColors.surfaceTint),
                ],
              ],
            ),
          ),
      ],
    );
  }

  Widget _buildStudentRow(Student student) {
    return ListTile(
      dense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
      leading: Checkbox(
        value: student.isIncluded,
        activeColor: AppColors.primaryBlue,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(5)),
        onChanged: (checked) {
          final updated = _activeRoster.students
              .map((s) => s.id == student.id ? s.copyWith(isIncluded: checked ?? true) : s)
              .toList();
          _updateActiveStudents(updated);
        },
      ),
      title: Row(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: student.isIncluded ? AppColors.surfaceTint : const Color(0xFFF3F5F8),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              '${student.number}',
              style: TextStyle(
                color: student.isIncluded ? AppColors.primaryBlue : AppColors.mutedSlate,
                fontWeight: FontWeight.w700,
                fontSize: 12.5,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              student.name,
              style: TextStyle(
                color: student.isIncluded ? AppColors.deepNavy : AppColors.mutedSlate,
                fontWeight: FontWeight.w600,
                decoration: student.isIncluded ? null : TextDecoration.lineThrough,
              ),
            ),
          ),
        ],
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            tooltip: 'Edit',
            visualDensity: VisualDensity.compact,
            onPressed: () => _editStudentDialog(student),
            icon: const Icon(Icons.edit_outlined, size: 18, color: AppColors.slateBlue),
          ),
          IconButton(
            tooltip: 'Remove',
            visualDensity: VisualDensity.compact,
            onPressed: () {
              final updated = _activeRoster.students
                  .where((s) => s.id != student.id)
                  .toList();
              _updateActiveStudents(updated);
              _syntaxController.text = StudentParser.formatAsSyntax(updated);
            },
            icon: const Icon(Icons.close_rounded, size: 18, color: AppColors.mutedSlate),
          ),
        ],
      ),
    );
  }

  Widget _buildSyntaxTab() {
    return ListView(
      key: const ValueKey('syntax_tab'),
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
      children: [
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: AppColors.surfaceTint,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.lightBorder),
          ),
          child: const Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(Icons.info_outline_rounded, color: AppColors.primaryBlue, size: 18),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Syntax: No. Student Name (one per line)',
                      style: TextStyle(
                        color: AppColors.deepNavy,
                        fontWeight: FontWeight.w700,
                        fontSize: 13.5,
                      ),
                    ),
                  ),
                ],
              ),
              SizedBox(height: 6),
              Text(
                'Accepted examples:\n'
                '1 Alice Johnson\n'
                '2. Benjamin Carter\n'
                '3) Chloe Bennett\n'
                '4 - Daniel Brooks',
                style: TextStyle(
                  color: AppColors.slateBlue,
                  fontSize: 12.5,
                  height: 1.4,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Write or Paste Roster',
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: AppColors.surfaceTint,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        '$_detectedSyntaxCount detected',
                        style: const TextStyle(
                          color: AppColors.primaryBlue,
                          fontWeight: FontWeight.w700,
                          fontSize: 12,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _syntaxController,
                  minLines: 9,
                  maxLines: 14,
                  decoration: const InputDecoration(
                    hintText: '1. Alice Johnson\n2. Benjamin Carter\n3. Chloe Bennett',
                    alignLabelWithHint: true,
                  ),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    OutlinedButton.icon(
                      onPressed: _pasteSyntaxFromClipboard,
                      icon: const Icon(Icons.content_paste_rounded, size: 17),
                      label: const Text('Paste'),
                    ),
                    OutlinedButton.icon(
                      onPressed: _importFromFile,
                      icon: const Icon(Icons.upload_file_rounded, size: 17),
                      label: const Text('File'),
                    ),
                    FilledButton.icon(
                      onPressed: _applySyntaxList,
                      icon: const Icon(Icons.check_rounded, size: 18),
                      label: const Text('Apply List'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildResultsTab(int activeCount) {
    return ListView(
      key: const ValueKey('results_tab'),
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Team Configuration ($activeCount active students)',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  children: [
                    ChoiceChip(
                      label: const Text('By Number of Teams'),
                      selected: _strategy == _SplitStrategy.byTeamCount,
                      onSelected: (_) =>
                          setState(() => _strategy = _SplitStrategy.byTeamCount),
                    ),
                    ChoiceChip(
                      label: const Text('By Students per Team'),
                      selected: _strategy == _SplitStrategy.byStudentsPerTeam,
                      onSelected: (_) =>
                          setState(() => _strategy = _SplitStrategy.byStudentsPerTeam),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        _strategy == _SplitStrategy.byTeamCount
                            ? 'Number of Teams'
                            : 'Students per Team',
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: AppColors.deepNavy,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    IconButton.outlined(
                      onPressed: () {
                        setState(() {
                          if (_strategy == _SplitStrategy.byTeamCount) {
                            _teamCount = max(2, _teamCount - 1);
                          } else {
                            _studentsPerTeam = max(2, _studentsPerTeam - 1);
                          }
                        });
                      },
                      icon: const Icon(Icons.remove_rounded, size: 18),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      child: Text(
                        _strategy == _SplitStrategy.byTeamCount
                            ? '$_teamCount'
                            : '$_studentsPerTeam',
                        style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                          color: AppColors.primaryBlue,
                        ),
                      ),
                    ),
                    IconButton.outlined(
                      onPressed: () {
                        setState(() {
                          if (_strategy == _SplitStrategy.byTeamCount) {
                            _teamCount = min(max(2, activeCount), _teamCount + 1);
                          } else {
                            _studentsPerTeam = min(max(2, activeCount), _studentsPerTeam + 1);
                          }
                        });
                      },
                      icon: const Icon(Icons.add_rounded, size: 18),
                    ),
                  ],
                ),
                const Divider(height: 20, color: AppColors.surfaceTint),
                Row(
                  children: [
                    Expanded(
                      child: CheckboxListTile(
                        contentPadding: EdgeInsets.zero,
                        dense: true,
                        title: const Text('Show #', style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600)),
                        value: _showNumbers,
                        activeColor: AppColors.primaryBlue,
                        controlAffinity: ListTileControlAffinity.leading,
                        onChanged: (v) => setState(() => _showNumbers = v ?? true),
                      ),
                    ),
                    Expanded(
                      child: CheckboxListTile(
                        contentPadding: EdgeInsets.zero,
                        dense: true,
                        title: const Text('Pick Leaders', style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600)),
                        value: _assignLeaders,
                        activeColor: AppColors.primaryBlue,
                        controlAffinity: ListTileControlAffinity.leading,
                        onChanged: (v) => setState(() => _assignLeaders = v ?? false),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: _generateTeams,
                        icon: const Icon(Icons.shuffle_rounded),
                        label: Text(
                          _generatedTeams.isEmpty
                              ? 'Generate Random Teams'
                              : 'Re-Shuffle Teams',
                        ),
                      ),
                    ),
                    if (_generatedTeams.isNotEmpty) ...[
                      const SizedBox(width: 8),
                      OutlinedButton.icon(
                        onPressed: _copyTeams,
                        icon: const Icon(Icons.copy_rounded, size: 18),
                        label: const Text('Copy'),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),
        if (_generatedTeams.isEmpty)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                children: [
                  const Icon(Icons.groups_rounded, size: 42, color: AppColors.skyBlue),
                  const SizedBox(height: 8),
                  Text(
                    'Ready to Generate Teams',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Tap "Generate Random Teams" above to automatically balance and shuffle your class.',
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
          )
        else
          for (var i = 0; i < _generatedTeams.length; i++) ...[
            _buildTeamCard(_generatedTeams[i]),
            if (i < _generatedTeams.length - 1) const SizedBox(height: 12),
          ],
      ],
    );
  }

  Widget _buildTeamCard(TeamGroup team) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.lightBorder, width: 1.4),
        boxShadow: [
          BoxShadow(
            color: AppColors.primaryBlue.withValues(alpha: 0.06),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [AppColors.primaryBlue, AppColors.royalBlue],
                  ),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  team.name,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                    fontSize: 13.5,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Text(
                '${team.members.length} students',
                style: const TextStyle(
                  color: AppColors.slateBlue,
                  fontWeight: FontWeight.w600,
                  fontSize: 13,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final member in team.members)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
                  decoration: BoxDecoration(
                    color: team.leaderId == member.id
                        ? AppColors.primaryBlue.withValues(alpha: 0.12)
                        : AppColors.surfaceTint,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: team.leaderId == member.id
                          ? AppColors.primaryBlue
                          : AppColors.lightBorder,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (_showNumbers) ...[
                        Text(
                          '#${member.number}',
                          style: const TextStyle(
                            color: AppColors.primaryBlue,
                            fontWeight: FontWeight.w800,
                            fontSize: 12.5,
                          ),
                        ),
                        const SizedBox(width: 6),
                      ],
                      Text(
                        member.name,
                        style: const TextStyle(
                          color: AppColors.deepNavy,
                          fontWeight: FontWeight.w600,
                          fontSize: 13.5,
                        ),
                      ),
                      if (team.leaderId == member.id) ...[
                        const SizedBox(width: 5),
                        const Icon(
                          Icons.star_rounded,
                          size: 16,
                          color: AppColors.primaryBlue,
                        ),
                      ],
                    ],
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _SubTabChip extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  const _SubTabChip({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 6),
          decoration: BoxDecoration(
            color: selected ? Colors.white : Colors.transparent,
            borderRadius: BorderRadius.circular(10),
            boxShadow: selected
                ? [
                    BoxShadow(
                      color: AppColors.primaryBlue.withValues(alpha: 0.12),
                      blurRadius: 6,
                      offset: const Offset(0, 2),
                    ),
                  ]
                : null,
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                size: 15,
                color: selected ? AppColors.primaryBlue : AppColors.slateBlue,
              ),
              const SizedBox(width: 4),
              Flexible(
                child: Text(
                  label,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: selected ? AppColors.primaryBlue : AppColors.slateBlue,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
