import 'dart:async';
import 'dart:math';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../models/classroom_models.dart';
import '../services/random_engine.dart';
import '../services/storage_service.dart';
import '../theme/app_theme.dart';

enum NumberPickerMode { singleOrMulti, teamDraw }

class RandomNumberScreen extends StatefulWidget {
  final StorageService storage;

  const RandomNumberScreen({super.key, required this.storage});

  @override
  State<RandomNumberScreen> createState() => _RandomNumberScreenState();
}

class _RandomNumberScreenState extends State<RandomNumberScreen> {
  final _fromController = TextEditingController(text: '1');
  final _toController = TextEditingController(text: '30');
  final _rng = Random();

  NumberPickerMode _mode = NumberPickerMode.singleOrMulti;
  int _from = 1;
  int _to = 30;
  bool _noRepeat = true;
  int _pickCount = 1;

  List<int> _remainingPool = [];
  List<int> _latestPicked = [];
  final List<int> _drawHistory = [];

  // Team draw mode state
  int _teamCount = 4;
  int _nextTeamCursor = 0;
  List<NumberTeamBucket> _teamBuckets = [];
  int? _lastUpdatedTeamIndex;

  bool _isRolling = false;
  List<int> _rollingPreview = [];
  Timer? _rollTimer;
  String? _rangeError;

  @override
  void initState() {
    super.initState();
    _initRange();
  }

  Future<void> _initRange() async {
    final (savedFrom, savedTo) = await widget.storage.loadNumberRange();
    if (!mounted) return;
    setState(() {
      _from = savedFrom;
      _to = savedTo;
      _fromController.text = '$savedFrom';
      _toController.text = '$savedTo';
      _resetAllPools();
    });
  }

  @override
  void dispose() {
    _rollTimer?.cancel();
    _fromController.dispose();
    _toController.dispose();
    super.dispose();
  }

  void _resetAllPools() {
    _rollTimer?.cancel();
    _isRolling = false;
    _rollingPreview = [];
    _remainingPool = RandomEngine.buildRangePool(_from, _to);
    _latestPicked = [];
    _drawHistory.clear();
    _nextTeamCursor = 0;
    _lastUpdatedTeamIndex = null;
    _teamBuckets = [
      for (var i = 0; i < _teamCount; i++)
        NumberTeamBucket(index: i + 1, name: 'Team ${i + 1}', numbers: const []),
    ];
  }

  void _applyRangeFromInputs({int? overrideFrom, int? overrideTo}) {
    final parsedFrom = overrideFrom ?? int.tryParse(_fromController.text.trim());
    final parsedTo = overrideTo ?? int.tryParse(_toController.text.trim());

    if (parsedFrom == null || parsedTo == null) {
      setState(() => _rangeError = 'Enter valid integers for From and To.');
      return;
    }
    if (parsedFrom > parsedTo) {
      setState(() => _rangeError = '"From" must be less than or equal to "To".');
      return;
    }
    if ((parsedTo - parsedFrom + 1) > 5000) {
      setState(() => _rangeError = 'Maximum range span is 5,000 numbers.');
      return;
    }

    if (overrideFrom != null) _fromController.text = '$overrideFrom';
    if (overrideTo != null) _toController.text = '$overrideTo';

    setState(() {
      _rangeError = null;
      _from = parsedFrom;
      _to = parsedTo;
      final total = _to - _from + 1;
      if (_teamCount > total && total >= 2) {
        _teamCount = total;
      }
      _resetAllPools();
    });
    widget.storage.saveNumberRange(parsedFrom, parsedTo);
  }

  void _updateTeamCount(int newCount) {
    final total = _to - _from + 1;
    final clamped = newCount.clamp(2, max(2, min(16, total))).toInt();
    setState(() {
      _teamCount = clamped;
      _resetAllPools();
    });
  }

