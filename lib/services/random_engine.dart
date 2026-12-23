import 'dart:math';

import '../models/classroom_models.dart';

class NumberDrawResult {
  final List<int> picked;
  final List<int> remaining;

  const NumberDrawResult({
    required this.picked,
    required this.remaining,
  });
}

class RandomEngine {
  static List<int> buildRangePool(int from, int to) {
    if (from > to) return const [];
    return [for (var i = from; i <= to; i++) i];
  }

  static List<T> shuffled<T>(Iterable<T> items, [Random? random]) {
    final rng = random ?? Random();
    final list = items.toList();
    for (var i = list.length - 1; i > 0; i--) {
      final j = rng.nextInt(i + 1);
      final tmp = list[i];
      list[i] = list[j];
      list[j] = tmp;
    }
    return list;
  }

  static NumberDrawResult drawNumbers({
    required List<int> remainingPool,
    required int from,
    required int to,
    required int count,
    required bool noRepeat,
    Random? random,
  }) {
    final rng = random ?? Random();
    if (from > to || count <= 0) {
      return NumberDrawResult(picked: const [], remaining: remainingPool);
    }

    if (!noRepeat) {
      final span = to - from + 1;
      final picked = [
        for (var i = 0; i < count; i++) from + rng.nextInt(span),
      ];
      return NumberDrawResult(picked: picked, remaining: remainingPool);
    }

    if (remainingPool.isEmpty) {
      return const NumberDrawResult(picked: [], remaining: []);
    }

    final copy = List<int>.from(remainingPool);
    final actualCount = min(count, copy.length);
    final picked = <int>[];
    for (var i = 0; i < actualCount; i++) {
      final idx = rng.nextInt(copy.length);
      picked.add(copy.removeAt(idx));
    }
    return NumberDrawResult(picked: picked, remaining: copy);
  }

  static List<NumberTeamBucket> splitNumbersIntoTeams({
    required List<int> numbers,
    required int teamCount,
    Random? random,
  }) {
    if (numbers.isEmpty || teamCount <= 0) return const [];
    final safeTeams = min(teamCount, numbers.length);
    final ordered = shuffled(numbers, random);
    final buckets = List.generate(
      safeTeams,
      (i) => <int>[],
    );
    for (var i = 0; i < ordered.length; i++) {
      buckets[i % safeTeams].add(ordered[i]);
    }
    return [
      for (var i = 0; i < safeTeams; i++)
        NumberTeamBucket(
          index: i + 1,
          name: 'Team ${i + 1}',
          numbers: buckets[i],
        ),
    ];
  }

  static List<TeamGroup> generateTeamsByCount({
    required List<Student> students,
    required int teamCount,
    bool assignLeaders = false,
    List<String>? customTeamNames,
    Random? random,
  }) {
    final active = students.where((s) => s.isIncluded).toList();
    if (active.isEmpty || teamCount <= 0) return const [];

    final safeCount = min(teamCount, active.length);
    final shuffledStudents = shuffled(active, random);
    final buckets = List.generate(safeCount, (_) => <Student>[]);

    for (var i = 0; i < shuffledStudents.length; i++) {
      buckets[i % safeCount].add(shuffledStudents[i]);
    }

    final rng = random ?? Random();
    return List.generate(safeCount, (i) {
      final members = buckets[i];
      final defaultName = 'Team ${i + 1}';
      final customName =
          customTeamNames != null && i < customTeamNames.length && customTeamNames[i].trim().isNotEmpty
              ? customTeamNames[i].trim()
              : defaultName;
      String? leaderId;
      if (assignLeaders && members.isNotEmpty) {
        leaderId = members[rng.nextInt(members.length)].id;
      }
      return TeamGroup(
        index: i + 1,
        name: customName,
        members: members,
        leaderId: leaderId,
      );
    });
  }

  static List<TeamGroup> generateTeamsBySize({
    required List<Student> students,
    required int studentsPerTeam,
    bool assignLeaders = false,
    List<String>? customTeamNames,
    Random? random,
  }) {
    final active = students.where((s) => s.isIncluded).toList();
    if (active.isEmpty || studentsPerTeam <= 0) return const [];
    final teamCount = (active.length / studentsPerTeam).ceil();
    return generateTeamsByCount(
      students: active,
      teamCount: teamCount,
      assignLeaders: assignLeaders,
      customTeamNames: customTeamNames,
      random: random,
    );
  }

  static String formatTeamsForClipboard(List<TeamGroup> teams) {
    final buffer = StringBuffer();
    for (var i = 0; i < teams.length; i++) {
      final team = teams[i];
      buffer.writeln('${team.name} (${team.members.length}):');
      for (final member in team.members) {
        final leaderTag = team.leaderId == member.id ? ' [Leader]' : '';
        buffer.writeln('  ${member.number}. ${member.name}$leaderTag');
      }
      if (i < teams.length - 1) {
        buffer.writeln();
      }
    }
    return buffer.toString().trimRight();
  }

  static String formatNumberTeamsForClipboard(List<NumberTeamBucket> teams) {
    final buffer = StringBuffer();
    for (var i = 0; i < teams.length; i++) {
      final team = teams[i];
      buffer.writeln('${team.name}: ${team.numbers.join(', ')}');
    }
    return buffer.toString().trimRight();
  }

  /// Normalizes any angle in radians to `[0, 2*pi)`.
  static double normalizeAngle(double angle) {
    const twoPi = 2 * pi;
    final modded = angle % twoPi;
    return modded < 0 ? modded + twoPi : modded;
  }

  /// Given unrotated slice `i` covering `[i * sweep, (i + 1) * sweep)` and
  /// canvas rotated clockwise by [rotationRadians], returns which slice sits
  /// directly under the top pointer (`-pi / 2`).
  static int wheelSliceIndexAtRotation({
    required double rotationRadians,
    required int itemCount,
  }) {
    if (itemCount <= 0) return -1;
    if (itemCount == 1) return 0;
    final sweep = (2 * pi) / itemCount;
    final pointerLocalAngle = normalizeAngle((-pi / 2) - rotationRadians);
    final index = (pointerLocalAngle / sweep).floor() % itemCount;
    return index;
  }

  /// Computes a target end rotation strictly greater than [currentRotation]
  /// that lands cleanly inside [targetIndex] (between 18% and 82% of the slice).
  static double computeWheelTargetRotation({
    required double currentRotation,
    required int targetIndex,
    required int itemCount,
    int extraFullTurns = 6,
    Random? random,
  }) {
    assert(itemCount > 0 && targetIndex >= 0 && targetIndex < itemCount);
    final rng = random ?? Random();
    final sweep = (2 * pi) / itemCount;
    final innerFraction = 0.18 + rng.nextDouble() * 0.64;
    final desiredLocalAngle = (targetIndex + innerFraction) * sweep;

    // We need: normalizeAngle(-pi/2 - targetRotation) == desiredLocalAngle
    // => targetRotation ≡ -pi/2 - desiredLocalAngle (mod 2*pi)
    const twoPi = 2 * pi;
    final baseDesiredMod = normalizeAngle((-pi / 2) - desiredLocalAngle);
    final currentMod = normalizeAngle(currentRotation);
    var deltaMod = baseDesiredMod - currentMod;
    if (deltaMod <= 0.15) {
      deltaMod += twoPi;
    }
    return currentRotation + deltaMod + (extraFullTurns * twoPi);
  }
}
