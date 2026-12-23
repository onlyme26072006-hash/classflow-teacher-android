import '../models/classroom_models.dart';

class StudentParseResult {
  final List<Student> students;
  final int skippedHeaderLines;

  const StudentParseResult({
    required this.students,
    this.skippedHeaderLines = 0,
  });
}

class StudentParser {
  static final RegExp _numberedLineRegex = RegExp(
    r'^\s*(?:#|No\.?|STT)?\s*(\d{1,5})\s*(?:[.)\-:,\t|]+|\s+)\s*(.+?)\s*$',
    caseSensitive: false,
  );

  static final RegExp _quotedCsvRegex = RegExp(
    r'^\s*"?\s*(\d{1,5})\s*"?\s*[,;\t|]\s*"?\s*(.+?)\s*"?\s*$',
  );

  static final RegExp _headerLineRegex = RegExp(
    r'^\s*(?:stt|no\.?|#|id|number)\s*[,;\t\-:|\s]+\s*(?:name|student|student\s*name|full\s*name|họ\s*(?:và\s*)?tên|tên(?:\s*học\s*sinh)?)\s*$',
    caseSensitive: false,
  );

  /// Parses student lines using `stt Student Name` syntax (or plain names).
  /// Supports formats such as:
  /// - `1 Alice Johnson`
  /// - `1. Alice Johnson`
  /// - `1) Alice Johnson`
  /// - `1 - Alice Johnson`
  /// - `1, Alice Johnson` or CSV/TSV rows
  /// - `Alice Johnson` (auto-assigns sequential number)
  static StudentParseResult parse(String input, {int startNumber = 1}) {
    final lines = input.split(RegExp(r'\r?\n'));
    final students = <Student>[];
    var skippedHeaderLines = 0;
    var autoNumber = startNumber;
    var counter = 0;

    for (final rawLine in lines) {
      final line = rawLine.trim();
      if (line.isEmpty) continue;

      if (_headerLineRegex.hasMatch(line)) {
        skippedHeaderLines++;
        continue;
      }

      int number;
      String name;

      final csvMatch = _quotedCsvRegex.firstMatch(line);
      final numberedMatch = _numberedLineRegex.firstMatch(line);

      if (csvMatch != null) {
        number = int.tryParse(csvMatch.group(1)!) ?? autoNumber;
        name = _cleanName(csvMatch.group(2)!);
      } else if (numberedMatch != null) {
        number = int.tryParse(numberedMatch.group(1)!) ?? autoNumber;
        name = _cleanName(numberedMatch.group(2)!);
      } else {
        number = autoNumber;
        name = _cleanName(line);
      }

      if (name.isEmpty) continue;

      counter++;
      autoNumber = number + 1;
      students.add(
        Student(
          id: 'stu_${number}_${counter}_${name.hashCode.abs()}',
          number: number,
          name: name,
          isIncluded: true,
        ),
      );
    }

    return StudentParseResult(
      students: students,
      skippedHeaderLines: skippedHeaderLines,
    );
  }

  static String _cleanName(String raw) {
    var cleaned = raw.trim();
    if (cleaned.startsWith('"') && cleaned.endsWith('"') && cleaned.length >= 2) {
      cleaned = cleaned.substring(1, cleaned.length - 1).trim();
    }
    return cleaned.replaceAll(RegExp(r'\s+'), ' ');
  }

  static String formatAsSyntax(List<Student> students) {
    return students.map((s) => '${s.number}. ${s.name}').join('\n');
  }

  static List<Student> sampleClassStudents() {
    const names = [
      'Alice Johnson',
      'Benjamin Carter',
      'Chloe Bennett',
      'Daniel Brooks',
      'Emma Rodriguez',
      'Ethan Mitchell',
      'Grace Foster',
      'Hannah Reed',
      'Isaac Coleman',
      'Julia Morgan',
      'Liam Nguyen',
      'Maya Patel',
      'Noah Kim',
      'Olivia Turner',
      'Owen Hayes',
      'Sophia Sanders',
      'Lucas Rivera',
      'Mia Wallace',
      'Samuel Cooper',
      'Zoe Parker',
    ];
    return List.generate(
      names.length,
      (i) => Student(
        id: 'sample_${i + 1}',
        number: i + 1,
        name: names[i],
        isIncluded: true,
      ),
    );
  }
}
