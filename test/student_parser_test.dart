import 'package:classflow_teacher/services/student_parser.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('StudentParser', () {
    test('parses stt Student Name across common classroom formats', () {
      const raw = '''
      STT | Student Name
      1 Alice Johnson
      2. Benjamin Carter
      3) Chloe Bennett
      4 - Daniel Brooks
      5: Emma Rodriguez
      06\tEthan Mitchell
      "7","Grace Foster"
      ''';

      final result = StudentParser.parse(raw);
      expect(result.skippedHeaderLines, 1);
      expect(result.students.length, 7);
      expect(result.students[0].number, 1);
      expect(result.students[0].name, 'Alice Johnson');
      expect(result.students[1].number, 2);
      expect(result.students[1].name, 'Benjamin Carter');
      expect(result.students[2].number, 3);
      expect(result.students[2].name, 'Chloe Bennett');
      expect(result.students[3].number, 4);
      expect(result.students[3].name, 'Daniel Brooks');
      expect(result.students[4].number, 5);
      expect(result.students[4].name, 'Emma Rodriguez');
      expect(result.students[5].number, 6);
      expect(result.students[5].name, 'Ethan Mitchell');
      expect(result.students[6].number, 7);
      expect(result.students[6].name, 'Grace Foster');
    });

    test('auto-assigns sequential numbers when lines omit numbers', () {
      const raw = '''
      Hannah Reed
      Isaac Coleman
      3. Julia Morgan
      Liam Nguyen
      ''';

      final result = StudentParser.parse(raw);
      expect(result.students.map((s) => s.number).toList(), [1, 2, 3, 4]);
      expect(result.students.map((s) => s.name).toList(), [
        'Hannah Reed',
        'Isaac Coleman',
        'Julia Morgan',
        'Liam Nguyen',
      ]);
    });

    test('formats student list cleanly back to numbered syntax', () {
      final sample = StudentParser.sampleClassStudents().take(3).toList();
      expect(
        StudentParser.formatAsSyntax(sample),
        '1. Alice Johnson\n2. Benjamin Carter\n3. Chloe Bennett',
      );
    });
  });
}
