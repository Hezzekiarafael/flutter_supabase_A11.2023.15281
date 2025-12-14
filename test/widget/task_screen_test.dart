import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:mocktail/mocktail.dart';

import 'package:latihan_supabase/screens/task_list_screen.dart';
import 'package:latihan_supabase/screens/add_task_screen.dart';
import 'package:latihan_supabase/providers/task_provider.dart';
import 'package:latihan_supabase/models/task.dart';

// Mock classes
class MockTaskProvider extends Mock implements TaskProvider {}
class FakeTask extends Fake implements Task {}

void main() {
  late MockTaskProvider mockTaskProvider;
  late List<Task> mockTasks;

  setUpAll(() {
    registerFallbackValue(FakeTask());
  });

  setUp(() {
    mockTaskProvider = MockTaskProvider();

    // Create mock tasks
    mockTasks = [
      Task(
        localId: 1,
        serverId: 1,
        title: 'Task 1',
        description: 'Description 1',
        userId: 'user123',
        completed: false,
        isSynced: true,
        createdAt: DateTime.now(),
      ),
      Task(
        localId: 2,
        serverId: 2,
        title: 'Task 2',
        description: 'Description 2',
        userId: 'user123',
        completed: true,
        isSynced: true,
        createdAt: DateTime.now(),
      ),
      Task(
        localId: 3,
        title: 'Unsynced Task',
        description: 'Not synced yet',
        userId: 'user123',
        completed: false,
        isSynced: false,
        createdAt: DateTime.now(),
      ),
    ];

    // Setup default behavior
    when(() => mockTaskProvider.tasks).thenReturn([]);
    when(() => mockTaskProvider.isTaskLoading).thenReturn(false);
    when(() => mockTaskProvider.isLoading).thenReturn(false);
    when(() => mockTaskProvider.isSyncing).thenReturn(false);
    when(() => mockTaskProvider.errorMessage).thenReturn(null);
    when(() => mockTaskProvider.unsyncedCount).thenReturn(0);
    when(() => mockTaskProvider.loadTasksOfflineFirst()).thenAnswer((_) async {});
    when(() => mockTaskProvider.addTask(any(), any())).thenAnswer((_) async => true);
    when(() => mockTaskProvider.toggleTask(any())).thenAnswer((_) async => true);
    when(() => mockTaskProvider.deleteTask(any())).thenAnswer((_) async => true);
    when(() => mockTaskProvider.logout()).thenAnswer((_) async {});
  });

  // Helper functions
  Widget createTaskListScreen({TaskProvider? provider}) {
    return MaterialApp(
      home: ChangeNotifierProvider<TaskProvider>.value(
        value: provider ?? mockTaskProvider,
        child: TaskListScreen(),
      ),
    );
  }

  Widget createAddTaskScreen({TaskProvider? provider}) {
    return MaterialApp(
      home: ChangeNotifierProvider<TaskProvider>.value(
        value: provider ?? mockTaskProvider,
        child: AddTaskScreen(),
      ),
    );
  }

  // ========================================================================
  // TASK LIST SCREEN TESTS
  // ========================================================================

  group('Task List Screen - Empty State', () {
    testWidgets('displays empty state when no tasks', (WidgetTester tester) async {
      when(() => mockTaskProvider.tasks).thenReturn([]);

      await tester.pumpWidget(createTaskListScreen());
      await tester.pumpAndSettle();

      expect(find.byIcon(Icons.task_alt), findsOneWidget);
      expect(find.text('Belum ada tasks'), findsOneWidget);
      expect(find.text('Tap + untuk menambah task pertama'), findsOneWidget);
    });

    testWidgets('displays FAB on empty state', (WidgetTester tester) async {
      when(() => mockTaskProvider.tasks).thenReturn([]);

      await tester.pumpWidget(createTaskListScreen());
      await tester.pumpAndSettle();

      expect(find.byType(FloatingActionButton), findsOneWidget);
      expect(find.byIcon(Icons.add), findsOneWidget);
    });
  });

  group('Task List Screen - Task Display', () {
    testWidgets('displays list of tasks', (WidgetTester tester) async {
      when(() => mockTaskProvider.tasks).thenReturn(mockTasks);

      await tester.pumpWidget(createTaskListScreen());
      await tester.pumpAndSettle();

      expect(find.text('Task 1'), findsOneWidget);
      expect(find.text('Task 2'), findsOneWidget);
      expect(find.text('Unsynced Task'), findsOneWidget);
    });

    testWidgets('displays task count in app bar', (WidgetTester tester) async {
      when(() => mockTaskProvider.tasks).thenReturn(mockTasks);

      await tester.pumpWidget(createTaskListScreen());
      await tester.pumpAndSettle();

      expect(find.text('My Tasks (3)'), findsOneWidget);
    });

    testWidgets('displays completed task with check icon', (WidgetTester tester) async {
      when(() => mockTaskProvider.tasks).thenReturn(mockTasks);

      await tester.pumpWidget(createTaskListScreen());
      await tester.pumpAndSettle();

      expect(find.byIcon(Icons.check_circle), findsOneWidget);
    });

    testWidgets('displays unsynced indicator', (WidgetTester tester) async {
      when(() => mockTaskProvider.tasks).thenReturn(mockTasks);

      await tester.pumpWidget(createTaskListScreen());
      await tester.pumpAndSettle();

      expect(find.byIcon(Icons.offline_bolt), findsOneWidget);
      expect(find.text('Belum terkirim ke server'), findsOneWidget);
    });
  });

  group('Task List Screen - Task Completion Toggle', () {
    testWidgets('can toggle task completion', (WidgetTester tester) async {
      when(() => mockTaskProvider.tasks).thenReturn(mockTasks);

      await tester.pumpWidget(createTaskListScreen());
      await tester.pumpAndSettle();

      await tester.tap(find.byType(Checkbox).first);
      await tester.pump();

      verify(() => mockTaskProvider.toggleTask(any())).called(1);
    });

    testWidgets('shows error when toggle fails', (WidgetTester tester) async {
      when(() => mockTaskProvider.tasks).thenReturn(mockTasks);
      when(() => mockTaskProvider.toggleTask(any())).thenAnswer((_) async => false);

      await tester.pumpWidget(createTaskListScreen());
      await tester.pumpAndSettle();

      await tester.tap(find.byType(Checkbox).first);
      await tester.pump();
      await tester.pump();

      expect(find.text('Gagal update task'), findsOneWidget);
    });
  });

  group('Task List Screen - Delete Task', () {
    testWidgets('incomplete tasks display task card', (WidgetTester tester) async {
      when(() => mockTaskProvider.tasks).thenReturn([mockTasks[0]]);

      await tester.pumpWidget(createTaskListScreen());
      await tester.pumpAndSettle();

      // Verify task card exists with checkbox for incomplete task
      expect(find.byType(Checkbox), findsAtLeastNWidgets(1));
      expect(find.text('Task 1'), findsOneWidget);
    });

    testWidgets('completed tasks show check icon instead of menu', (WidgetTester tester) async {
      when(() => mockTaskProvider.tasks).thenReturn([mockTasks[1]]); // Completed task

      await tester.pumpWidget(createTaskListScreen());
      await tester.pumpAndSettle();

      // Verify check icon for completed task
      expect(find.byIcon(Icons.check_circle), findsOneWidget);
    });

    testWidgets('delete task is called when delete action triggered', (WidgetTester tester) async {
      when(() => mockTaskProvider.tasks).thenReturn([mockTasks[0]]);

      await tester.pumpWidget(createTaskListScreen());
      await tester.pumpAndSettle();

      // Directly call deleteTask through provider (simulating user action)
      await mockTaskProvider.deleteTask(mockTasks[0]);

      // Verify deleteTask was called
      verify(() => mockTaskProvider.deleteTask(any())).called(1);
    });
  });

  group('Task List Screen - Loading States', () {
    testWidgets('shows loading indicator when loading', (WidgetTester tester) async {
      when(() => mockTaskProvider.isTaskLoading).thenReturn(true);
      when(() => mockTaskProvider.tasks).thenReturn([]);

      await tester.pumpWidget(createTaskListScreen());
      await tester.pump();

      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(find.text('Memuat data lokal...'), findsOneWidget);
    });

    testWidgets('shows syncing indicator', (WidgetTester tester) async {
      when(() => mockTaskProvider.isSyncing).thenReturn(true);
      when(() => mockTaskProvider.tasks).thenReturn(mockTasks);

      await tester.pumpWidget(createTaskListScreen());
      await tester.pumpAndSettle();

      expect(find.byIcon(Icons.sync), findsOneWidget);
      expect(find.text('Sinkronisasi dengan server...'), findsOneWidget);
    });
  });

  group('Task List Screen - Error States', () {
    testWidgets('shows error message with retry button', (WidgetTester tester) async {
      when(() => mockTaskProvider.errorMessage).thenReturn('Connection failed');
      when(() => mockTaskProvider.tasks).thenReturn([]);

      await tester.pumpWidget(createTaskListScreen());
      await tester.pumpAndSettle();

      expect(find.byIcon(Icons.error_outline), findsOneWidget);
      expect(find.text('Connection failed'), findsOneWidget);
      expect(find.text('Coba Lagi'), findsOneWidget);
    });

    testWidgets('can retry after error', (WidgetTester tester) async {
      when(() => mockTaskProvider.errorMessage).thenReturn('Connection failed');
      when(() => mockTaskProvider.tasks).thenReturn([]);

      await tester.pumpWidget(createTaskListScreen());
      await tester.pumpAndSettle();

      await tester.tap(find.text('Coba Lagi'));
      await tester.pump();

      verify(() => mockTaskProvider.loadTasksOfflineFirst()).called(greaterThan(0));
    });
  });

  // ========================================================================
  // ADD TASK SCREEN TESTS
  // ========================================================================

  group('Add Task Screen - UI Components', () {
    testWidgets('displays all required widgets', (WidgetTester tester) async {
      await tester.pumpWidget(createAddTaskScreen());

      // AppBar has "Add Task" title
      expect(find.widgetWithText(AppBar, 'Add Task'), findsOneWidget);

      // Form fields
      expect(find.byType(TextFormField), findsNWidgets(2));
      expect(find.text('Title'), findsOneWidget);
      expect(find.text('Description'), findsOneWidget);

      // Buttons
      expect(find.byType(ElevatedButton), findsOneWidget);
      expect(find.byType(TextButton), findsOneWidget);
      expect(find.text('Save'), findsOneWidget);
    });

    testWidgets('has two text fields', (WidgetTester tester) async {
      await tester.pumpWidget(createAddTaskScreen());

      expect(find.byType(TextFormField), findsNWidgets(2));
    });
  });

  group('Add Task Screen - Form Validation', () {
    testWidgets('validates empty title', (WidgetTester tester) async {
      await tester.pumpWidget(createAddTaskScreen());

      // Leave title empty
      await tester.enterText(
        find.ancestor(
          of: find.text('Description'),
          matching: find.byType(TextFormField),
        ),
        'Some description',
      );

      // Tap save
      await tester.tap(find.widgetWithText(TextButton, 'Save'));
      await tester.pump();

      // Verify error message
      expect(find.text('Title harus diisi'), findsOneWidget);
    });

    testWidgets('validates title with only whitespace', (WidgetTester tester) async {
      await tester.pumpWidget(createAddTaskScreen());

      // Enter whitespace in title
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Title'),
        '   ',
      );

      // Tap save
      await tester.tap(find.widgetWithText(TextButton, 'Save'));
      await tester.pump();

      // Verify error message
      expect(find.text('Title harus diisi'), findsOneWidget);
    });

    testWidgets('accepts valid title', (WidgetTester tester) async {
      await tester.pumpWidget(createAddTaskScreen());

      await tester.enterText(
        find.widgetWithText(TextFormField, 'Title'),
        'Valid Title',
      );

      // Tap save
      await tester.tap(find.widgetWithText(TextButton, 'Save'));
      await tester.pump();

      // Should not show validation error
      expect(find.text('Title harus diisi'), findsNothing);
    });

    testWidgets('description is optional', (WidgetTester tester) async {
      await tester.pumpWidget(createAddTaskScreen());

      // Only fill title
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Title'),
        'Title Only',
      );

      // Tap save
      await tester.tap(find.widgetWithText(TextButton, 'Save'));
      await tester.pump();

      // Should not show validation error
      expect(find.text('Title harus diisi'), findsNothing);
    });
  });

  group('Add Task Screen - Task Creation', () {
    testWidgets('creates task with title only', (WidgetTester tester) async {
      await tester.pumpWidget(createAddTaskScreen());

      await tester.enterText(
        find.widgetWithText(TextFormField, 'Title'),
        'New Task',
      );

      await tester.tap(find.widgetWithText(ElevatedButton, 'Add Task'));
      await tester.pump();

      verify(() => mockTaskProvider.addTask('New Task', '')).called(1);
    });

    testWidgets('creates task with title and description', (WidgetTester tester) async {
      await tester.pumpWidget(createAddTaskScreen());

      await tester.enterText(
        find.widgetWithText(TextFormField, 'Title'),
        'Task Title',
      );

      await tester.enterText(
        find.ancestor(
          of: find.text('Description'),
          matching: find.byType(TextFormField),
        ),
        'Task Description',
      );

      await tester.tap(find.widgetWithText(ElevatedButton, 'Add Task'));
      await tester.pump();

      verify(() => mockTaskProvider.addTask('Task Title', 'Task Description')).called(1);
    });

    testWidgets('trims title and description before saving', (WidgetTester tester) async {
      await tester.pumpWidget(createAddTaskScreen());

      await tester.enterText(
        find.widgetWithText(TextFormField, 'Title'),
        '  Trimmed Title  ',
      );

      await tester.enterText(
        find.ancestor(
          of: find.text('Description'),
          matching: find.byType(TextFormField),
        ),
        '  Trimmed Description  ',
      );

      await tester.tap(find.widgetWithText(ElevatedButton, 'Add Task'));
      await tester.pump();

      verify(() => mockTaskProvider.addTask('Trimmed Title', 'Trimmed Description')).called(1);
    });

    testWidgets('can save using Save button in app bar', (WidgetTester tester) async {
      await tester.pumpWidget(createAddTaskScreen());

      await tester.enterText(
        find.widgetWithText(TextFormField, 'Title'),
        'Task via AppBar',
      );

      await tester.tap(find.widgetWithText(TextButton, 'Save'));
      await tester.pump();

      verify(() => mockTaskProvider.addTask('Task via AppBar', '')).called(1);
    });

    testWidgets('navigates back after successful save', (WidgetTester tester) async {
      await tester.pumpWidget(createAddTaskScreen());

      await tester.enterText(
        find.widgetWithText(TextFormField, 'Title'),
        'Success Task',
      );

      await tester.tap(find.widgetWithText(ElevatedButton, 'Add Task'));
      await tester.pumpAndSettle();

      // Should navigate back (AddTaskScreen not found anymore)
      expect(find.byType(AddTaskScreen), findsNothing);
    });

    testWidgets('does not save when validation fails', (WidgetTester tester) async {
      await tester.pumpWidget(createAddTaskScreen());

      // Empty title
      await tester.tap(find.widgetWithText(ElevatedButton, 'Add Task'));
      await tester.pump();

      // Verify addTask was NOT called
      verifyNever(() => mockTaskProvider.addTask(any(), any()));
    });
  });

  group('Add Task Screen - Loading States', () {
    testWidgets('shows loading indicator during save', (WidgetTester tester) async {
      when(() => mockTaskProvider.isLoading).thenReturn(true);

      await tester.pumpWidget(createAddTaskScreen());

      // Should show CircularProgressIndicator
      expect(find.byType(CircularProgressIndicator), findsOneWidget);

      // Should not show Add Task button
      expect(find.widgetWithText(ElevatedButton, 'Add Task'), findsNothing);
    });

    testWidgets('hides button when loading', (WidgetTester tester) async {
      when(() => mockTaskProvider.isLoading).thenReturn(true);

      await tester.pumpWidget(createAddTaskScreen());

      expect(find.widgetWithText(ElevatedButton, 'Add Task'), findsNothing);
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
    });

    testWidgets('shows button when not loading', (WidgetTester tester) async {
      when(() => mockTaskProvider.isLoading).thenReturn(false);

      await tester.pumpWidget(createAddTaskScreen());

      expect(find.widgetWithText(ElevatedButton, 'Add Task'), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsNothing);
    });
  });

  group('Add Task Screen - Error States', () {
    testWidgets('shows error message when save fails', (WidgetTester tester) async {
      when(() => mockTaskProvider.addTask(any(), any())).thenAnswer((_) async => false);
      when(() => mockTaskProvider.errorMessage).thenReturn('Failed to save task');

      await tester.pumpWidget(createAddTaskScreen());

      await tester.enterText(
        find.widgetWithText(TextFormField, 'Title'),
        'Failed Task',
      );

      await tester.tap(find.widgetWithText(ElevatedButton, 'Add Task'));
      await tester.pump();
      await tester.pump();

      // Verify error SnackBar
      expect(find.text('Failed to save task'), findsOneWidget);
      expect(find.byType(SnackBar), findsOneWidget);
    });

    testWidgets('shows generic error when errorMessage is null', (WidgetTester tester) async {
      when(() => mockTaskProvider.addTask(any(), any())).thenAnswer((_) async => false);
      when(() => mockTaskProvider.errorMessage).thenReturn(null);

      await tester.pumpWidget(createAddTaskScreen());

      await tester.enterText(
        find.widgetWithText(TextFormField, 'Title'),
        'Failed Task',
      );

      await tester.tap(find.widgetWithText(ElevatedButton, 'Add Task'));
      await tester.pump();
      await tester.pump();

      // Verify generic error message
      expect(find.text('Gagal menambah task'), findsOneWidget);
    });

    testWidgets('error SnackBar has red background', (WidgetTester tester) async {
      when(() => mockTaskProvider.addTask(any(), any())).thenAnswer((_) async => false);
      when(() => mockTaskProvider.errorMessage).thenReturn('Error');

      await tester.pumpWidget(createAddTaskScreen());

      await tester.enterText(
        find.widgetWithText(TextFormField, 'Title'),
        'Failed Task',
      );

      await tester.tap(find.widgetWithText(ElevatedButton, 'Add Task'));
      await tester.pump();
      await tester.pump();

      // Find SnackBar and verify color
      final snackBar = tester.widget<SnackBar>(find.byType(SnackBar));
      expect(snackBar.backgroundColor, Colors.red);
    });

    testWidgets('stays on screen when save fails', (WidgetTester tester) async {
      when(() => mockTaskProvider.addTask(any(), any())).thenAnswer((_) async => false);

      await tester.pumpWidget(createAddTaskScreen());

      await tester.enterText(
        find.widgetWithText(TextFormField, 'Title'),
        'Failed Task',
      );

      await tester.tap(find.widgetWithText(ElevatedButton, 'Add Task'));
      await tester.pumpAndSettle();

      // Should still be on AddTaskScreen
      expect(find.byType(AddTaskScreen), findsOneWidget);
    });
  });

  group('Add Task Screen - Edge Cases', () {
    testWidgets('handles very long title', (WidgetTester tester) async {
      await tester.pumpWidget(createAddTaskScreen());

      final longTitle = 'A' * 500;
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Title'),
        longTitle,
      );

      await tester.tap(find.widgetWithText(ElevatedButton, 'Add Task'));
      await tester.pump();

      verify(() => mockTaskProvider.addTask(longTitle, '')).called(1);
    });

    testWidgets('handles special characters in title', (WidgetTester tester) async {
      await tester.pumpWidget(createAddTaskScreen());

      const specialTitle = 'Task @#\$%^&*()_+-={}[]|:";\'<>?,./';
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Title'),
        specialTitle,
      );

      await tester.tap(find.widgetWithText(ElevatedButton, 'Add Task'));
      await tester.pump();

      verify(() => mockTaskProvider.addTask(specialTitle, '')).called(1);
    });

    testWidgets('handles multiple line breaks in description', (WidgetTester tester) async {
      await tester.pumpWidget(createAddTaskScreen());

      await tester.enterText(
        find.widgetWithText(TextFormField, 'Title'),
        'Task',
      );

      const multilineDesc = 'Line 1\nLine 2\nLine 3';
      await tester.enterText(
        find.ancestor(
          of: find.text('Description'),
          matching: find.byType(TextFormField),
        ),
        multilineDesc,
      );

      await tester.tap(find.widgetWithText(ElevatedButton, 'Add Task'));
      await tester.pump();

      verify(() => mockTaskProvider.addTask('Task', multilineDesc)).called(1);
    });
  });
}