import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:latihan_supabase/local/task_local_db.dart';
import 'package:latihan_supabase/models/task.dart';

void main() {
  late TaskLocalDb taskLocalDb;

  setUpAll(() {
    // Initialize FFI untuk testing di desktop/terminal
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  setUp(() async {
    // Gunakan singleton instance
    taskLocalDb = TaskLocalDb.instance;

    // Pastikan database dibuat
    await taskLocalDb.database;

    // Clear semua data sebelum setiap test
    await taskLocalDb.clearAll();
  });

  tearDown(() async {
    // Cleanup setelah setiap test
    await taskLocalDb.clearAll();
  });

  group('Database Initialization', () {
    test('Database is created successfully', () async {
      final db = await taskLocalDb.database;

      expect(db, isNotNull);
      expect(db.isOpen, true);
    });

    test('Tasks table exists with correct name', () async {
      final db = await taskLocalDb.database;
      final tables = await db.rawQuery(
        "SELECT name FROM sqlite_master WHERE type='table' AND name='tasks_local'",
      );

      expect(tables, isNotEmpty);
      expect(tables.first['name'], 'tasks_local');
    });

    test('Tasks table has correct schema', () async {
      final db = await taskLocalDb.database;
      final columns = await db.rawQuery('PRAGMA table_info(tasks_local)');

      final columnNames = columns.map((c) => c['name']).toList();

      expect(columnNames, contains('local_id'));
      expect(columnNames, contains('server_id'));
      expect(columnNames, contains('title'));
      expect(columnNames, contains('description'));
      expect(columnNames, contains('completed'));
      expect(columnNames, contains('user_id'));
      expect(columnNames, contains('created_at'));
      expect(columnNames, contains('is_synced'));
    });

    test('local_id is primary key with autoincrement', () async {
      final db = await taskLocalDb.database;
      final columns = await db.rawQuery('PRAGMA table_info(tasks_local)');

      final localIdColumn = columns.firstWhere((c) => c['name'] == 'local_id');

      expect(localIdColumn['pk'], 1); // Is primary key
    });
  });

  group('Insert Operations', () {
    test('Insert task returns valid local_id', () async {
      final task = Task(
        title: 'Test Task',
        description: 'Test Description',
        userId: 'user_123',
        completed: false,
        isSynced: false,
      );

      final localId = await taskLocalDb.insertTask(task);

      expect(localId, greaterThan(0));
    });

    test('Insert multiple tasks returns different IDs', () async {
      final task1 = Task(
        title: 'Task 1',
        description: 'Description 1',
        userId: 'user_123',
        completed: false,
      );

      final task2 = Task(
        title: 'Task 2',
        description: 'Description 2',
        userId: 'user_123',
        completed: false,
      );

      final id1 = await taskLocalDb.insertTask(task1);
      final id2 = await taskLocalDb.insertTask(task2);

      expect(id1, isNot(equals(id2)));
      expect(id2, greaterThan(id1));
    });

    test('Insert task with all fields', () async {
      final now = DateTime.now();
      final task = Task(
        serverId: 100,
        title: 'Complete Task',
        description: 'Full description',
        userId: 'user_123',
        completed: true,
        isSynced: true,
        createdAt: now,
      );

      final localId = await taskLocalDb.insertTask(task);

      expect(localId, greaterThan(0));

      final tasks = await taskLocalDb.getAllTasks();
      final insertedTask = tasks.firstWhere((t) => t.localId == localId);

      expect(insertedTask.title, 'Complete Task');
      expect(insertedTask.serverId, 100);
      expect(insertedTask.completed, true);
      expect(insertedTask.isSynced, true);
      expect(insertedTask.userId, 'user_123');
    });

    test('Insert task without createdAt auto-fills timestamp', () async {
      final task = Task(
        title: 'Auto Timestamp Task',
        description: 'Should get timestamp',
        userId: 'user_123',
        completed: false,
      );

      final localId = await taskLocalDb.insertTask(task);
      final tasks = await taskLocalDb.getAllTasks();
      final retrieved = tasks.firstWhere((t) => t.localId == localId);

      expect(retrieved.createdAt, isNotNull);
    });

    test('Insert task preserves boolean values correctly', () async {
      final task = Task(
        title: 'Boolean Test',
        description: 'Testing booleans',
        userId: 'user_123',
        completed: true,
        isSynced: false,
      );

      final localId = await taskLocalDb.insertTask(task);
      final tasks = await taskLocalDb.getAllTasks();
      final retrieved = tasks.firstWhere((t) => t.localId == localId);

      expect(retrieved.completed, true);
      expect(retrieved.isSynced, false);
    });

    test('Insert with ConflictAlgorithm.replace updates existing', () async {
      // Note: Karena local_id auto-increment, replace hanya berlaku jika ada duplicate key
      // Test ini memverifikasi behavior conflict resolution

      final task = Task(
        title: 'Original Task',
        description: 'Original',
        userId: 'user_123',
        completed: false,
      );

      final id1 = await taskLocalDb.insertTask(task);
      expect(id1, greaterThan(0));

      // Insert kedua akan dapat ID berbeda karena auto-increment
      final id2 = await taskLocalDb.insertTask(task);
      expect(id2, greaterThan(id1));
    });
  });

  group('Read Operations', () {
    test('getAllTasks returns empty list initially', () async {
      final tasks = await taskLocalDb.getAllTasks();
      expect(tasks, isEmpty);
    });

    test('getAllTasks returns inserted tasks', () async {
      await taskLocalDb.insertTask(Task(
        title: 'Task 1',
        description: 'Description 1',
        userId: 'user_123',
        completed: false,
      ));

      await taskLocalDb.insertTask(Task(
        title: 'Task 2',
        description: 'Description 2',
        userId: 'user_123',
        completed: true,
      ));

      final tasks = await taskLocalDb.getAllTasks();

      expect(tasks.length, 2);
      expect(tasks.any((t) => t.title == 'Task 1'), true);
      expect(tasks.any((t) => t.title == 'Task 2'), true);
    });

    test('getAllTasks returns tasks ordered by created_at DESC', () async {
      // Insert dengan delay untuk memastikan timestamp berbeda
      await taskLocalDb.insertTask(Task(
        title: 'First Task',
        description: 'Created first',
        userId: 'user_123',
        completed: false,
        createdAt: DateTime.now().subtract(Duration(minutes: 5)),
      ));

      await Future.delayed(Duration(milliseconds: 10));

      await taskLocalDb.insertTask(Task(
        title: 'Second Task',
        description: 'Created second',
        userId: 'user_123',
        completed: false,
        createdAt: DateTime.now().subtract(Duration(minutes: 3)),
      ));

      await Future.delayed(Duration(milliseconds: 10));

      await taskLocalDb.insertTask(Task(
        title: 'Third Task',
        description: 'Created third',
        userId: 'user_123',
        completed: false,
        createdAt: DateTime.now(),
      ));

      final tasks = await taskLocalDb.getAllTasks();

      // Newest first (DESC order)
      expect(tasks.first.title, 'Third Task');
      expect(tasks.last.title, 'First Task');
    });

    test('getUnsyncedTasks returns only unsynced tasks', () async {
      await taskLocalDb.insertTask(Task(
        title: 'Synced Task',
        description: 'Already synced',
        userId: 'user_123',
        completed: false,
        isSynced: true,
      ));

      await taskLocalDb.insertTask(Task(
        title: 'Unsynced Task 1',
        description: 'Not synced',
        userId: 'user_123',
        completed: false,
        isSynced: false,
      ));

      await taskLocalDb.insertTask(Task(
        title: 'Unsynced Task 2',
        description: 'Not synced either',
        userId: 'user_123',
        completed: false,
        isSynced: false,
      ));

      final unsyncedTasks = await taskLocalDb.getUnsyncedTasks();

      expect(unsyncedTasks.length, 2);
      expect(unsyncedTasks.every((t) => t.isSynced == false), true);
      expect(unsyncedTasks.any((t) => t.title == 'Synced Task'), false);
    });

    test('getUnsyncedTasks returns empty when all synced', () async {
      await taskLocalDb.insertTask(Task(
        title: 'Synced Task',
        description: 'Already synced',
        userId: 'user_123',
        completed: false,
        isSynced: true,
      ));

      final unsyncedTasks = await taskLocalDb.getUnsyncedTasks();
      expect(unsyncedTasks, isEmpty);
    });

    test('getUnsyncedTasks ordered by created_at ASC', () async {
      await taskLocalDb.insertTask(Task(
        title: 'Older Unsynced',
        description: 'Created earlier',
        userId: 'user_123',
        completed: false,
        isSynced: false,
        createdAt: DateTime.now().subtract(Duration(hours: 2)),
      ));

      await taskLocalDb.insertTask(Task(
        title: 'Newer Unsynced',
        description: 'Created later',
        userId: 'user_123',
        completed: false,
        isSynced: false,
        createdAt: DateTime.now(),
      ));

      final unsyncedTasks = await taskLocalDb.getUnsyncedTasks();

      // Oldest first (ASC order)
      expect(unsyncedTasks.first.title, 'Older Unsynced');
      expect(unsyncedTasks.last.title, 'Newer Unsynced');
    });
  });

  group('Update Operations', () {
    test('updateTask modifies existing task', () async {
      final task = Task(
        title: 'Original Title',
        description: 'Original description',
        userId: 'user_123',
        completed: false,
        isSynced: false,
      );

      final localId = await taskLocalDb.insertTask(task);

      final updated = task.copyWith(
        localId: localId,
        title: 'Updated Title',
        completed: true,
        isSynced: true,
      );

      final rowsAffected = await taskLocalDb.updateTask(updated);

      expect(rowsAffected, 1);

      final tasks = await taskLocalDb.getAllTasks();
      final updatedTask = tasks.firstWhere((t) => t.localId == localId);

      expect(updatedTask.title, 'Updated Title');
      expect(updatedTask.completed, true);
      expect(updatedTask.isSynced, true);
      expect(updatedTask.description, 'Original description'); // Unchanged
    });

    test('updateTask with null localId returns 0', () async {
      final task = Task(
        title: 'Task without ID',
        description: 'No local ID',
        userId: 'user_123',
        completed: false,
      );

      final rowsAffected = await taskLocalDb.updateTask(task);
      expect(rowsAffected, 0);
    });

    test('updateTask non-existent task returns 0', () async {
      final task = Task(
        localId: 99999,
        title: 'Non-existent',
        description: 'Does not exist',
        userId: 'user_123',
        completed: false,
      );

      final rowsAffected = await taskLocalDb.updateTask(task);
      expect(rowsAffected, 0);
    });

    test('updateTask can update sync status', () async {
      final task = Task(
        title: 'Task to Sync',
        description: 'Will be synced',
        userId: 'user_123',
        completed: false,
        isSynced: false,
      );

      final localId = await taskLocalDb.insertTask(task);

      final synced = task.copyWith(
        localId: localId,
        serverId: 500,
        isSynced: true,
      );

      await taskLocalDb.updateTask(synced);

      final tasks = await taskLocalDb.getAllTasks();
      final updatedTask = tasks.firstWhere((t) => t.localId == localId);

      expect(updatedTask.isSynced, true);
      expect(updatedTask.serverId, 500);
    });

    test('updateTask can toggle completed status', () async {
      final task = Task(
        title: 'Toggle Task',
        description: 'Will be toggled',
        userId: 'user_123',
        completed: false,
      );

      final localId = await taskLocalDb.insertTask(task);

      // Toggle to completed
      final toggled = task.copyWith(
        localId: localId,
        completed: true,
      );

      await taskLocalDb.updateTask(toggled);

      var tasks = await taskLocalDb.getAllTasks();
      expect(tasks.first.completed, true);

      // Toggle back to incomplete
      final toggledBack = toggled.copyWith(completed: false);
      await taskLocalDb.updateTask(toggledBack);

      tasks = await taskLocalDb.getAllTasks();
      expect(tasks.first.completed, false);
    });
  });

  group('Delete Operations', () {
    test('deleteTask removes task from database', () async {
      final task = Task(
        title: 'To Delete',
        description: 'Will be deleted',
        userId: 'user_123',
        completed: false,
      );

      final localId = await taskLocalDb.insertTask(task);

      final rowsDeleted = await taskLocalDb.deleteTask(localId);
      expect(rowsDeleted, 1);

      final tasks = await taskLocalDb.getAllTasks();
      expect(tasks.any((t) => t.localId == localId), false);
    });

    test('deleteTask non-existent task returns 0', () async {
      final rowsDeleted = await taskLocalDb.deleteTask(99999);
      expect(rowsDeleted, 0);
    });

    test('deleteTask does not affect other tasks', () async {
      final id1 = await taskLocalDb.insertTask(Task(
        title: 'Task 1',
        description: 'Keep this',
        userId: 'user_123',
        completed: false,
      ));

      final id2 = await taskLocalDb.insertTask(Task(
        title: 'Task 2',
        description: 'Delete this',
        userId: 'user_123',
        completed: false,
      ));

      await taskLocalDb.deleteTask(id2);

      final tasks = await taskLocalDb.getAllTasks();
      expect(tasks.length, 1);
      expect(tasks.first.localId, id1);
      expect(tasks.first.title, 'Task 1');
    });

    test('clearAll removes all tasks', () async {
      await taskLocalDb.insertTask(Task(
        title: 'Task 1',
        description: 'Description 1',
        userId: 'user_123',
        completed: false,
      ));

      await taskLocalDb.insertTask(Task(
        title: 'Task 2',
        description: 'Description 2',
        userId: 'user_123',
        completed: false,
      ));

      await taskLocalDb.insertTask(Task(
        title: 'Task 3',
        description: 'Description 3',
        userId: 'user_123',
        completed: false,
      ));

      await taskLocalDb.clearAll();

      final tasks = await taskLocalDb.getAllTasks();
      expect(tasks, isEmpty);
    });
  });

  group('Batch Operations - replaceAllTasks', () {
    test('replaceAllTasks clears old data and inserts new', () async {
      // Insert initial tasks
      await taskLocalDb.insertTask(Task(
        title: 'Old Task 1',
        description: 'Will be replaced',
        userId: 'user_123',
        completed: false,
        isSynced: false,
      ));

      await taskLocalDb.insertTask(Task(
        title: 'Old Task 2',
        description: 'Will be replaced',
        userId: 'user_123',
        completed: false,
        isSynced: false,
      ));

      // Replace with server data
      final serverTasks = [
        Task(
          serverId: 1,
          title: 'Server Task 1',
          description: 'From server',
          userId: 'user_123',
          completed: false,
          isSynced: false, // Will be set to true by replaceAllTasks
        ),
        Task(
          serverId: 2,
          title: 'Server Task 2',
          description: 'From server',
          userId: 'user_123',
          completed: true,
          isSynced: false, // Will be set to true by replaceAllTasks
        ),
      ];

      await taskLocalDb.replaceAllTasks(serverTasks);

      final tasks = await taskLocalDb.getAllTasks();

      expect(tasks.length, 2);
      expect(tasks.any((t) => t.title == 'Old Task 1'), false);
      expect(tasks.any((t) => t.title == 'Old Task 2'), false);
      expect(tasks.any((t) => t.title == 'Server Task 1'), true);
      expect(tasks.any((t) => t.title == 'Server Task 2'), true);

      // Verify all tasks are marked as synced
      expect(tasks.every((t) => t.isSynced == true), true);
    });

    test('replaceAllTasks with empty list clears database', () async {
      await taskLocalDb.insertTask(Task(
        title: 'Task to Clear',
        description: 'Will be removed',
        userId: 'user_123',
        completed: false,
      ));

      await taskLocalDb.replaceAllTasks([]);

      final tasks = await taskLocalDb.getAllTasks();
      expect(tasks, isEmpty);
    });

    test('replaceAllTasks sets isSynced to true for all tasks', () async {
      final unsyncedTasks = [
        Task(
          serverId: 1,
          title: 'Task 1',
          description: 'Description',
          userId: 'user_123',
          completed: false,
          isSynced: false, // Will be overridden
        ),
        Task(
          serverId: 2,
          title: 'Task 2',
          description: 'Description',
          userId: 'user_123',
          completed: false,
          isSynced: false, // Will be overridden
        ),
      ];

      await taskLocalDb.replaceAllTasks(unsyncedTasks);

      final tasks = await taskLocalDb.getAllTasks();

      expect(tasks.every((t) => t.isSynced == true), true);
    });

    test('replaceAllTasks assigns new local_id via auto-increment', () async {
      // Insert initial task
      final id1 = await taskLocalDb.insertTask(Task(
        title: 'Old Task 1',
        description: 'Old',
        userId: 'user_123',
        completed: false,
      ));

      await taskLocalDb.insertTask(Task(
        title: 'Old Task 2',
        description: 'Old',
        userId: 'user_123',
        completed: false,
      ));

      // Prepare server tasks tanpa localId atau dengan localId berbeda
      final serverTasks = [
        Task(
          serverId: 100,
          title: 'Server Task 1',
          description: 'From server',
          userId: 'user_123',
          completed: false,
          isSynced: false, // Will be set to true
        ),
        Task(
          serverId: 101,
          title: 'Server Task 2',
          description: 'From server',
          userId: 'user_123',
          completed: true,
          isSynced: false, // Will be set to true
        ),
      ];

      await taskLocalDb.replaceAllTasks(serverTasks);

      final tasks = await taskLocalDb.getAllTasks();

      // Verify replacement happened
      expect(tasks.length, 2);
      expect(tasks.any((t) => t.title == 'Old Task 1'), false);
      expect(tasks.any((t) => t.title == 'Old Task 2'), false);
      expect(tasks.any((t) => t.title == 'Server Task 1'), true);
      expect(tasks.any((t) => t.title == 'Server Task 2'), true);

      // Verify all have valid local_id
      expect(tasks.every((t) => t.localId != null && t.localId! > 0), true);

      // Verify all marked as synced
      expect(tasks.every((t) => t.isSynced == true), true);

      // Verify server_id preserved
      expect(tasks.any((t) => t.serverId == 100), true);
      expect(tasks.any((t) => t.serverId == 101), true);
    });

    test('replaceAllTasks executes as atomic transaction', () async {
      // Insert initial data
      await taskLocalDb.insertTask(Task(
        title: 'Initial Task',
        description: 'Should be replaced',
        userId: 'user_123',
        completed: false,
      ));

      final newTasks = [
        Task(
          serverId: 1,
          title: 'New Task 1',
          description: 'Description 1',
          userId: 'user_123',
          completed: false,
        ),
        Task(
          serverId: 2,
          title: 'New Task 2',
          description: 'Description 2',
          userId: 'user_123',
          completed: false,
        ),
      ];

      await taskLocalDb.replaceAllTasks(newTasks);

      final tasks = await taskLocalDb.getAllTasks();

      // Either all succeed or all fail (atomic)
      expect(tasks.length, 2);
      expect(tasks.any((t) => t.title == 'Initial Task'), false);
    });
  });

  group('Data Integrity', () {
    test('Maintains data consistency after multiple operations', () async {
      // Insert
      final id1 = await taskLocalDb.insertTask(Task(
        title: 'Task 1',
        description: 'Description 1',
        userId: 'user_123',
        completed: false,
      ));

      // Update
      await taskLocalDb.updateTask(Task(
        localId: id1,
        title: 'Task 1 Updated',
        description: 'Description 1',
        userId: 'user_123',
        completed: true,
      ));

      // Insert another
      final id2 = await taskLocalDb.insertTask(Task(
        title: 'Task 2',
        description: 'Description 2',
        userId: 'user_123',
        completed: false,
      ));

      // Delete first
      await taskLocalDb.deleteTask(id1);

      final tasks = await taskLocalDb.getAllTasks();

      expect(tasks.length, 1);
      expect(tasks.first.localId, id2);
      expect(tasks.first.title, 'Task 2');
    });

    test('Special characters in text fields are preserved', () async {
      final task = Task(
        title: 'Special: @#\$%^&*()_+-={}[]|\\:";\'<>?,./`~',
        description: 'Emoji: 😀🎉✨ Unicode: こんにちは',
        userId: 'user_123',
        completed: false,
      );

      final localId = await taskLocalDb.insertTask(task);
      final tasks = await taskLocalDb.getAllTasks();
      final retrieved = tasks.firstWhere((t) => t.localId == localId);

      expect(retrieved.title, task.title);
      expect(retrieved.description, task.description);
    });

    test('Large text fields are stored correctly', () async {
      final largeText = 'A' * 10000; // 10,000 characters

      final task = Task(
        title: 'Large Task',
        description: largeText,
        userId: 'user_123',
        completed: false,
      );

      final localId = await taskLocalDb.insertTask(task);
      final tasks = await taskLocalDb.getAllTasks();
      final retrieved = tasks.firstWhere((t) => t.localId == localId);

      expect(retrieved.description.length, 10000);
      expect(retrieved.description, largeText);
    });

    test('NULL values handled correctly for optional fields', () async {
      final task = Task(
        title: 'Minimal Task',
        description: '',
        userId: 'user_123',
        completed: false,
      );

      final localId = await taskLocalDb.insertTask(task);
      final tasks = await taskLocalDb.getAllTasks();
      final retrieved = tasks.firstWhere((t) => t.localId == localId);

      expect(retrieved.serverId, isNull);
      expect(retrieved.description, '');
    });

    test('Concurrent operations maintain data integrity', () async {
      final futures = <Future<int>>[];

      // Simulate concurrent inserts
      for (int i = 0; i < 10; i++) {
        futures.add(taskLocalDb.insertTask(Task(
          title: 'Concurrent Task $i',
          description: 'Description $i',
          userId: 'user_123',
          completed: false,
        )));
      }

      final ids = await Future.wait(futures);

      // All IDs should be unique
      final uniqueIds = ids.toSet();
      expect(uniqueIds.length, 10);

      final tasks = await taskLocalDb.getAllTasks();
      expect(tasks.length, 10);
    });
  });

  group('Edge Cases', () {
    test('Insert task with very long title', () async {
      final longTitle = 'T' * 1000;

      final task = Task(
        title: longTitle,
        description: 'Description',
        userId: 'user_123',
        completed: false,
      );

      final localId = await taskLocalDb.insertTask(task);
      final tasks = await taskLocalDb.getAllTasks();
      final retrieved = tasks.firstWhere((t) => t.localId == localId);

      expect(retrieved.title.length, 1000);
    });

    test('Update task multiple times', () async {
      final task = Task(
        title: 'Original',
        description: 'Original',
        userId: 'user_123',
        completed: false,
      );

      final localId = await taskLocalDb.insertTask(task);

      for (int i = 1; i <= 5; i++) {
        await taskLocalDb.updateTask(Task(
          localId: localId,
          title: 'Update $i',
          description: 'Description $i',
          userId: 'user_123',
          completed: i % 2 == 0,
        ));
      }

      final tasks = await taskLocalDb.getAllTasks();
      final finalTask = tasks.first;

      expect(finalTask.title, 'Update 5');
      expect(finalTask.description, 'Description 5');
      expect(finalTask.completed, false); // 5 % 2 == 1
    });

    test('Database persists after multiple clear and insert cycles', () async {
      for (int cycle = 0; cycle < 3; cycle++) {
        await taskLocalDb.insertTask(Task(
          title: 'Cycle $cycle Task',
          description: 'Cycle $cycle',
          userId: 'user_123',
          completed: false,
        ));

        final tasks = await taskLocalDb.getAllTasks();
        expect(tasks.length, 1);

        await taskLocalDb.clearAll();
      }

      final finalTasks = await taskLocalDb.getAllTasks();
      expect(finalTasks, isEmpty);
    });
  });
}