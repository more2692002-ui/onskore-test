
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:onskore_batch_one/account.dart';
import 'package:onskore_batch_one/main.dart';

void main() {
  testWidgets('subscription controls change the same session used by the shell', (tester) async {
    final accounts = MockAccountService();
    await accounts.signIn('inactive@example.test', MockAccountService.demoPassword);
    await tester.pumpWidget(OnskoreApp(service: accounts));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(NavigationDestination).last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Subscriptions'));
    await tester.pumpAndSettle();

    final list = find.byType(Scrollable).first;
    final controls = find.text('Demo controls');
    await tester.scrollUntilVisible(controls, 180, scrollable: list);
    await tester.tap(controls);
    await tester.pumpAndSettle();
    final active = find.widgetWithText(ChoiceChip, 'Active');
    await tester.scrollUntilVisible(active, 140, scrollable: list);
    await tester.tap(active);
    await tester.pumpAndSettle();
    expect((await accounts.restore())?.subscription, SubscriptionStatus.active);
    expect(find.text('Your subscription is now active.'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}

