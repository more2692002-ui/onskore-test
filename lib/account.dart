enum SubscriptionStatus { none, active, expired, pending }

class AccountSession {
  const AccountSession({
    required this.name,
    this.isGuest = false,
    this.subscription = SubscriptionStatus.none,
  });

  final String name;
  final bool isGuest;
  final SubscriptionStatus subscription;
}

enum AccountFailure { rejected, duplicate, invalidCode }

abstract interface class AccountService {
  Future<AccountSession?> restore();
  Future<AccountSession> signIn(String identifier, String password);
  Future<AccountSession> signInWithGoogle();
  Future<AccountSession> enterAsGuest();
  Future<AccountSession> createAccount({
    required String name,
    required String phone,
    required String password,
    String? email,
    String? username,
  });
  Future<void> requestPasswordReset(String identifier);
  Future<void> resetPassword(String identifier, String code, String password);
  Future<void> signOut();
  AccountSession updateSession({String? name, SubscriptionStatus? subscription});
}

class _MockAccount {
  _MockAccount(this.session, this.password);
  AccountSession session;
  String password;
}

abstract interface class AccountEditor {
  AccountSession updateSession({String? name, SubscriptionStatus? subscription});
  Future<void> changePassword(String currentPassword, String newPassword);
}

class MockAccountService implements AccountService, AccountEditor {
  static const demoPassword = 'Demo1234';
  static const resetCode = '123456';

  final _accounts = <String, _MockAccount>{
    'active@example.test': _MockAccount(
      const AccountSession(name: 'Active Student', subscription: SubscriptionStatus.active),
      demoPassword,
    ),
    'inactive@example.test': _MockAccount(
      const AccountSession(name: 'Inactive Student'),
      demoPassword,
    ),
    'expired@example.test': _MockAccount(
      const AccountSession(name: 'Expired Student', subscription: SubscriptionStatus.expired),
      demoPassword,
    ),
    'pending@example.test': _MockAccount(
      const AccountSession(name: 'Pending Student', subscription: SubscriptionStatus.pending),
      demoPassword,
    ),
  };
  final _resetRequests = <String>{};
  AccountSession? _session;

  String _key(String value) {
    final trimmed = value.trim();
    if (RegExp(r'^\+?[0-9 ()-]+$').hasMatch(trimmed)) {
      return trimmed.replaceAll(RegExp(r'[ ()-]'), '');
    }
    return trimmed.toLowerCase();
  }

  @override
  Future<AccountSession?> restore() async => _session;

  @override
  Future<AccountSession> signIn(String identifier, String password) async {
    final account = _accounts[_key(identifier)];
    if (account == null || account.password != password) throw AccountFailure.rejected;
    _session = account.session;
    return account.session;
  }

  @override
  Future<AccountSession> signInWithGoogle() async {
    const session = AccountSession(name: 'Demo Google Student');
    _session = session;
    return session;
  }

  @override
  Future<AccountSession> enterAsGuest() async {
    const session = AccountSession(name: 'Guest', isGuest: true);
    _session = session;
    return session;
  }

  @override
  Future<AccountSession> createAccount({
    required String name,
    required String phone,
    required String password,
    String? email,
    String? username,
  }) async {
    final aliases = [phone, email, username]
        .whereType<String>().map(_key).where((key) => key.isNotEmpty).toSet();
    if (aliases.any(_accounts.containsKey)) throw AccountFailure.duplicate;
    final session = AccountSession(name: name.trim());
    final account = _MockAccount(session, password);
    for (final alias in aliases) {
      _accounts[alias] = account;
    }
    _session = session;
    return session;
  }

  @override
  Future<void> requestPasswordReset(String identifier) async {
    _resetRequests.add(_key(identifier));
  }

  @override
  Future<void> resetPassword(String identifier, String code, String password) async {
    final key = _key(identifier);
    final account = _accounts[key];
    if (!_resetRequests.contains(key) || code.trim() != resetCode || account == null) {
      throw AccountFailure.invalidCode;
    }
    account.password = password;
    _resetRequests.removeWhere((alias) => identical(_accounts[alias], account));
  }

  _MockAccount? _currentAccount(AccountSession session) {
    for (final account in _accounts.values) {
      if (identical(account.session, session)) return account;
    }
    return null;
  }

  @override
  AccountSession updateSession({String? name, SubscriptionStatus? subscription}) {
    final previous = _session;
    if (previous == null || previous.isGuest) throw AccountFailure.rejected;
    final updated = AccountSession(
      name: name ?? previous.name,
      subscription: subscription ?? previous.subscription,
    );
    final account = _currentAccount(previous);
    if (account != null) account.session = updated;
    _session = updated;
    return updated;
  }

  @override
  Future<void> changePassword(String currentPassword, String newPassword) async {
    final session = _session;
    final account = session == null ? null : _currentAccount(session);
    if (account == null || account.password != currentPassword || newPassword.length < 8) {
      throw AccountFailure.rejected;
    }
    account.password = newPassword;
  }

  @override
  Future<void> signOut() async => _session = null;
}
