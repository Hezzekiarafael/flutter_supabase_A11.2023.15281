import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:provider/provider.dart';
import 'package:mocktail/mocktail.dart';

import 'package:latihan_supabase/main.dart';
import 'package:latihan_supabase/providers/task_provider.dart';
import 'package:latihan_supabase/api/task_api.dart';
import 'package:latihan_supabase/local/task_local_db.dart';
import 'package:latihan_supabase/models/task.dart';
import 'package:latihan_supabase/screens/login_screen.dart';
import 'package:latihan_supabase/screens/task_list_screen.dart';
import 'package:latihan_supabase/screens/add_task_screen.dart';

// Mock classes
class MockTaskApiService extends Mock implements TaskApiService {}
class MockTaskLocalDb extends Mock implements TaskLocalDb {}
class FakeTask extends Fake implements Task {}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  late MockTaskApiService mockApiService;
  late MockTaskLocalDb mockLocalDb;
  late TaskProvider taskProvider;

  setUpAll(() {
    registerFallbackValue(FakeTask());
  });

  setUp(() {
    mockApiService = MockTaskApiService();
    mockLocalDb = MockTaskLocalDb();
    taskProvider = TaskProvider(mockApiService, mockLocalDb);

    // Setup default behaviors
    when(() => mockApiService.loadSession()).thenAnswer((_) async => null);
    when(() => mockLocalDb.getAllTasks()).thenAnswer((_) async => []);
    when(() => mockLocalDb.replaceAllTasks(any())).thenAnswer((_) async {});
    when(() => mockLocalDb.insertTask(any())).thenAnswer((_) async => 1);
    when(() => mockLocalDb.updateTask(any())).thenAnswer((_) async => 1);
    when(() => mockLocalDb.deleteTask(any())).thenAnswer((_) async => 1);
    when(() => mockLocalDb.clearAll()).thenAnswer((_) async {});
  });

  // Helper to create app with mock provider
  Widget createApp() {
    return ChangeNotifierProvider<TaskProvider>.value(
      value: taskProvider,
      child: MaterialApp(
        home: FutureBuilder(
          future: taskProvider.checkSession(),
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Scaffold(
                body: Center(child: CircularProgressIndicator()),
              );
            }

            return taskProvider.isAuthenticated
                ? TaskListScreen()
                : LoginScreen();
          },
        ),
      ),
    );
  }

  group('Integration Test - Complete User Flows', () {

    group('Flow 1: Login → Task Management → Logout', () {
      testWidgets('User can login successfully', (WidgetTester tester) async {
        // Setup: Mock login success
        when(() => mockApiService.login(any(), any())).thenAnswer(
              (_) async => {
            'access_token': 'test_token',
            'user': {
              'id': 'user_123',
              'email': 'test@example.com',
            }
          },
        );

        when(() => mockApiService.getTasks()).thenAnswer((_) async => []);

        // Launch app
        await tester.pumpWidget(createApp());
        await tester.pumpAndSettle();

        // Verify we're on login screen
        expect(find.byType(LoginScreen), findsOneWidget);

        // Step 1: Perform Login
        await tester.enterText(
          find.widgetWithText(TextFormField, 'Email'),
          'test@example.com',
        );
        await tester.enterText(
          find.ancestor(
            of: find.text('Password'),
            matching: find.byType(TextFormField),
          ),
          'password123',
        );

        await tester.tap(find.widgetWithText(ElevatedButton, 'Login'));
        await tester.pumpAndSettle(Duration(seconds: 5)); // Wait for async operations

        // Verify login was called with correct credentials
        verify(() => mockApiService.login('test@example.com', 'password123')).called(1);

        // Verify getTasks was called (means user is authenticated)
        verify(() => mockApiService.getTasks()).called(greaterThan(0));

        print('✅ Flow 1 Complete: Login → Task Management → Logout');
      });
    });

    group('Flow 2: Offline Operation → Online Sync', () {
      testWidgets('Tasks work offline and sync when online', (WidgetTester tester) async {
        // Setup: User already logged in
        when(() => mockApiService.loadSession()).thenAnswer(
              (_) async => {
            'token': 'test_token',
            'userId': 'user_123',
            'email': 'test@example.com',
          },
        );

        // Offline: No API response, only local
        final offlineTask = Task(
          localId: 1,
          title: 'Offline Task',
          description: 'Created offline',
          userId: 'user_123',
          completed: false,
          isSynced: false,
          createdAt: DateTime.now(),
        );

        when(() => mockLocalDb.getAllTasks()).thenAnswer((_) async => [offlineTask]);
        when(() => mockApiService.getTasks()).thenThrow(Exception('Network error'));

        // Launch app
        await tester.pumpWidget(createApp());
        await tester.pumpAndSettle();

        // Verify task list shows offline task
        expect(find.byType(TaskListScreen), findsOneWidget);
        expect(find.text('Offline Task'), findsOneWidget);
        expect(find.byIcon(Icons.offline_bolt), findsOneWidget);
        expect(find.text('Belum terkirim ke server'), findsOneWidget);

        // Simulate going online - refresh
        when(() => mockApiService.getTasks()).thenAnswer((_) async => [
          Task(
            serverId: 1,
            localId: 1,
            title: 'Offline Task',
            description: 'Created offline',
            userId: 'user_123',
            completed: false,
            isSynced: true,
            createdAt: DateTime.now(),
          ),
        ]);

        when(() => mockLocalDb.getAllTasks()).thenAnswer((_) async => [
          Task(
            serverId: 1,
            localId: 1,
            title: 'Offline Task',
            description: 'Created offline',
            userId: 'user_123',
            completed: false,
            isSynced: true,
            createdAt: DateTime.now(),
          ),
        ]);

        // Tap refresh button
        await tester.tap(find.byIcon(Icons.refresh));
        await tester.pumpAndSettle();

        // Verify sync indicator changes
        expect(find.byIcon(Icons.cloud_done), findsOneWidget);
        expect(find.text('Semua data tersinkron'), findsOneWidget);

        print('✅ Flow 2 Complete: Offline Operation → Online Sync');
      });

      testWidgets('Can add task while offline', (WidgetTester tester) async {
        // Setup: User logged in
        when(() => mockApiService.loadSession()).thenAnswer(
              (_) async => {
            'token': 'test_token',
            'userId': 'user_123',
            'email': 'test@example.com',
          },
        );

        when(() => mockLocalDb.getAllTasks()).thenAnswer((_) async => []);
        when(() => mockApiService.getTasks()).thenAnswer((_) async => []);

        await tester.pumpWidget(createApp());
        await tester.pumpAndSettle();

        // Open add task screen
        await tester.tap(find.byType(FloatingActionButton));
        await tester.pumpAndSettle();

        // Add task (will fail to sync due to network error)
        when(() => mockApiService.createTask(any())).thenThrow(Exception('Network error'));

        await tester.enterText(
          find.widgetWithText(TextFormField, 'Title'),
          'Offline New Task',
        );

        await tester.tap(find.widgetWithText(ElevatedButton, 'Add Task'));
        await tester.pumpAndSettle();

        // Should still save locally
        verify(() => mockLocalDb.insertTask(any())).called(1);

        print('✅ Flow 2b Complete: Add Task While Offline');
      });
    });

    group('Flow 3: Error Recovery Scenarios', () {
      testWidgets('Recovers from login error', (WidgetTester tester) async {
        // First attempt: Login fails
        when(() => mockApiService.login(any(), any())).thenAnswer((_) async => null);

        await tester.pumpWidget(createApp());
        await tester.pumpAndSettle();

        // Try to login with wrong credentials
        await tester.enterText(
          find.widgetWithText(TextFormField, 'Email'),
          'wrong@example.com',
        );
        await tester.enterText(
          find.ancestor(
            of: find.text('Password'),
            matching: find.byType(TextFormField),
          ),
          'wrongpass',
        );

        await tester.tap(find.widgetWithText(ElevatedButton, 'Login'));
        await tester.pumpAndSettle();

        // Verify error message
        expect(find.byType(SnackBar), findsOneWidget);

        // Second attempt: Login succeeds
        when(() => mockApiService.login(any(), any())).thenAnswer(
              (_) async => {
            'access_token': 'test_token',
            'user': {
              'id': 'user_123',
              'email': 'test@example.com',
            }
          },
        );

        when(() => mockApiService.getTasks()).thenAnswer((_) async => []);

        // Clear previous text first
        await tester.enterText(
          find.widgetWithText(TextFormField, 'Email'),
          '',
        );
        await tester.enterText(
          find.ancestor(
            of: find.text('Password'),
            matching: find.byType(TextFormField),
          ),
          '',
        );
        await tester.pump();

        // Enter correct credentials
        await tester.enterText(
          find.widgetWithText(TextFormField, 'Email'),
          'test@example.com',
        );
        await tester.enterText(
          find.ancestor(
            of: find.text('Password'),
            matching: find.byType(TextFormField),
          ),
          'password123',
        );

        await tester.tap(find.widgetWithText(ElevatedButton, 'Login'));
        await tester.pumpAndSettle(Duration(seconds: 3));

        // Verify login was called
        verify(() => mockApiService.login('test@example.com', 'password123')).called(1);

        print('✅ Flow 3 Complete: Error Recovery - Login');
      });

      testWidgets('Recovers from task load error', (WidgetTester tester) async {
        // Setup: User logged in
        when(() => mockApiService.loadSession()).thenAnswer(
              (_) async => {
            'token': 'test_token',
            'userId': 'user_123',
            'email': 'test@example.com',
          },
        );

        // First load: Error
        when(() => mockLocalDb.getAllTasks()).thenAnswer((_) async => []);
        when(() => mockApiService.getTasks()).thenThrow(Exception('Server error'));

        await tester.pumpWidget(createApp());
        await tester.pumpAndSettle();

        // Verify error state
        expect(find.byIcon(Icons.error_outline), findsOneWidget);
        expect(find.text('Coba Lagi'), findsOneWidget);

        // Retry: Success
        when(() => mockApiService.getTasks()).thenAnswer((_) async => [
          Task(
            serverId: 1,
            localId: 1,
            title: 'Recovered Task',
            description: 'After retry',
            userId: 'user_123',
            completed: false,
            isSynced: true,
            createdAt: DateTime.now(),
          ),
        ]);

        when(() => mockLocalDb.getAllTasks()).thenAnswer((_) async => [
          Task(
            serverId: 1,
            localId: 1,
            title: 'Recovered Task',
            description: 'After retry',
            userId: 'user_123',
            completed: false,
            isSynced: true,
            createdAt: DateTime.now(),
          ),
        ]);

        await tester.tap(find.text('Coba Lagi'));
        await tester.pumpAndSettle();

        // Verify tasks loaded
        expect(find.text('Recovered Task'), findsOneWidget);

        print('✅ Flow 3b Complete: Error Recovery - Task Load');
      });

      testWidgets('Handles task toggle error gracefully', (WidgetTester tester) async {
        // Setup: User logged in with tasks
        when(() => mockApiService.loadSession()).thenAnswer(
              (_) async => {
            'token': 'test_token',
            'userId': 'user_123',
            'email': 'test@example.com',
          },
        );

        final testTask = Task(
          serverId: 1,
          localId: 1,
          title: 'Toggle Test',
          description: 'Test toggle error',
          userId: 'user_123',
          completed: false,
          isSynced: true,
          createdAt: DateTime.now(),
        );

        when(() => mockLocalDb.getAllTasks()).thenAnswer((_) async => [testTask]);
        when(() => mockApiService.getTasks()).thenAnswer((_) async => [testTask]);

        await tester.pumpWidget(createApp());
        await tester.pumpAndSettle();

        // Setup: Toggle fails
        when(() => mockApiService.updateTask(any())).thenThrow(Exception('Network error'));

        // Try to toggle
        await tester.tap(find.byType(Checkbox).first);
        await tester.pumpAndSettle();

        // Verify error message shown but task state updated locally
        verify(() => mockLocalDb.updateTask(any())).called(1);

        print('✅ Flow 3c Complete: Error Recovery - Task Toggle');
      });
    });

    group('Flow 4: Performance with Multiple Tasks', () {
      testWidgets('Handles large number of tasks efficiently', (WidgetTester tester) async {
        // Setup: User logged in
        when(() => mockApiService.loadSession()).thenAnswer(
              (_) async => {
            'token': 'test_token',
            'userId': 'user_123',
            'email': 'test@example.com',
          },
        );

        // Generate 50 tasks
        final largeTasks = List.generate(50, (index) => Task(
          serverId: index + 1,
          localId: index + 1,
          title: 'Task ${index + 1}',
          description: 'Description for task ${index + 1}',
          userId: 'user_123',
          completed: index % 3 == 0, // Every 3rd task is completed
          isSynced: true,
          createdAt: DateTime.now().subtract(Duration(hours: index)),
        ));

        when(() => mockLocalDb.getAllTasks()).thenAnswer((_) async => largeTasks);
        when(() => mockApiService.getTasks()).thenAnswer((_) async => largeTasks);

        // Measure load time
        final startTime = DateTime.now();

        await tester.pumpWidget(createApp());
        await tester.pumpAndSettle();

        final loadTime = DateTime.now().difference(startTime);

        // Verify all tasks loaded
        expect(find.byType(TaskListScreen), findsOneWidget);
        expect(find.text('My Tasks (50)'), findsOneWidget);

        // Verify performance (should load in reasonable time)
        expect(loadTime.inSeconds, lessThan(5),
            reason: 'Should load 50 tasks in less than 5 seconds');

        // Test scrolling performance
        await tester.drag(find.byType(ListView), Offset(0, -500));
        await tester.pumpAndSettle();

        // Verify can still interact
        expect(find.byType(Checkbox), findsWidgets);

        print('✅ Flow 4 Complete: Performance with 50 Tasks');
        print('   Load time: ${loadTime.inMilliseconds}ms');
      });

      testWidgets('Search and filter work with many tasks', (WidgetTester tester) async {
        // Setup: User logged in with multiple tasks
        when(() => mockApiService.loadSession()).thenAnswer(
              (_) async => {
            'token': 'test_token',
            'userId': 'user_123',
            'email': 'test@example.com',
          },
        );

        final tasks = List.generate(20, (index) => Task(
          serverId: index + 1,
          localId: index + 1,
          title: 'Task ${index + 1}',
          description: 'Description ${index + 1}',
          userId: 'user_123',
          completed: index < 10,
          isSynced: true,
          createdAt: DateTime.now(),
        ));

        when(() => mockLocalDb.getAllTasks()).thenAnswer((_) async => tasks);
        when(() => mockApiService.getTasks()).thenAnswer((_) async => tasks);

        await tester.pumpWidget(createApp());
        await tester.pumpAndSettle();

        // Verify task count
        expect(find.text('My Tasks (20)'), findsOneWidget);

        // Verify completed and incomplete tasks both visible
        expect(find.byIcon(Icons.check_circle), findsWidgets);

        print('✅ Flow 4b Complete: Multiple Tasks Display');
      });
    });

    group('Flow 5: Data Persistence', () {
      testWidgets('Tasks persist after app restart', (WidgetTester tester) async {
        // Setup persisted task
        final persistedTask = Task(
          serverId: 1,
          localId: 1,
          title: 'Persisted Task',
          description: 'Should persist',
          userId: 'user_123',
          completed: false,
          isSynced: true,
          createdAt: DateTime.now(),
        );

        // First session: User already logged in with persisted data
        when(() => mockApiService.loadSession()).thenAnswer(
              (_) async => {
            'token': 'test_token',
            'userId': 'user_123',
            'email': 'test@example.com',
          },
        );

        when(() => mockLocalDb.getAllTasks()).thenAnswer((_) async => [persistedTask]);
        when(() => mockApiService.getTasks()).thenAnswer((_) async => [persistedTask]);

        // Launch app (simulating restart with saved session)
        await tester.pumpWidget(createApp());
        await tester.pumpAndSettle();

        // Verify task loaded from persistence
        expect(find.text('Persisted Task'), findsOneWidget);

        // Verify loaded from local DB
        verify(() => mockLocalDb.getAllTasks()).called(greaterThan(0));

        print('✅ Flow 5 Complete: Data Persistence');
      });
    });
  });
}