  void _runAnimatedDraw({
    required int count,
    required VoidCallback onComplete,
    required List<int> Function() samplePreview,
  }) {
    _rollTimer?.cancel();
    setState(() {
      _isRolling = true;
      _rollingPreview = samplePreview();
    });

    var tick = 0;
    const totalTicks = 8;
    _rollTimer = Timer.periodic(const Duration(milliseconds: 45), (timer) {
      tick++;
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (tick < totalTicks) {
        setState(() {
          _rollingPreview = samplePreview();
        });
      } else {
        timer.cancel();
        HapticFeedback.mediumImpact();
        onComplete();
      }
    });
  }

  void _drawStandardNumbers() {
    if (_isRolling || _rangeError != null) return;
    if (_noRepeat && _remainingPool.isEmpty) {
      _showMessage('All numbers in $_from–$_to have been drawn. Tap Reset Pool.');
      return;
    }

    final result = RandomEngine.drawNumbers(
      remainingPool: _remainingPool,
      from: _from,
      to: _to,
      count: _pickCount,
      noRepeat: _noRepeat,
      random: _rng,
    );

    if (result.picked.isEmpty) return;

    _runAnimatedDraw(
      count: result.picked.length,
      samplePreview: () => [
        for (var i = 0; i < result.picked.length; i++)
          _from + _rng.nextInt(_to - _from + 1),
      ],
      onComplete: () {
        setState(() {
          _isRolling = false;
          _rollingPreview = [];
          _latestPicked = result.picked;
          _remainingPool = result.remaining;
          _drawHistory.insertAll(0, result.picked.reversed);
        });
      },
    );
  }

  void _drawNextNumberToTeam({int? specificTeamIndex}) {
    if (_isRolling || _rangeError != null) return;
    if (_remainingPool.isEmpty) {
      _showMessage('All numbers have been assigned to teams!');
      return;
    }

    final result = RandomEngine.drawNumbers(
      remainingPool: _remainingPool,
      from: _from,
      to: _to,
      count: 1,
      noRepeat: true,
      random: _rng,
    );
    if (result.picked.isEmpty) return;

    final targetIdx = specificTeamIndex ?? (_nextTeamCursor % _teamBuckets.length);

    _runAnimatedDraw(
      count: 1,
      samplePreview: () => [_from + _rng.nextInt(_to - _from + 1)],
      onComplete: () {
        final chosen = result.picked.first;
        setState(() {
          _isRolling = false;
          _rollingPreview = [];
          _latestPicked = [chosen];
          _remainingPool = result.remaining;
          _drawHistory.insert(0, chosen);

          final oldBucket = _teamBuckets[targetIdx];
          _teamBuckets[targetIdx] = oldBucket.copyWith(
            numbers: [...oldBucket.numbers, chosen],
          );
          _lastUpdatedTeamIndex = targetIdx;
          if (specificTeamIndex == null) {
            _nextTeamCursor = (targetIdx + 1) % _teamBuckets.length;
          }
        });
      },
    );
  }

  void _autoSplitAllIntoTeams() {
    if (_isRolling || _rangeError != null) return;
    final allNumbers = RandomEngine.buildRangePool(_from, _to);
    if (allNumbers.isEmpty) return;

    HapticFeedback.mediumImpact();
    final buckets = RandomEngine.splitNumbersIntoTeams(
      numbers: allNumbers,
      teamCount: _teamCount,
      random: _rng,
    );
    setState(() {
      _teamBuckets = buckets;
      _remainingPool = [];
      _latestPicked = [];
      _lastUpdatedTeamIndex = null;
      _nextTeamCursor = 0;
    });
  }

  void _copyTeamBuckets() {
    final hasAny = _teamBuckets.any((b) => b.numbers.isNotEmpty);
    if (!hasAny) {
      _showMessage('Draw or generate teams first before copying.');
      return;
    }
    final text = RandomEngine.formatNumberTeamsForClipboard(_teamBuckets);
    Clipboard.setData(ClipboardData(text: text));
    _showMessage('Team numbers copied to clipboard!');
  }

