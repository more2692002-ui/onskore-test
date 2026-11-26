import 'package:flutter_test/flutter_test.dart';
import 'package:onskore_batch_one/account.dart';

void main() {
  test('signup aliases share password changes and reset codes are single-use', () async {
    final service = MockAccountService();
    final account = await service.createAccount(
      name: 'Student',
      phone: '+20 1000000000',
      email: 'student@example.test',
      username: 'student',
      password: 'Initial123',
    );
    expect((await service.signIn('STUDENT', 'Initial123')).name, account.name);
    await service.requestPasswordReset('+201000000000');
    await expectLater(
      service.resetPassword('+201000000000', '111111', 'Newpass123'),
      throwsA(AccountFailure.invalidCode),
    );
    await service.resetPassword('+201000000000', MockAccountService.resetCode, 'Newpass123');
    expect((await service.signIn('student@example.test', 'Newpass123')).name, account.name);
    await expectLater(
      service.resetPassword('+201000000000', MockAccountService.resetCode, 'Newpass456'),
      throwsA(AccountFailure.invalidCode),
    );
  });

  test('predefined accounts represent every subscription status', () async {
    final service = MockAccountService();
    final cases = {
      'inactive': SubscriptionStatus.none,
      'active': SubscriptionStatus.active,
      'expired': SubscriptionStatus.expired,
      'pending': SubscriptionStatus.pending,
    };
    for (final entry in cases.entries) {
      final account = await service.signIn(
        '${entry.key}@example.test',
        MockAccountService.demoPassword,
      );
      expect(account.subscription, entry.value);
    }
    expect((await service.enterAsGuest()).isGuest, isTrue);
    await service.signOut();
    expect(await service.restore(), isNull);
  });
}

