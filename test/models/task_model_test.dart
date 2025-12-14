import 'package:flutter_test/flutter_test.dart';
import 'package:latihan_supabase/models/task.dart';

void main() {
  group('Task Model - JSON (API)', () {
    test('fromJson() creates Task correctly from valid JSON', () {
      final json = {
        'id': 10,
        'title': 'Belajar Testing',
        'description': 'Unit test model',
        'completed': true,
        'user_id': 'user123',
        'created_at': '2025-01-01T10:00:00.000Z',
      };

      final task = Task.fromJson(json);

      expect(task.serverId, 10);
      expect(task.title, 'Belajar Testing');
      expect(task.description, 'Unit test model');
      expect(task.completed, true);
      expect(task.userId, 'user123');
      expect(task.createdAt, isNotNull);
      expect(task.isSynced, true);
    });

    test('fromJson() handles missing and null fields safely', () {
      final json = {
        'id': 1,
        // title missing
        'completed': null,
        // description missing
        'user_id': null,
      };

      final task = Task.fromJson(json);

      expect(task.title, '');
      expect(task.description, '');
      expect(task.completed, false);
      expect(task.userId, '');
      expect(task.createdAt, isNull);
      expect(task.isSynced, true);
    });

    test('toJson() excludes server id when serverId is null', () {
      final task = Task(
        title: 'Create task',
        userId: 'user1',
      );

      final json = task.toJson();

      expect(json.containsKey('id'), false);
      expect(json['title'], 'Create task');
      expect(json['completed'], false);
    });

    test('toJson() includes server id when serverId is not null', () {
      final task = Task(
        serverId: 99,
        title: 'Update task',
        userId: 'user1',
      );

      final json = task.toJson();

      expect(json['id'], 99);
    });
  });

  // =====================================================================

  group('Task Model - SQLite Conversion', () {
    test('toMap() converts Task correctly for SQLite', () {
      final task = Task(
        localId: 1,
        serverId: 2,
        title: 'Offline Task',
        description: 'Saved locally',
        completed: true,
        userId: 'user123',
        isSynced: false,
      );

      final map = task.toMap();

      expect(map['local_id'], 1);
      expect(map['server_id'], 2);
      expect(map['completed'], 1);
      expect(map['is_synced'], 0);
    });

    test('fromMap() creates Task correctly from SQLite map', () {
      final map = {
        'local_id': 5,
        'server_id': 7,
        'title': 'From SQLite',
        'description': 'Local DB',
        'completed': 1,
        'user_id': 'user456',
        'created_at': '2025-01-02T12:00:00.000Z',
        'is_synced': 1,
      };

      final task = Task.fromMap(map);

      expect(task.localId, 5);
      expect(task.serverId, 7);
      expect(task.completed, true);
      expect(task.isSynced, true);
      expect(task.createdAt, isNotNull);
    });
  });

  // =====================================================================

  group('Task Model - Edge Cases', () {
    test('Handles empty strings correctly', () {
      final task = Task(
        title: '',
        userId: '',
      );

      expect(task.title, '');
      expect(task.userId, '');
    });

    test('Handles invalid date formats safely', () {
      final json = {
        'id': 1,
        'title': 'Invalid Date',
        'user_id': 'user1',
        'created_at': 'not-a-date',
      };

      final task = Task.fromJson(json);

      expect(task.createdAt, isNull);
    });
  });

  // =====================================================================

  group('Task Model - copyWith()', () {
    test('copyWith updates only specified fields', () {
      final task = Task(
        localId: 1,
        title: 'Original',
        userId: 'user1',
        completed: false,
      );

      final updatedTask = task.copyWith(
        completed: true,
        isSynced: true,
      );

      expect(updatedTask.title, 'Original');
      expect(updatedTask.completed, true);
      expect(updatedTask.isSynced, true);
      expect(updatedTask.localId, 1);
    });
  });
}
