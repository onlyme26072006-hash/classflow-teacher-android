import 'dart:math';

import 'package:classflow_teacher/models/classroom_models.dart';
import 'package:classflow_teacher/services/random_engine.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('RandomEngine - Numbers & No-Repeat Teams', () {
    test('no-repeat draws exhaust pool without any duplicates', () {
      final rng = Random(42);
      var pool = RandomEngine.buildRangePool(5, 14);
      final seen = <int>{};

      while (pool.isNotEmpty) {
        final res = RandomEngine.drawNumbers(
          remainingPool: pool,
          from: 5,
          to: 14,
          count: 3,
          noRepeat: true,
          random: rng,
        );
        for (final n in res.picked) {
          expect(seen.add(n), isTrue, reason: 'Duplicate number $n drawn');
        }
        pool = res.remaining;
      }

      expect(seen.length, 10);
      expect(seen.containsAll([5, 6, 7, 8, 9, 10, 11, 12, 13, 14]), isTrue);
    });

    test('splitNumbersIntoTeams distributes all numbers uniquely and evenly', () {
      final numbers = RandomEngine.buildRangePool(1, 11);
      final teams = RandomEngine.splitNumbersIntoTeams(
        numbers: numbers,
        teamCount: 3,
        random: Random(7),
      );

      expect(teams.length, 3);
      final combined = teams.expand((t) => t.numbers).toList();
      expect(combined.length, 11);
      expect(combined.toSet().length, 11);
      expect(teams[0].numbers.length, 4);
      expect(teams[1].numbers.length, 4);
      expect(teams[2].numbers.length, 3);
    });
  });

  group('RandomEngine - Student Team Generation', () {
    test('generates balanced teams excluding unchecked students', () {
      final students = [
        for (var i = 1; i <= 10; i++)
          Student(
            id: 's$i',
            number: i,
            name: 'Student $i',
            isIncluded: i != 10,
          ),
      ];

      final teams = RandomEngine.generateTeamsByCount(
        students: students,
        teamCount: 4,
        assignLeaders: true,
        random: Random(99),
      );

      expect(teams.length, 4);
      final allMembers = teams.expand((t) => t.members).toList();
      expect(allMembers.length, 9);
      expect(allMembers.any((m) => m.number == 10), isFalse);
      for (final team in teams) {
        expect(team.leaderId, isNotNull);
        expect(team.members.any((m) => m.id == team.leaderId), isTrue);
      }
    });

    test('generates teams by students per team', () {
      final students = [
        for (var i = 1; i <= 11; i++)
          Student(id: 's$i', number: i, name: 'Student $i'),
      ];

      final teams = RandomEngine.generateTeamsBySize(
        students: students,
        studentsPerTeam: 4,
        random: Random(12),
      );

      expect(teams.length, 3);
      expect(teams.expand((t) => t.members).length, 11);
    });
  });

  group('RandomEngine - Wheel Angle Geometry', () {
    test('computeWheelTargetRotation always lands on exact targetIndex', () {
      final rng = Random(123);
      for (var itemCount = 1; itemCount <= 18; itemCount++) {
        double currentRot = 0.27;
        for (var target = 0; target < itemCount; target++) {
          final endRot = RandomEngine.computeWheelTargetRotation(
            currentRotation: currentRot,
            targetIndex: target,
            itemCount: itemCount,
            extraFullTurns: 5,
            random: rng,
          );
          expect(endRot, greaterThan(currentRot + 4 * 2 * pi));
          final landed = RandomEngine.wheelSliceIndexAtRotation(
            rotationRadians: endRot,
            itemCount: itemCount,
          );
          expect(
            landed,
            target,
            reason: 'itemCount=$itemCount target=$target endRot=$endRot',
          );
          currentRot = endRot;
        }
      }
    });
  });
}
