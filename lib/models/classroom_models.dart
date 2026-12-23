import 'dart:convert';

class Student {
  final String id;
  final int number;
  final String name;
  final bool isIncluded;

  const Student({
    required this.id,
    required this.number,
    required this.name,
    this.isIncluded = true,
  });

  Student copyWith({
    String? id,
    int? number,
    String? name,
    bool? isIncluded,
  }) {
    return Student(
      id: id ?? this.id,
      number: number ?? this.number,
      name: name ?? this.name,
      isIncluded: isIncluded ?? this.isIncluded,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'number': number,
        'name': name,
        'isIncluded': isIncluded,
      };

  factory Student.fromJson(Map<String, dynamic> json) {
    return Student(
      id: json['id'] as String? ?? '${json['number']}_${json['name']}',
      number: (json['number'] as num?)?.toInt() ?? 1,
      name: json['name'] as String? ?? '',
      isIncluded: json['isIncluded'] as bool? ?? true,
    );
  }
}

class ClassRoster {
  final String id;
  final String title;
  final List<Student> students;
  final DateTime updatedAt;

  const ClassRoster({
    required this.id,
    required this.title,
    required this.students,
    required this.updatedAt,
  });

  ClassRoster copyWith({
    String? id,
    String? title,
    List<Student>? students,
    DateTime? updatedAt,
  }) {
    return ClassRoster(
      id: id ?? this.id,
      title: title ?? this.title,
      students: students ?? this.students,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'students': students.map((s) => s.toJson()).toList(),
        'updatedAt': updatedAt.toIso8601String(),
      };

  factory ClassRoster.fromJson(Map<String, dynamic> json) {
    final rawStudents = json['students'] as List<dynamic>? ?? const [];
    return ClassRoster(
      id: json['id'] as String? ?? 'default',
      title: json['title'] as String? ?? 'My Class',
      students: rawStudents
          .whereType<Map<String, dynamic>>()
          .map(Student.fromJson)
          .toList(),
      updatedAt: DateTime.tryParse(json['updatedAt'] as String? ?? '') ??
          DateTime.now(),
    );
  }

  static String encodeList(List<ClassRoster> rosters) =>
      jsonEncode(rosters.map((r) => r.toJson()).toList());

  static List<ClassRoster> decodeList(String raw) {
    final decoded = jsonDecode(raw) as List<dynamic>;
    return decoded
        .whereType<Map<String, dynamic>>()
        .map(ClassRoster.fromJson)
        .toList();
  }
}

class TeamGroup {
  final int index;
  final String name;
  final List<Student> members;
  final String? leaderId;

  const TeamGroup({
    required this.index,
    required this.name,
    required this.members,
    this.leaderId,
  });

  TeamGroup copyWith({
    int? index,
    String? name,
    List<Student>? members,
    String? leaderId,
  }) {
    return TeamGroup(
      index: index ?? this.index,
      name: name ?? this.name,
      members: members ?? this.members,
      leaderId: leaderId ?? this.leaderId,
    );
  }
}

class NumberTeamBucket {
  final int index;
  final String name;
  final List<int> numbers;

  const NumberTeamBucket({
    required this.index,
    required this.name,
    required this.numbers,
  });

  NumberTeamBucket copyWith({
    int? index,
    String? name,
    List<int>? numbers,
  }) {
    return NumberTeamBucket(
      index: index ?? this.index,
      name: name ?? this.name,
      numbers: numbers ?? this.numbers,
    );
  }
}

class WheelItem {
  final String id;
  final String label;
  final bool isEliminated;

  const WheelItem({
    required this.id,
    required this.label,
    this.isEliminated = false,
  });

  WheelItem copyWith({
    String? id,
    String? label,
    bool? isEliminated,
  }) {
    return WheelItem(
      id: id ?? this.id,
      label: label ?? this.label,
      isEliminated: isEliminated ?? this.isEliminated,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'label': label,
        'isEliminated': isEliminated,
      };

  factory WheelItem.fromJson(Map<String, dynamic> json) {
    return WheelItem(
      id: json['id'] as String? ?? '${json['label']}',
      label: json['label'] as String? ?? '',
      isEliminated: json['isEliminated'] as bool? ?? false,
    );
  }

  static String encodeList(List<WheelItem> items) =>
      jsonEncode(items.map((i) => i.toJson()).toList());

  static List<WheelItem> decodeList(String raw) {
    final decoded = jsonDecode(raw) as List<dynamic>;
    return decoded
        .whereType<Map<String, dynamic>>()
        .map(WheelItem.fromJson)
        .toList();
  }
}
