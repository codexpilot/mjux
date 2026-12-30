import 'package:flutter_test/flutter_test.dart';
import 'package:jcore/jux.dart' show UxTargetPath;
import 'package:material_ui/material_ui.dart';
import 'package:mjux/src/workspace/workspace_drawers.dart';

void main() {
  for (final direction in TextDirection.values) {
    testWidgets('workspace stays left and account stays right in $direction', (
      t,
    ) async {
      final drawers = WorkspaceDrawers();
      final path = UxTargetPath.build(['studio', 'workspace']);
      final calls = <String>[];
      final left = find.byKey(const ValueKey('workspace-drawer'));
      final right = find.byKey(const ValueKey('account-drawer'));
      await t.pumpWidget(
        MaterialApp(
          home: Directionality(
            textDirection: direction,
            child: Builder(
              builder: (context) => drawers.scaffold(
                context,
                path: path,
                workspace: 'Metadata',
                applicationTitle: 'Studio',
                notificationsBuilder: (_) => const Text('New message'),
                fullSettings: true,
                onSettings: () => calls.add('settings'),
                onPassword: () => calls.add('password'),
                onSignOut: () => calls.add('exit'),
                onChangeDomain: () => calls.add('domain'),
                destinations: [
                  ListTile(
                    title: const Text('Models'),
                    onTap: () {
                      drawers.closeNavigation();
                      calls.add('models');
                    },
                  ),
                ],
                body: Row(
                  children: [
                    IconButton(
                      icon: const Icon(Icons.menu),
                      onPressed: drawers.openNavigation,
                    ),
                    drawers.accountButton(context, path),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
      Future<void> tap(Finder target) async {
        await t.tap(target);
        await t.pumpAndSettle();
      }

      for (final label in ['Workspace settings', 'Models']) {
        await tap(find.byIcon(Icons.menu));
        expect(t.getRect(left).left, 0);
        expect(right, findsNothing);
        expect(find.text('Workspace'), findsOneWidget);
        expect(find.text('Navigation'), findsOneWidget);
        expect(find.text('Change domain'), findsNothing);
        await tap(find.text(label));
        expect(left, findsNothing);
      }
      for (final label in ['Change password', 'Sign out', 'Change domain']) {
        await tap(find.byTooltip('Account'));
        expect(t.getRect(right).right, t.getSize(find.byType(Scaffold)).width);
        expect(left, findsNothing);
        expect(find.text('Workspace settings'), findsNothing);
        for (final text in [
          'Account',
          'Application',
          'Studio',
          'Notifications',
          'New message',
        ]) {
          expect(find.text(text), findsOneWidget);
        }
        expect(find.text('No notifications'), findsNothing);
        await tap(find.text(label));
        expect(right, findsNothing);
      }
      expect(calls, ['settings', 'models', 'password', 'exit', 'domain']);
    });
  }
}
