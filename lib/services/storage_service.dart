import 'package:shared_preferences/shared_preferences.dart';

import '../models/classroom_models.dart';
import 'student_parser.dart';

class StorageService {
  static const _rostersKey = 'cf_rosters_v1';
  static const _activeRosterIdKey = 'cf_active_roster_id_v1';
  static const _wheelItemsKey = 'cf_wheel_items_v1';
  static const _wheelAutoRemoveKey = 'cf_wheel_auto_remove_v1';
  static const _numFromKey = 'cf_num_from_v1';
  static const _numToKey = 'cf_num_to_v1';

  Future<List<ClassRoster>> loadRosters() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_rostersKey);
    if (raw == null || raw.isEmpty) {
      final sample = ClassRoster(
        id: 'sample_class_10a',
        title: 'Sample Class 10A',
        students: StudentParser.sampleClassStudents(),
        updatedAt: DateTime.now(),
      );
      await saveRosters([sample]);
      await saveActiveRosterId(sample.id);
      return [sample];
    }
    try {
      final list = ClassRoster.decodeList(raw);
      if (list.isEmpty) {
        return [
          ClassRoster(
            id: 'default_class',
            title: 'My Class',
            students: const [],
            updatedAt: DateTime.now(),
          ),
        ];
      }
      return list;
    } catch (_) {
      return [
        ClassRoster(
          id: 'default_class',
          title: 'My Class',
          students: const [],
          updatedAt: DateTime.now(),
        ),
      ];
    }
  }

  Future<void> saveRosters(List<ClassRoster> rosters) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_rostersKey, ClassRoster.encodeList(rosters));
  }

  Future<String?> loadActiveRosterId() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_activeRosterIdKey);
  }

  Future<void> saveActiveRosterId(String id) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_activeRosterIdKey, id);
  }

  Future<List<WheelItem>> loadWheelItems() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_wheelItemsKey);
    if (raw == null || raw.isEmpty) {
      return defaultWheelItems();
    }
    try {
      return WheelItem.decodeList(raw);
    } catch (_) {
      return defaultWheelItems();
    }
  }

  Future<void> saveWheelItems(List<WheelItem> items) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_wheelItemsKey, WheelItem.encodeList(items));
  }

  Future<bool> loadWheelAutoRemove() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_wheelAutoRemoveKey) ?? true;
  }

  Future<void> saveWheelAutoRemove(bool value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_wheelAutoRemoveKey, value);
  }

  Future<(int, int)> loadNumberRange() async {
    final prefs = await SharedPreferences.getInstance();
    final from = prefs.getInt(_numFromKey) ?? 1;
    final to = prefs.getInt(_numToKey) ?? 30;
    return (from, to);
  }

  Future<void> saveNumberRange(int from, int to) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_numFromKey, from);
    await prefs.setInt(_numToKey, to);
  }

  static List<WheelItem> defaultWheelItems() {
    const prompts = [
      'Bonus +1 Point',
      'Board Explanation',
      'Team Captain',
      'Quick Quiz',
      'Pick a Partner',
      '2-Min Stretch',
      'Read Aloud',
      'Star Badge',
    ];
    return List.generate(
      prompts.length,
      (i) => WheelItem(id: 'wheel_def_$i', label: prompts[i]),
    );
  }
}
