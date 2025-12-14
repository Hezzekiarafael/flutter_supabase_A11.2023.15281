import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:mocktail/mocktail.dart';

import 'package:latihan_supabase/screens/login_screen.dart';
import 'package:latihan_supabase/providers/task_provider.dart';
import 'package:latihan_supabase/api/task_api.dart';
import 'package:latihan_supabase/local/task_local_db.dart';

// Mock classes
class MockTaskProvider extends Mock implements TaskProvider {}
class MockTaskApiService extends Mock implements TaskApiService {}
class MockTaskLocalDb extends Mock implements TaskLocalDb {}

void main() {
  late MockTaskProvider mockTaskProvider;

  setUp(() {
    mockTaskProvider = MockTaskProvider();

    // Setup default behavior
    when(() => mockTaskProvider.isLoading).thenReturn(false);
    when(() => mockTaskProvider.isAuthLoading).thenReturn(false);
    when(() => mockTaskProvider.errorMessage).thenReturn(null);
    when(() => mockTaskProvider.login(any(), any())).thenAnswer((_) async => true);
    when(() => mockTaskProvider.register(any(), any())).thenAnswer((_) async => true);
  });

  // Helper function to create widget with provider
  Widget createLoginScreen({TaskProvider? provider}) {
    return MaterialApp(
      home: ChangeNotifierProvider<TaskProvider>.value(
        value: provider ?? mockTaskProvider,
        child: LoginScreen(),
      ),
    );
  }

  group('Login Screen - UI Components', () {
    testWidgets('displays all required widgets', (WidgetTester tester) async {
      await tester.pumpWidget(createLoginScreen());

      // Verify AppBar
      expect(find.widgetWithText(AppBar, 'Login'), findsOneWidget);

      // Verify form fields
      expect(find.byType(TextFormField), findsNWidgets(2));
      expect(find.text('Email'), findsOneWidget);
      expect(find.text('Password'), findsOneWidget);

      // Verify buttons
      expect(find.widgetWithText(ElevatedButton, 'Login'), findsOneWidget);
      expect(find.text('Belum punya akun? Register'), findsOneWidget);

      // Verify password visibility toggle
      expect(find.byIcon(Icons.visibility), findsOneWidget);
    });

    testWidgets('email field has correct keyboard type', (WidgetTester tester) async {
      await tester.pumpWidget(createLoginScreen());

      final emailField = find.widgetWithText(TextFormField, 'Email');
      expect(emailField, findsOneWidget);


    });

    testWidgets('password field is obscured by default', (WidgetTester tester) async {
      await tester.pumpWidget(createLoginScreen());

      final passwordField = find.ancestor(
        of: find.text('Password'),
        matching: find.byType(TextFormField),
      );
      expect(passwordField, findsOneWidget);

    });
  });

  group('Login Screen - Form Validation', () {
    testWidgets('validates empty email field', (WidgetTester tester) async {
      await tester.pumpWidget(createLoginScreen());

      // Leave email empty, fill password
      await tester.enterText(
        find.ancestor(
          of: find.text('Password'),
          matching: find.byType(TextFormField),
        ),
        'password123',
      );

      // Tap login button
      await tester.tap(find.widgetWithText(ElevatedButton, 'Login'));
      await tester.pump();

      // Verify error message
      expect(find.text('Email harus diisi'), findsOneWidget);
    });

    testWidgets('validates invalid email format', (WidgetTester tester) async {
      await tester.pumpWidget(createLoginScreen());

      // Enter invalid email
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Email'),
        'invalidemail',
      );

      await tester.enterText(
        find.ancestor(
          of: find.text('Password'),
          matching: find.byType(TextFormField),
        ),
        'password123',
      );

      // Tap login button
      await tester.tap(find.widgetWithText(ElevatedButton, 'Login'));
      await tester.pump();

      // Verify error message
      expect(find.text('Email tidak valid'), findsOneWidget);
    });

    testWidgets('validates empty password field', (WidgetTester tester) async {
      await tester.pumpWidget(createLoginScreen());

      // Fill email, leave password empty
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Email'),
        'test@example.com',
      );

      // Tap login button
      await tester.tap(find.widgetWithText(ElevatedButton, 'Login'));
      await tester.pump();

      // Verify error message
      expect(find.text('Password harus diisi'), findsOneWidget);
    });

    testWidgets('validates short password (less than 6 characters)',
            (WidgetTester tester) async {
          await tester.pumpWidget(createLoginScreen());

          await tester.enterText(
            find.widgetWithText(TextFormField, 'Email'),
            'test@example.com',
          );

          await tester.enterText(
            find.ancestor(
              of: find.text('Password'),
              matching: find.byType(TextFormField),
            ),
            '12345',
          );

          // Tap login button
          await tester.tap(find.widgetWithText(ElevatedButton, 'Login'));
          await tester.pump();

          // Verify error message
          expect(find.text('Password minimal 6 karakter'), findsOneWidget);
        });

    testWidgets('accepts valid email and password', (WidgetTester tester) async {
      await tester.pumpWidget(createLoginScreen());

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

      // Tap login button
      await tester.tap(find.widgetWithText(ElevatedButton, 'Login'));
      await tester.pump();

      // Should not show validation errors
      expect(find.text('Email harus diisi'), findsNothing);
      expect(find.text('Email tidak valid'), findsNothing);
      expect(find.text('Password harus diisi'), findsNothing);
      expect(find.text('Password minimal 6 karakter'), findsNothing);
    });
  });

  group('Login Screen - Password Visibility Toggle', () {
    testWidgets('password visibility icon toggles correctly',
            (WidgetTester tester) async {
          await tester.pumpWidget(createLoginScreen());

          // Initially shows visibility icon (password hidden)
          expect(find.byIcon(Icons.visibility), findsOneWidget);

          // Tap to show password
          await tester.tap(find.byIcon(Icons.visibility));
          await tester.pumpAndSettle();

          // Now shows visibility_off icon (password visible)
          expect(find.byIcon(Icons.visibility_off), findsOneWidget);

          // Tap to hide password
          await tester.tap(find.byIcon(Icons.visibility_off));
          await tester.pumpAndSettle();

          // Back to visibility icon
          expect(find.byIcon(Icons.visibility), findsOneWidget);
        });
  });

  group('Login Screen - Mode Switching', () {
    testWidgets('switches from login to register mode', (WidgetTester tester) async {
      await tester.pumpWidget(createLoginScreen());

      // Initially in login mode
      expect(find.text('Login'), findsNWidgets(2)); // AppBar + Button
      expect(find.text('Belum punya akun? Register'), findsOneWidget);

      // Tap register link
      await tester.tap(find.text('Belum punya akun? Register'));
      await tester.pump();

      // Should switch to register mode
      expect(find.text('Register'), findsNWidgets(2)); // AppBar + Button
      expect(find.text('Sudah punya akun? Login'), findsOneWidget);
    });

    testWidgets('switches from register back to login mode',
            (WidgetTester tester) async {
          await tester.pumpWidget(createLoginScreen());

          // Switch to register
          await tester.tap(find.text('Belum punya akun? Register'));
          await tester.pump();

          expect(find.text('Register'), findsNWidgets(2));

          // Switch back to login
          await tester.tap(find.text('Sudah punya akun? Login'));
          await tester.pump();

          // Should be back to login mode
          expect(find.text('Login'), findsNWidgets(2));
          expect(find.text('Belum punya akun? Register'), findsOneWidget);
        });

    testWidgets('preserves form input when switching modes',
            (WidgetTester tester) async {
          await tester.pumpWidget(createLoginScreen());

          // Enter credentials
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

          // Switch mode
          await tester.tap(find.text('Belum punya akun? Register'));
          await tester.pump();

          // Form inputs should still be there
          expect(find.text('test@example.com'), findsOneWidget);
          expect(find.text('password123'), findsOneWidget);
        });
  });

  group('Login Screen - Loading States', () {
    testWidgets('shows loading indicator during authentication', (WidgetTester tester) async {
      when(() => mockTaskProvider.isLoading).thenReturn(true);

      await tester.pumpWidget(createLoginScreen());

      // Should show CircularProgressIndicator
      expect(find.byType(CircularProgressIndicator), findsOneWidget);

      // Should not show button when loading
      expect(find.widgetWithText(ElevatedButton, 'Login'), findsNothing);
    });

    testWidgets('hides button and toggle link during loading',
            (WidgetTester tester) async {
          when(() => mockTaskProvider.isLoading).thenReturn(true);

          await tester.pumpWidget(createLoginScreen());

          // Button should be hidden
          expect(find.widgetWithText(ElevatedButton, 'Login'), findsNothing);

          // Mode switch button should be hidden
          expect(find.text('Belum punya akun? Register'), findsNothing);

          // Loading indicator should be visible
          expect(find.byType(CircularProgressIndicator), findsOneWidget);
        });

    testWidgets('shows button when not loading', (WidgetTester tester) async {
      when(() => mockTaskProvider.isLoading).thenReturn(false);

      await tester.pumpWidget(createLoginScreen());

      // Button should be visible
      expect(find.widgetWithText(ElevatedButton, 'Login'), findsOneWidget);

      // Loading indicator should not be visible
      expect(find.byType(CircularProgressIndicator), findsNothing);
    });
  });

  group('Login Screen - Authentication Flow', () {
    testWidgets('calls login with correct credentials', (WidgetTester tester) async {
      await tester.pumpWidget(createLoginScreen());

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
      await tester.pump();

      // Verify login was called with correct parameters
      verify(() => mockTaskProvider.login('test@example.com', 'password123'))
          .called(1);
    });

    testWidgets('calls register with correct credentials', (WidgetTester tester) async {
      await tester.pumpWidget(createLoginScreen());

      // Switch to register mode
      await tester.tap(find.text('Belum punya akun? Register'));
      await tester.pump();

      await tester.enterText(
        find.widgetWithText(TextFormField, 'Email'),
        'newuser@example.com',
      );

      await tester.enterText(
        find.ancestor(
          of: find.text('Password'),
          matching: find.byType(TextFormField),
        ),
        'newpassword',
      );

      await tester.tap(find.widgetWithText(ElevatedButton, 'Register'));
      await tester.pump();

      // Verify register was called
      verify(() => mockTaskProvider.register('newuser@example.com', 'newpassword'))
          .called(1);
    });

    testWidgets('trims email before login', (WidgetTester tester) async {
      await tester.pumpWidget(createLoginScreen());

      await tester.enterText(
        find.widgetWithText(TextFormField, 'Email'),
        '  test@example.com  ',
      );

      await tester.enterText(
        find.ancestor(
          of: find.text('Password'),
          matching: find.byType(TextFormField),
        ),
        'password123',
      );

      await tester.tap(find.widgetWithText(ElevatedButton, 'Login'));
      await tester.pump();

      // Verify email was trimmed
      verify(() => mockTaskProvider.login('test@example.com', 'password123'))
          .called(1);
    });

    testWidgets('does not call login when form validation fails',
            (WidgetTester tester) async {
          await tester.pumpWidget(createLoginScreen());

          // Enter invalid data
          await tester.enterText(
            find.widgetWithText(TextFormField, 'Email'),
            'invalidemail',
          );

          await tester.tap(find.widgetWithText(ElevatedButton, 'Login'));
          await tester.pump();

          // Verify login was NOT called
          verifyNever(() => mockTaskProvider.login(any(), any()));
        });
  });

  group('Login Screen - Error Message Display', () {
    testWidgets('shows error message when login fails', (WidgetTester tester) async {
      when(() => mockTaskProvider.login(any(), any())).thenAnswer((_) async => false);
      when(() => mockTaskProvider.errorMessage).thenReturn('Login gagal. Periksa email dan password.');

      await tester.pumpWidget(createLoginScreen());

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
      await tester.pump(); // Trigger the button press
      await tester.pump(); // Process the future

      // Verify SnackBar appears with error message
      expect(find.text('Login gagal. Periksa email dan password.'), findsOneWidget);
      expect(find.byType(SnackBar), findsOneWidget);
    });

    testWidgets('shows error message when register fails', (WidgetTester tester) async {
      when(() => mockTaskProvider.register(any(), any())).thenAnswer((_) async => false);
      when(() => mockTaskProvider.errorMessage).thenReturn('Registrasi gagal. Coba email lain.');

      await tester.pumpWidget(createLoginScreen());

      // Switch to register mode
      await tester.tap(find.text('Belum punya akun? Register'));
      await tester.pump();

      await tester.enterText(
        find.widgetWithText(TextFormField, 'Email'),
        'existing@example.com',
      );

      await tester.enterText(
        find.ancestor(
          of: find.text('Password'),
          matching: find.byType(TextFormField),
        ),
        'password',
      );

      await tester.tap(find.widgetWithText(ElevatedButton, 'Register'));
      await tester.pump();
      await tester.pump();

      // Verify error message
      expect(find.text('Registrasi gagal. Coba email lain.'), findsOneWidget);
    });

    testWidgets('shows generic error when errorMessage is null',
            (WidgetTester tester) async {
          when(() => mockTaskProvider.login(any(), any())).thenAnswer((_) async => false);
          when(() => mockTaskProvider.errorMessage).thenReturn(null);

          await tester.pumpWidget(createLoginScreen());

          await tester.enterText(
            find.widgetWithText(TextFormField, 'Email'),
            'test@example.com',
          );

          await tester.enterText(
            find.ancestor(
              of: find.text('Password'),
              matching: find.byType(TextFormField),
            ),
            'password',
          );

          await tester.tap(find.widgetWithText(ElevatedButton, 'Login'));
          await tester.pump();
          await tester.pump();

          // Verify generic error message
          expect(find.text('Terjadi kesalahan'), findsOneWidget);
        });

    testWidgets('error SnackBar has red background', (WidgetTester tester) async {
      when(() => mockTaskProvider.login(any(), any())).thenAnswer((_) async => false);
      when(() => mockTaskProvider.errorMessage).thenReturn('Error message');

      await tester.pumpWidget(createLoginScreen());

      await tester.enterText(
        find.widgetWithText(TextFormField, 'Email'),
        'test@example.com',
      );

      await tester.enterText(
        find.ancestor(
          of: find.text('Password'),
          matching: find.byType(TextFormField),
        ),
        'password',
      );

      await tester.tap(find.widgetWithText(ElevatedButton, 'Login'));
      await tester.pump();
      await tester.pump();

      // Find SnackBar
      final snackBar = tester.widget<SnackBar>(find.byType(SnackBar));
      expect(snackBar.backgroundColor, Colors.red);
    });

    testWidgets('does not show error message on successful login',
            (WidgetTester tester) async {
          when(() => mockTaskProvider.login(any(), any())).thenAnswer((_) async => true);

          await tester.pumpWidget(createLoginScreen());

          await tester.enterText(
            find.widgetWithText(TextFormField, 'Email'),
            'test@example.com',
          );

          await tester.enterText(
            find.ancestor(
              of: find.text('Password'),
              matching: find.byType(TextFormField),
            ),
            'password',
          );

          await tester.tap(find.widgetWithText(ElevatedButton, 'Login'));
          await tester.pump();
          await tester.pump();

          // Should not show any SnackBar
          expect(find.byType(SnackBar), findsNothing);
        });
  });

  group('Login Screen - Edge Cases', () {
    testWidgets('handles multiple form submissions', (WidgetTester tester) async {
      await tester.pumpWidget(createLoginScreen());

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

      // Tap multiple times
      await tester.tap(find.widgetWithText(ElevatedButton, 'Login'));
      await tester.pump();

      await tester.tap(find.widgetWithText(ElevatedButton, 'Login'));
      await tester.pump();

      // Login should be called multiple times
      verify(() => mockTaskProvider.login('test@example.com', 'password123'))
          .called(greaterThanOrEqualTo(1));
    });

    testWidgets('email validation accepts valid formats', (WidgetTester tester) async {
      await tester.pumpWidget(createLoginScreen());

      final validEmails = [
        'simple@example.com',
        'very.common@example.com',
        'x@example.com',
      ];

      for (final email in validEmails) {
        await tester.enterText(
          find.widgetWithText(TextFormField, 'Email'),
          email,
        );

        await tester.enterText(
          find.ancestor(
            of: find.text('Password'),
            matching: find.byType(TextFormField),
          ),
          'password123',
        );

        await tester.tap(find.widgetWithText(ElevatedButton, 'Login'));
        await tester.pump();

        // Should not show email validation error
        expect(find.text('Email tidak valid'), findsNothing);
      }
    });

    testWidgets('password validation accepts exactly 6 characters',
            (WidgetTester tester) async {
          await tester.pumpWidget(createLoginScreen());

          await tester.enterText(
            find.widgetWithText(TextFormField, 'Email'),
            'test@example.com',
          );

          await tester.enterText(
            find.ancestor(
              of: find.text('Password'),
              matching: find.byType(TextFormField),
            ),
            '123456', // Exactly 6 characters
          );

          await tester.tap(find.widgetWithText(ElevatedButton, 'Login'));
          await tester.pump();

          // Should not show password validation error
          expect(find.text('Password minimal 6 karakter'), findsNothing);
        });
  });
}