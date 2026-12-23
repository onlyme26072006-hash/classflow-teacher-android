import 'dart:math';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../models/classroom_models.dart';
import '../services/random_engine.dart';
import '../services/student_parser.dart';
import '../theme/app_theme.dart';

class SpinningWheelScreen extends StatefulWidget {
  final List<WheelItem> items;
  final bool autoRemoveWinner;
  final List<ClassRoster> rosters;
  final String activeRosterId;
  final ValueChanged<List<WheelItem>> onItemsChanged;
  final ValueChanged<bool> onAutoRemoveChanged;

  const SpinningWheelScreen({
    super.key,
    required this.items,
    required this.autoRemoveWinner,
    required this.rosters,
    required this.activeRosterId,
    required this.onItemsChanged,
    required this.onAutoRemoveChanged,
  });

  @override
  State<SpinningWheelScreen> createState() => _SpinningWheelScreenState();
}

class _SpinningWheelScreenState extends State<SpinningWheelScreen>
    with SingleTickerProviderStateMixin {
  final _itemInputController = TextEditingController();
  final _rng = Random();

  late AnimationController _spinController;
  Animation<double>? _rotationAnimation;

  double _currentRotation = 0.0;
  int _lastTickedSlice = -1;
  bool _isSpinning = false;
  final List<String> _winnerHistory = [];
  String? _lastWinnerLabel;

  List<WheelItem> get _activeItems =>
      widget.items.where((item) => !item.isEliminated).toList();

  List<WheelItem> get _removedItems =>
      widget.items.where((item) => item.isEliminated).toList();

  @override
  void initState() {
    super.initState();
    _spinController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 4200),
    )..addListener(_onSpinTick);
  }

  @override
  void dispose() {
    _spinController.removeListener(_onSpinTick);
    _spinController.dispose();
    _itemInputController.dispose();
    super.dispose();
  }

  void _onSpinTick() {
    if (_rotationAnimation == null) return;
    final active = _activeItems;
    final nextRot = _rotationAnimation!.value;
    final sliceIdx = active.isEmpty
        ? -1
        : RandomEngine.wheelSliceIndexAtRotation(
            rotationRadians: nextRot,
            itemCount: active.length,
          );
    if (sliceIdx != _lastTickedSlice && sliceIdx != -1) {
      _lastTickedSlice = sliceIdx;
      HapticFeedback.selectionClick();
    }
    setState(() {
      _currentRotation = nextRot;
    });
  }

  Future<void> _spinWheel() async {
    final active = _activeItems;
    if (_isSpinning) return;
    if (active.isEmpty) {
      _showMessage('Add at least 1 active item to spin the wheel.');
      return;
    }

    final targetIndex = _rng.nextInt(active.length);
    final endRotation = RandomEngine.computeWheelTargetRotation(
      currentRotation: _currentRotation,
      targetIndex: targetIndex,
      itemCount: active.length,
      extraFullTurns: 6 + _rng.nextInt(3),
      random: _rng,
    );

    _rotationAnimation = Tween<double>(
      begin: _currentRotation,
      end: endRotation,
    ).animate(
      CurvedAnimation(
        parent: _spinController,
        curve: Curves.easeOutQuart,
      ),
    );

    setState(() {
      _isSpinning = true;
      _lastTickedSlice = -1;
    });

    await _spinController.forward(from: 0.0);
    if (!mounted) return;

    final landedIndex = RandomEngine.wheelSliceIndexAtRotation(
      rotationRadians: _currentRotation,
      itemCount: active.length,
    );
    final winner = active[landedIndex.clamp(0, active.length - 1)];

    HapticFeedback.heavyImpact();
    setState(() {
      _isSpinning = false;
      _lastWinnerLabel = winner.label;
      _winnerHistory.insert(0, winner.label);
    });

    if (widget.autoRemoveWinner) {
      _eliminateItem(winner.id);
    }

    await _showWinnerDialog(winner, wasAutoRemoved: widget.autoRemoveWinner);
  }

  void _eliminateItem(String id) {
    final updated = widget.items
        .map((item) => item.id == id ? item.copyWith(isEliminated: true) : item)
        .toList();
    widget.onItemsChanged(updated);
  }

  void _restoreItem(String id) {
    final updated = widget.items
        .map((item) => item.id == id ? item.copyWith(isEliminated: false) : item)
        .toList();
    widget.onItemsChanged(updated);
  }

  void _restoreAllItems() {
    final updated = widget.items
        .map((item) => item.copyWith(isEliminated: false))
        .toList();
    widget.onItemsChanged(updated);
    _showMessage('Restored all removed items to the wheel.');
  }

  void _addSingleItem() {
    final label = _itemInputController.text.trim();
    if (label.isEmpty) {
      _showMessage('Enter an item name to add.');
      return;
    }
    final newItem = WheelItem(
      id: 'w_${DateTime.now().microsecondsSinceEpoch}',
      label: label,
    );
    widget.onItemsChanged([...widget.items, newItem]);
    _itemInputController.clear();
  }

  Future<void> _showBulkPasteDialog() async {
    final ctrl = TextEditingController();
    final raw = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Add Multiple Wheel Items'),
        content: TextField(
          controller: ctrl,
          minLines: 6,
          maxLines: 10,
          autofocus: true,
          decoration: const InputDecoration(
            hintText: 'One item per line:\nAlice Johnson\nBenjamin Carter\nBonus +2 Points',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, ctrl.text),
            child: const Text('Add Items'),
          ),
        ],
      ),
    );
    if (raw == null || raw.trim().isEmpty) return;

    final parsed = StudentParser.parse(raw);
    final newItems = <WheelItem>[];
    for (var i = 0; i < parsed.students.length; i++) {
      final line = parsed.students[i].name;
      if (line.isNotEmpty) {
        newItems.add(
          WheelItem(
            id: 'wb_${DateTime.now().microsecondsSinceEpoch}_$i',
            label: line,
          ),
        );
      }
    }
    if (newItems.isEmpty) return;
    widget.onItemsChanged([...widget.items, ...newItems]);
    _showMessage('Added ${newItems.length} items to the wheel.');
  }

  void _importActiveRosterToWheel() {
    final activeRoster = widget.rosters.firstWhere(
      (r) => r.id == widget.activeRosterId,
      orElse: () => widget.rosters.first,
    );
    final included = activeRoster.students.where((s) => s.isIncluded).toList();
    if (included.isEmpty) {
      _showMessage('No active students in "${activeRoster.title}" to import.');
      return;
    }
    final imported = [
      for (var i = 0; i < included.length; i++)
        WheelItem(
          id: 'ws_${DateTime.now().microsecondsSinceEpoch}_$i',
          label: included[i].name,
        ),
    ];
    widget.onItemsChanged(imported);
    _showMessage('Loaded ${imported.length} students from "${activeRoster.title}".');
  }

  Future<void> _showWinnerDialog(
    WheelItem winner, {
    required bool wasAutoRemoved,
  }) async {
    await showDialog<void>(
      context: context,
      builder: (ctx) => Dialog(
        child: Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(24),
            gradient: const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Colors.white, Color(0xFFF1F7FF)],
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 60,
                height: 60,
                decoration: BoxDecoration(
                  color: AppColors.primaryBlue.withValues(alpha: 0.12),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.emoji_events_rounded,
                  color: AppColors.primaryBlue,
                  size: 32,
                ),
              ),
              const SizedBox(height: 14),
              const Text(
                'LANDED ON',
                style: TextStyle(
                  color: AppColors.primaryBlue,
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.2,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                winner.label,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: AppColors.deepNavy,
                  fontSize: 24,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: AppColors.surfaceTint,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  wasAutoRemoved
                      ? 'Automatically removed from remaining slices'
                      : 'Still active on the wheel',
                  style: const TextStyle(
                    color: AppColors.slateBlue,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const SizedBox(height: 20),
              if (wasAutoRemoved) ...[
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () {
                          _restoreItem(winner.id);
                          Navigator.pop(ctx);
                        },
                        child: const Text('Undo & Keep'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: FilledButton(
                        onPressed: () => Navigator.pop(ctx),
                        child: const Text('Done'),
                      ),
                    ),
                  ],
                ),
              ] else ...[
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () {
                          _eliminateItem(winner.id);
                          Navigator.pop(ctx);
                          _showMessage('Removed "${winner.label}" from the wheel.');
                        },
                        child: const Text('Remove Item'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: FilledButton(
                        onPressed: () => Navigator.pop(ctx),
                        child: const Text('Keep Item'),
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  void _showMessage(String text) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
  }

  @override
  Widget build(BuildContext context) {
    final active = _activeItems;
    final removed = _removedItems;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Spinning Wheel'),
        actions: [
          if (removed.isNotEmpty)
            TextButton.icon(
              onPressed: _isSpinning ? null : _restoreAllItems,
              icon: const Icon(Icons.restore_rounded, size: 18),
              label: Text('Restore (${removed.length})'),
            ),
          const SizedBox(width: 8),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
        children: [
          _buildWheelSettingsBar(active.length, removed.length),
          const SizedBox(height: 14),
          _buildWheelStage(active),
          const SizedBox(height: 14),
          _buildAddItemCard(),
          const SizedBox(height: 14),
          _buildActiveItemsCard(active),
          if (removed.isNotEmpty) ...[
            const SizedBox(height: 14),
            _buildRemovedItemsCard(removed),
          ],
          if (_winnerHistory.isNotEmpty) ...[
            const SizedBox(height: 14),
            _buildSpinHistoryCard(),
          ],
        ],
      ),
    );
  }

  Widget _buildWheelSettingsBar(int activeCount, int removedCount) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Auto-remove landed item',
                    style: TextStyle(
                      color: AppColors.deepNavy,
                      fontWeight: FontWeight.w700,
                      fontSize: 14.5,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '$activeCount active • $removedCount removed',
                    style: const TextStyle(
                      color: AppColors.slateBlue,
                      fontSize: 12.5,
                    ),
                  ),
                ],
              ),
            ),
            Switch(
              value: widget.autoRemoveWinner,
              onChanged: _isSpinning ? null : widget.onAutoRemoveChanged,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildWheelStage(List<WheelItem> active) {
    final screenW = MediaQuery.sizeOf(context).width;
    final wheelSize = min(screenW - 56, 330.0);

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 20),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Colors.white, Color(0xFFF1F7FF)],
        ),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: AppColors.lightBorder, width: 1.5),
        boxShadow: [
          BoxShadow(
            color: AppColors.primaryBlue.withValues(alpha: 0.08),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        children: [
          if (_lastWinnerLabel != null)
            Container(
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
              decoration: BoxDecoration(
                color: AppColors.surfaceTint,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: AppColors.lightBorder),
              ),
              child: Text(
                'Last pick: $_lastWinnerLabel',
                style: const TextStyle(
                  color: AppColors.primaryBlue,
                  fontWeight: FontWeight.w700,
                  fontSize: 13,
                ),
              ),
            ),
          SizedBox(
            width: wheelSize,
            height: wheelSize + 18,
            child: Stack(
              alignment: Alignment.center,
              children: [
                Positioned(
                  top: 18,
                  child: GestureDetector(
                    onTap: _spinWheel,
                    child: SizedBox(
                      width: wheelSize,
                      height: wheelSize,
                      child: CustomPaint(
                        painter: _WheelCanvasPainter(
                          items: active,
                          rotationRadians: _currentRotation,
                        ),
                      ),
                    ),
                  ),
                ),
                // Top pointer triangle
                Positioned(
                  top: 2,
                  child: CustomPaint(
                    size: const Size(28, 26),
                    painter: _PointerPainter(),
                  ),
                ),
                // Center SPIN hub button
                Positioned(
                  top: 18 + (wheelSize / 2) - 34,
                  child: GestureDetector(
                    onTap: _spinWheel,
                    child: Container(
                      width: 68,
                      height: 68,
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [AppColors.primaryBlue, AppColors.royalBlue],
                        ),
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.white, width: 4),
                        boxShadow: [
                          BoxShadow(
                            color: AppColors.deepNavy.withValues(alpha: 0.25),
                            blurRadius: 10,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        _isSpinning ? '...' : 'SPIN',
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w900,
                          fontSize: 14,
                          letterSpacing: 0.8,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: (_isSpinning || active.isEmpty) ? null : _spinWheel,
              icon: const Icon(Icons.play_arrow_rounded),
              label: Text(
                active.isEmpty
                    ? 'No Active Items — Add or Restore'
                    : (_isSpinning ? 'Spinning...' : 'Spin the Wheel'),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAddItemCard() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Add Wheel Entries',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _itemInputController,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: const InputDecoration(
                      hintText: 'Enter student, topic, or reward...',
                      contentPadding: EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                    ),
                    onSubmitted: (_) => _addSingleItem(),
                  ),
                ),
                const SizedBox(width: 8),
                FilledButton(
                  onPressed: _isSpinning ? null : _addSingleItem,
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
                  onPressed: _isSpinning ? null : _importActiveRosterToWheel,
                  icon: const Icon(Icons.school_rounded, size: 17),
                  label: const Text('Import Students'),
                ),
                OutlinedButton.icon(
                  onPressed: _isSpinning ? null : _showBulkPasteDialog,
                  icon: const Icon(Icons.playlist_add_rounded, size: 17),
                  label: const Text('Bulk Add'),
                ),
                if (widget.items.isNotEmpty)
                  TextButton(
                    onPressed: _isSpinning
                        ? null
                        : () {
                            widget.onItemsChanged([]);
                            setState(() {
                              _lastWinnerLabel = null;
                            });
                          },
                    child: const Text('Clear All'),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildActiveItemsCard(List<WheelItem> active) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Active Items (${active.length})',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 10),
            if (active.isEmpty)
              const Text(
                'All items have been removed or cleared. Add new items or restore removed ones.',
                style: TextStyle(color: AppColors.slateBlue, fontSize: 13),
              )
            else
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (var i = 0; i < active.length; i++)
                    InputChip(
                      label: Text(active[i].label),
                      backgroundColor: AppColors.surfaceTint,
                      deleteIcon: const Icon(Icons.close_rounded, size: 16),
                      onDeleted: _isSpinning
                          ? null
                          : () {
                              final updated = widget.items
                                  .where((item) => item.id != active[i].id)
                                  .toList();
                              widget.onItemsChanged(updated);
                            },
                    ),
                ],
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildRemovedItemsCard(List<WheelItem> removed) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Removed After Spin (${removed.length})',
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
                TextButton(
                  onPressed: _isSpinning ? null : _restoreAllItems,
                  child: const Text('Restore All'),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final item in removed)
                  ActionChip(
                    avatar: const Icon(
                      Icons.add_circle_outline_rounded,
                      size: 16,
                      color: AppColors.primaryBlue,
                    ),
                    label: Text(
                      item.label,
                      style: const TextStyle(color: AppColors.slateBlue),
                    ),
                    onPressed: _isSpinning ? null : () => _restoreItem(item.id),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSpinHistoryCard() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Spin History (${_winnerHistory.length})',
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
                TextButton(
                  onPressed: () => setState(() => _winnerHistory.clear()),
                  child: const Text('Clear'),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (var i = 0; i < _winnerHistory.length; i++)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
                    decoration: BoxDecoration(
                      color: i == 0 ? AppColors.primaryBlue : AppColors.surfaceTint,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      '${_winnerHistory.length - i}. ${_winnerHistory[i]}',
                      style: TextStyle(
                        color: i == 0 ? Colors.white : AppColors.deepNavy,
                        fontWeight: FontWeight.w700,
                        fontSize: 12.5,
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
}

class _WheelCanvasPainter extends CustomPainter {
  final List<WheelItem> items;
  final double rotationRadians;

  const _WheelCanvasPainter({
    required this.items,
    required this.rotationRadians,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = min(size.width, size.height) / 2 - 8;

    // Outer shadow & bezel ring
    canvas.drawCircle(
      center + const Offset(0, 4),
      radius + 6,
      Paint()
        ..color = AppColors.primaryBlue.withValues(alpha: 0.16)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 10),
    );
    canvas.drawCircle(
      center,
      radius + 6,
      Paint()..color = AppColors.deepNavy,
    );

    if (items.isEmpty) {
      canvas.drawCircle(center, radius, Paint()..color = AppColors.surfaceTint);
      final tp = TextPainter(
        text: const TextSpan(
          text: 'Empty Wheel',
          style: TextStyle(
            color: AppColors.slateBlue,
            fontWeight: FontWeight.w700,
            fontSize: 15,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, center - Offset(tp.width / 2, tp.height / 2));
      return;
    }

    final n = items.length;
    final sweep = (2 * pi) / n;
    final rect = Rect.fromCircle(center: center, radius: radius);

    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(rotationRadians);
    canvas.translate(-center.dx, -center.dy);

    for (var i = 0; i < n; i++) {
      final startAngle = i * sweep;
      var color = AppColors.wheelSlices[i % AppColors.wheelSlices.length];
      // Prevent last slice from matching slice 0 color on wraparound.
      if (i == n - 1 && n > 1 && color == AppColors.wheelSlices[0]) {
        color = AppColors.wheelSlices[3];
      }

      canvas.drawArc(
        rect,
        startAngle,
        sweep,
        true,
        Paint()..color = color,
      );

      // Subtle slice divider
      canvas.drawArc(
        rect,
        startAngle,
        sweep,
        true,
        Paint()
          ..color = AppColors.deepNavy.withValues(alpha: 0.18)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2,
      );

      // Label rotated along slice center angle
      final midAngle = startAngle + sweep / 2;
      final textColor = AppColors.wheelTextColorFor(color);
      final fontSize = n > 16 ? 10.0 : (n > 10 ? 11.5 : 12.2);
      final maxTextWidth = radius * 0.65;

      final tp = TextPainter(
        text: TextSpan(
          text: items[i].label,
          style: TextStyle(
            color: textColor,
            fontWeight: FontWeight.w700,
            fontSize: fontSize,
          ),
        ),
        maxLines: 1,
        ellipsis: '…',
        textDirection: TextDirection.ltr,
      )..layout(maxWidth: maxTextWidth);

      canvas.save();
      canvas.translate(center.dx, center.dy);
      canvas.rotate(midAngle);
      tp.paint(
        canvas,
        Offset(radius * 0.28, -tp.height / 2),
      );
      canvas.restore();
    }

    // White boundary peg dots on outer bezel
    for (var i = 0; i < n; i++) {
      final angle = i * sweep;
      final px = center.dx + (radius + 2.5) * cos(angle);
      final py = center.dy + (radius + 2.5) * sin(angle);
      canvas.drawCircle(
        Offset(px, py),
        2.5,
        Paint()..color = Colors.white,
      );
    }

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _WheelCanvasPainter oldDelegate) {
    return oldDelegate.rotationRadians != rotationRadians ||
        oldDelegate.items != items;
  }
}

class _PointerPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..moveTo(size.width / 2, size.height)
      ..lineTo(2, 2)
      ..quadraticBezierTo(size.width / 2, 7, size.width - 2, 2)
      ..close();

    canvas.drawPath(
      path,
      Paint()
        ..color = AppColors.deepNavy.withValues(alpha: 0.35)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4),
    );
    canvas.drawPath(path, Paint()..color = AppColors.primaryBlue);
    canvas.drawPath(
      path,
      Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