  void _showMessage(String text) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
  }

  @override
  Widget build(BuildContext context) {
    final total = max(0, _to - _from + 1);
    final used = total - _remainingPool.length;
    final progress = total > 0 ? (used / total).clamp(0.0, 1.0) : 0.0;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Random Number Picker'),
        actions: [
          TextButton.icon(
            onPressed: () {
              setState(_resetAllPools);
              _showMessage('Number pool reset for $_from–$_to.');
            },
            icon: const Icon(Icons.refresh_rounded, size: 18),
            label: const Text('Reset'),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
        children: [
          _buildRangeCard(),
          const SizedBox(height: 14),
          _buildModeSwitcher(),
          const SizedBox(height: 14),
          if (_mode == NumberPickerMode.singleOrMulti) ...[
            _buildStandardHeroCard(total, progress),
            const SizedBox(height: 14),
            _buildStandardControls(),
            const SizedBox(height: 14),
            if (_drawHistory.isNotEmpty) _buildHistoryCard(),
            if (_noRepeat && total <= 120) ...[
              const SizedBox(height: 14),
              _buildPoolGridCard(),
            ],
          ] else ...[
            _buildTeamDrawHeroCard(total, progress),
            const SizedBox(height: 14),
            _buildTeamBucketsSection(),
          ],
        ],
      ),
    );
  }

  Widget _buildRangeCard() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(
                  Icons.tune_rounded,
                  color: AppColors.primaryBlue,
                  size: 20,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Number Range',
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: AppColors.surfaceTint,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    '$_from – $_to (${max(0, _to - _from + 1)})',
                    style: const TextStyle(
                      color: AppColors.primaryBlue,
                      fontWeight: FontWeight.w700,
                      fontSize: 12.5,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _fromController,
                    keyboardType: const TextInputType.numberWithOptions(signed: true),
                    inputFormatters: [
                      FilteringTextInputFormatter.allow(RegExp(r'^-?\d*')),
                    ],
                    decoration: const InputDecoration(
                      labelText: 'From',
                      prefixIcon: Icon(Icons.first_page_rounded, size: 18),
                    ),
                    onSubmitted: (_) => _applyRangeFromInputs(),
                  ),
                ),
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 10),
                  child: Icon(Icons.arrow_forward_rounded, color: AppColors.slateBlue),
                ),
                Expanded(
                  child: TextField(
                    controller: _toController,
                    keyboardType: const TextInputType.numberWithOptions(signed: true),
                    inputFormatters: [
                      FilteringTextInputFormatter.allow(RegExp(r'^-?\d*')),
                    ],
                    decoration: const InputDecoration(
                      labelText: 'To',
                      prefixIcon: Icon(Icons.last_page_rounded, size: 18),
                    ),
                    onSubmitted: (_) => _applyRangeFromInputs(),
                  ),
                ),
                const SizedBox(width: 10),
                FilledButton(
                  onPressed: _applyRangeFromInputs,
                  style: FilledButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
                  ),
                  child: const Text('Apply'),
                ),
              ],
            ),
            if (_rangeError != null) ...[
              const SizedBox(height: 8),
              Text(
                _rangeError!,
                style: const TextStyle(
                  color: AppColors.royalBlue,
                  fontWeight: FontWeight.w600,
                  fontSize: 12.5,
                ),
              ),
            ],
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                for (final preset in const [(1, 20), (1, 30), (1, 40), (1, 50)])
                  ChoiceChip(
                    label: Text('${preset.$1}–${preset.$2}'),
                    selected: _from == preset.$1 && _to == preset.$2,
                    onSelected: (_) => _applyRangeFromInputs(
                      overrideFrom: preset.$1,
                      overrideTo: preset.$2,
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildModeSwitcher() {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: AppColors.surfaceTint,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.lightBorder),
      ),
      child: Row(
        children: [
          Expanded(
            child: _ModeTab(
              label: 'Pick Numbers',
              icon: Icons.pin_rounded,
              selected: _mode == NumberPickerMode.singleOrMulti,
              onTap: () => setState(() => _mode = NumberPickerMode.singleOrMulti),
            ),
          ),
          const SizedBox(width: 4),
          Expanded(
            child: _ModeTab(
              label: 'Team Draw',
              icon: Icons.groups_2_rounded,
              selected: _mode == NumberPickerMode.teamDraw,
              onTap: () => setState(() => _mode = NumberPickerMode.teamDraw),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStandardHeroCard(int total, double progress) {
    final displayNumbers = _isRolling ? _rollingPreview : _latestPicked;

    return Container(
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Colors.white, Color(0xFFF0F6FF)],
        ),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: AppColors.primaryBlue.withValues(alpha: 0.35), width: 1.6),
        boxShadow: [
          BoxShadow(
            color: AppColors.primaryBlue.withValues(alpha: 0.08),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      padding: const EdgeInsets.fromLTRB(20, 22, 20, 20),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  _isRolling
                      ? 'DRAWING...'
                      : (displayNumbers.isEmpty ? 'READY TO PICK' : 'SELECTED NUMBER'),
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppColors.primaryBlue,
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.1,
                  ),
                ),
              ),
              if (_noRepeat) ...[
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    'Remaining: ${_remainingPool.length} / $total',
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.end,
                    style: const TextStyle(
                      color: AppColors.slateBlue,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 18),
          if (displayNumbers.isEmpty)
            Container(
              width: 112,
              height: 112,
              decoration: BoxDecoration(
                color: AppColors.surfaceTint,
                shape: BoxShape.circle,
                border: Border.all(color: AppColors.lightBorder, width: 2),
              ),
              alignment: Alignment.center,
              child: const Text(
                '?',
                style: TextStyle(
                  fontSize: 48,
                  fontWeight: FontWeight.w800,
                  color: AppColors.primaryBlue,
                ),
              ),
            )
          else if (displayNumbers.length == 1)
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 220),
              transitionBuilder: (child, anim) =>
                  ScaleTransition(scale: anim, child: child),
              child: Container(
                key: ValueKey('single_${displayNumbers.first}_$_isRolling'),
                width: 126,
                height: 126,
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [AppColors.primaryBlue, AppColors.royalBlue],
                  ),
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: AppColors.primaryBlue.withValues(alpha: 0.28),
                      blurRadius: 18,
                      offset: const Offset(0, 8),
                    ),
                  ],
                ),
                alignment: Alignment.center,
                child: Text(
                  '${displayNumbers.first}',
                  style: TextStyle(
                    fontSize: displayNumbers.first.abs() >= 1000 ? 34 : 46,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                  ),
                ),
              ),
            )
          else
            Wrap(
              spacing: 10,
              runSpacing: 10,
              alignment: WrapAlignment.center,
              children: [
                for (final n in displayNumbers)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [AppColors.primaryBlue, AppColors.royalBlue],
                      ),
                      borderRadius: BorderRadius.circular(18),
                      boxShadow: [
                        BoxShadow(
                          color: AppColors.primaryBlue.withValues(alpha: 0.22),
                          blurRadius: 10,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: Text(
                      '$n',
                      style: const TextStyle(
                        fontSize: 28,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                      ),
                    ),
                  ),
              ],
            ),
          if (_noRepeat) ...[
            const SizedBox(height: 18),
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: LinearProgressIndicator(
                value: progress,
                minHeight: 7,
                backgroundColor: AppColors.surfaceTint,
                valueColor: const AlwaysStoppedAnimation(AppColors.primaryBlue),
              ),
            ),
          ],
          const SizedBox(height: 18),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: (_isRolling || (_noRepeat && _remainingPool.isEmpty))
                  ? null
                  : _drawStandardNumbers,
              icon: Icon(
                _noRepeat && _remainingPool.isEmpty
                    ? Icons.check_circle_outline_rounded
                    : Icons.casino_rounded,
              ),
              label: Text(
                _noRepeat && _remainingPool.isEmpty
                    ? 'All Numbers Drawn — Tap Reset'
                    : (_pickCount == 1
                        ? 'Pick Random Number'
                        : 'Pick $_pickCount Random Numbers'),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStandardControls() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'No-Repeat Mode',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(height: 2),
                      const Text(
                        'Avoid drawing the same number twice until reset.',
                        style: TextStyle(color: AppColors.slateBlue, fontSize: 12.5),
                      ),
                    ],
                  ),
                ),
                Switch(
                  value: _noRepeat,
                  onChanged: (val) {
                    setState(() {
                      _noRepeat = val;
                      _resetAllPools();
                    });
                  },
                ),
              ],
            ),
            const Divider(height: 22, color: AppColors.surfaceTint),
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Pick count',
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
                for (final cnt in const [1, 2, 3, 5])
                  Padding(
                    padding: const EdgeInsets.only(left: 6),
                    child: ChoiceChip(
                      label: Text('$cnt'),
                      selected: _pickCount == cnt,
                      onSelected: (_) => setState(() => _pickCount = cnt),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHistoryCard() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Draw History (${_drawHistory.length})',
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
                TextButton(
                  onPressed: () => setState(() => _drawHistory.clear()),
                  child: const Text('Clear Log'),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (var i = 0; i < _drawHistory.length; i++)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
                    decoration: BoxDecoration(
                      color: i == 0 ? AppColors.primaryBlue : AppColors.surfaceTint,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: i == 0 ? AppColors.primaryBlue : AppColors.lightBorder,
                      ),
                    ),
                    child: Text(
                      '${_drawHistory[i]}',
                      style: TextStyle(
                        color: i == 0 ? Colors.white : AppColors.deepNavy,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPoolGridCard() {
    final all = RandomEngine.buildRangePool(_from, _to);
    final remainingSet = _remainingPool.toSet();
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Remaining Pool (${_remainingPool.length} available)',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final n in all)
                  Container(
                    width: 40,
                    height: 34,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: remainingSet.contains(n)
                          ? Colors.white
                          : AppColors.surfaceTint,
                      borderRadius: BorderRadius.circular(9),
                      border: Border.all(
                        color: remainingSet.contains(n)
                            ? AppColors.primaryBlue.withValues(alpha: 0.45)
                            : AppColors.lightBorder,
                      ),
                    ),
                    child: Text(
                      '$n',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: remainingSet.contains(n)
                            ? AppColors.deepNavy
                            : AppColors.mutedSlate,
                        decoration: remainingSet.contains(n)
                            ? null
                            : TextDecoration.lineThrough,
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTeamDrawHeroCard(int total, double progress) {
    final activeTeamName = _teamBuckets.isNotEmpty
        ? _teamBuckets[_nextTeamCursor % _teamBuckets.length].name
        : 'Team 1';
    final displayNumber =
        _isRolling && _rollingPreview.isNotEmpty
            ? _rollingPreview.first
            : (_latestPicked.isNotEmpty ? _latestPicked.first : null);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Divide $_from–$_to into Teams',
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  '${_remainingPool.length} left',
                  style: const TextStyle(
                    color: AppColors.primaryBlue,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            const Text(
              'Every number is assigned at most once across all teams.',
              style: TextStyle(color: AppColors.slateBlue, fontSize: 12.5),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                const Text(
                  'Teams:',
                  style: TextStyle(
                    color: AppColors.deepNavy,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(width: 10),
                IconButton.outlined(
                  onPressed: _teamCount > 2 ? () => _updateTeamCount(_teamCount - 1) : null,
                  icon: const Icon(Icons.remove_rounded, size: 18),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  child: Text(
                    '$_teamCount',
                    style: const TextStyle(
                      fontSize: 19,
                      fontWeight: FontWeight.w800,
                      color: AppColors.primaryBlue,
                    ),
                  ),
                ),
                IconButton.outlined(
                  onPressed: _teamCount < min(16, max(2, total))
                      ? () => _updateTeamCount(_teamCount + 1)
                      : null,
                  icon: const Icon(Icons.add_rounded, size: 18),
                ),
                const Spacer(),
                if (displayNumber != null)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                    decoration: BoxDecoration(
                      color: AppColors.primaryBlue,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Text(
                      '#$displayNumber',
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w800,
                        fontSize: 16,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: LinearProgressIndicator(
                value: progress,
                minHeight: 7,
                backgroundColor: AppColors.surfaceTint,
                valueColor: const AlwaysStoppedAnimation(AppColors.primaryBlue),
              ),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  flex: 3,
                  child: FilledButton.icon(
                    onPressed: (_isRolling || _remainingPool.isEmpty)
                        ? null
                        : () => _drawNextNumberToTeam(),
                    icon: const Icon(Icons.navigate_next_rounded),
                    label: Text(
                      _remainingPool.isEmpty
                          ? 'Complete'
                          : 'Draw for $activeTeamName',
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  flex: 2,
                  child: OutlinedButton.icon(
                    onPressed: _isRolling ? null : _autoSplitAllIntoTeams,
                    icon: const Icon(Icons.auto_awesome_rounded, size: 17),
                    label: const Text(
                      'Auto Split All',
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTeamBucketsSection() {
    final hasAny = _teamBuckets.any((b) => b.numbers.isNotEmpty);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                'Team Assignments',
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ),
            if (hasAny)
              TextButton.icon(
                onPressed: _copyTeamBuckets,
                icon: const Icon(Icons.copy_rounded, size: 17),
                label: const Text('Copy All'),
              ),
          ],
        ),
        const SizedBox(height: 8),
        for (var i = 0; i < _teamBuckets.length; i++) ...[
          _buildSingleNumberBucketCard(_teamBuckets[i], i),
          if (i < _teamBuckets.length - 1) const SizedBox(height: 10),
        ],
      ],
    );
  }

  Widget _buildSingleNumberBucketCard(NumberTeamBucket bucket, int index) {
    final isHighlighted = _lastUpdatedTeamIndex == index;
    final isNextUp = _remainingPool.isNotEmpty &&
        (_nextTeamCursor % _teamBuckets.length) == index;

    return AnimatedContainer(
      duration: const Duration(milliseconds: 220),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: isHighlighted ? const Color(0xFFF0F6FF) : Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: isHighlighted || isNextUp
              ? AppColors.primaryBlue
              : AppColors.lightBorder,
          width: isHighlighted ? 1.8 : 1.2,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: AppColors.primaryBlue,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  bucket.name,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  '${bucket.numbers.length} members',
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppColors.slateBlue,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              if (_remainingPool.isNotEmpty)
                TextButton(
                  onPressed: _isRolling
                      ? null
                      : () => _drawNextNumberToTeam(specificTeamIndex: index),
                  style: TextButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                  ),
                  child: const Text('+ Draw here'),
                ),
            ],
          ),
          const SizedBox(height: 10),
          if (bucket.numbers.isEmpty)
            const Text(
              'No numbers assigned yet.',
              style: TextStyle(color: AppColors.mutedSlate, fontSize: 13),
            )
          else
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (var idx = 0; idx < bucket.numbers.length; idx++)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      color: (isHighlighted && idx == bucket.numbers.length - 1)
                          ? AppColors.primaryBlue
                          : AppColors.surfaceTint,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: AppColors.lightBorder),
                    ),
                    child: Text(
                      '#${bucket.numbers[idx]}',
                      style: TextStyle(
                        color: (isHighlighted && idx == bucket.numbers.length - 1)
                            ? Colors.white
                            : AppColors.deepNavy,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
              ],
            ),
        ],
      ),
    );
  }
}

class _ModeTab extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  const _ModeTab({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
        decoration: BoxDecoration(
          color: selected ? Colors.white : Colors.transparent,
          borderRadius: BorderRadius.circular(12),
          boxShadow: selected
              ? [
                  BoxShadow(
                    color: AppColors.primaryBlue.withValues(alpha: 0.12),
                    blurRadius: 8,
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
              size: 16,
              color: selected ? AppColors.primaryBlue : AppColors.slateBlue,
            ),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                label,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: selected ? AppColors.primaryBlue : AppColors.slateBlue,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
