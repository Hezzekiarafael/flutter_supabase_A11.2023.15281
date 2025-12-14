import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import 'package:latihan_supabase/providers/task_provider.dart';
import 'package:latihan_supabase/api/task_api.dart';
import 'package:latihan_supabase/local/task_local_db.dart';
import 'package:latihan_supabase/models/task.dart';


/// ============================
/// MOCK CLASSES
/// ============================

class FakeTask extends Fake implements Task {}
class MockTaskApiService extends Mock implements TaskApiService {}
class MockTaskLocalDb extends Mock implements TaskLocalDb {}

void main() {
  late TaskProvider provider;
  late MockTaskApiService mockApi;
  late MockTaskLocalDb mockDb;

  setUpAll(() {
    registerFallbackValue(FakeTask());
  });

  setUp(() {
    mockApi = MockTaskApiService();
    mockDb = MockTaskLocalDb();
    provider = TaskProvider(mockApi, mockDb);
  });

  group('Authentication Tests', () {
    test('Initial auth state should be unauthenticated', () {
      expect(provider.isAuthenticated, false);
      expect(provider.isAuthLoading, true);
    });

    test('Login success updates auth state and loads tasks', () async {
      when(() => mockApi.login(any(), any())).thenAnswer(
            (_) async => {
          'user': {'email': 'test@mail.com', 'id': 'user123'}
        },
      );

      when(() => mockDb.getAllTasks())
          .thenAnswer((_) async => []);

      when(() => mockApi.getTasks())
          .thenAnswer((_) async => []);

      when(() => mockDb.replaceAllTasks(any()))
          .thenAnswer((_) async {});

      final result = await provider.login('test@mail.com', 'password');

      expect(result, true);
      expect(provider.isAuthenticated, true);
      expect(provider.email, 'test@mail.com');
      expect(provider.userId, 'user123');
      expect(provider.errorMessage, null);
    });

    test('Login failure sets error message', () async {
      when(() => mockApi.login(any(), any()))
          .thenAnswer((_) async => null);

      final result = await provider.login('wrong@mail.com', '123');

      expect(result, false);
      expect(provider.isAuthenticated, false);
      expect(provider.errorMessage, isNotNull);
    });

    test('Logout clears auth and tasks', () async {
      when(() => mockApi.logout()).thenAnswer((_) async {});
      when(() => mockDb.clearAll()).thenAnswer((_) async {});

      await provider.logout();

      expect(provider.isAuthenticated, false);
      expect(provider.tasks.isEmpty, true);
      expect(provider.email, null);
    });
  });

  group('Task Loading (Offline First)', () {
    test('Load tasks from local database first', () async {
      // Setup login mock LENGKAP
      when(() => mockApi.login(any(), any())).thenAnswer(
            (_) async => {
          'user': {'email': 'test@mail.com', 'id': 'user123'}
        },
      );

      when(() => mockDb.getAllTasks()).thenAnswer((_) async => [
        Task(
          localId: 1,
          title: 'Local Task',
          description: 'Offline',
          userId: 'user123',
          completed: false,
          isSynced: false,
          createdAt: DateTime.now(),
        )
      ]);

      when(() => mockApi.getTasks())
          .thenAnswer((_) async => []);

      when(() => mockDb.replaceAllTasks(any()))
          .thenAnswer((_) async {});

      // Login dulu dengan AWAIT
      await provider.login('test@mail.com', 'password');

      // Baru load tasks
      await provider.loadTasksOfflineFirst();

      expect(provider.tasks.length, 1);
      expect(provider.isTaskLoading, false);
    });

    test('Network error keeps local data and sets error', () async {
      // Setup userId first (required by loadTasksOfflineFirst)
      when(() => mockApi.login(any(), any())).thenAnswer(
            (_) async => {
          'user': {'email': 'test@mail.com', 'id': 'user123'}
        },
      );

      // Setup local data
      final localTask = Task(
        localId: 1,
        title: 'Local Task',
        description: 'Saved offline',
        userId: 'user123',
        completed: false,
        isSynced: false,
        createdAt: DateTime.now(),
      );

      when(() => mockDb.getAllTasks())
          .thenAnswer((_) async => [localTask]);

      when(() => mockDb.replaceAllTasks(any()))
          .thenAnswer((_) async {});

      when(() => mockApi.getTasks())
          .thenThrow(Exception('No internet'));

      // Login first to set userId
      await provider.login('test@mail.com', 'password');

      // Clear tasks to simulate fresh load
      provider.tasks.clear();

      // Load tasks - should fail at sync but keep local data
      await provider.loadTasksOfflineFirst();

      // Verify local data is still there (offline-first approach)
      expect(provider.tasks.length, 1);
      expect(provider.tasks.first.title, 'Local Task');

      // Error message should be set when sync fails
      expect(provider.errorMessage, isNotNull);
      expect(provider.errorMessage, contains('Gagal sinkronisasi'));
      expect(provider.isTaskLoading, false);
    });
  });

  group('Add Task', () {
    test('Add task when offline (saved locally)', () async {
      // Setup login mock LENGKAP
      when(() => mockApi.login(any(), any())).thenAnswer(
            (_) async => {
          'user': {'email': 'test@mail.com', 'id': 'user123'}
        },
      );

      when(() => mockDb.getAllTasks())
          .thenAnswer((_) async => []);

      when(() => mockApi.getTasks())
          .thenAnswer((_) async => []);

      when(() => mockDb.replaceAllTasks(any()))
          .thenAnswer((_) async {});

      when(() => mockDb.insertTask(any()))
          .thenAnswer((_) async => 1);

      when(() => mockApi.createTask(any()))
          .thenThrow(Exception('Offline'));

      // Login dulu dengan AWAIT
      await provider.login('test@mail.com', 'password');

      // Baru add task
      final result = await provider.addTask('New Task', 'Desc');

      expect(result, true);
      expect(provider.tasks.length, 1);
      expect(provider.tasks.first.isSynced, false);
    });
  });

  group('Update Task', () {
    test('Toggle task completion updates local state', () async {
      final task = Task(
        localId: 1,
        title: 'Task',
        description: 'Desc',
        userId: 'user123',
        completed: false,
        isSynced: true,
        createdAt: DateTime.now(),
      );

      provider.tasks.add(task);

      when(() => mockDb.updateTask(any()))
          .thenAnswer((_) async => 1);

      final result = await provider.toggleTask(task);

      expect(result, true);
      expect(provider.tasks.first.completed, true);
    });
  });

  group('Delete Task', () {
    test('Delete local-only task', () async {
      final task = Task(
        localId: 1,
        title: 'Task',
        description: 'Desc',
        userId: 'user123',
        completed: false,
        isSynced: false,
        createdAt: DateTime.now(),
      );

      provider.tasks.add(task);

      // PERBAIKAN: Mock deleteTask, bukan clearAll
      when(() => mockDb.deleteTask(any()))
          .thenAnswer((_) async => 1);

      final result = await provider.deleteTask(task);

      expect(result, true);
      expect(provider.tasks.isEmpty, true);
    });
  });

  group('Data Validation', () {
    test('Add task fails if user not logged in', () async {
      final result = await provider.addTask('A', 'B');

      expect(result, false);
    });
  });
}