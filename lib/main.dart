
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'account.dart';
import 'appearance.dart';
import 'course_service.dart';
import 'course_ui.dart';
import 'student_services.dart';
import 'student_ui.dart';

void main() => runApp(OnskoreApp(service: MockAccountService()));

const brandBlue = Color(0xFF24339A);
const brandLightBlue = Color(0xFF2888E7);

class Routes {
  static const splash = '/splash';
  static const login = '/login';
  static const signup = '/signup';
  static const reset = '/reset-password';
  static const main = '/main';
}

class OnskoreApp extends StatefulWidget {
  const OnskoreApp({super.key, required this.service, this.courseServiceFactory, this.subscriptionServiceFactory, this.studyServiceFactory});
  final CourseService Function(AccountSession)? courseServiceFactory;
  final SubscriptionService Function(AccountSession)? subscriptionServiceFactory;
  final StudyService Function(AccountSession)? studyServiceFactory;
  final AccountService service;

  @override
  State<OnskoreApp> createState() => _OnskoreAppState();
}

class _OnskoreAppState extends State<OnskoreApp> {
  ThemeMode _mode = ThemeMode.system;

  ThemeData _theme(Brightness brightness) {
    return ThemeData(
      useMaterial3: true,
      colorScheme: ColorScheme.fromSeed(seedColor: brandBlue, brightness: brightness),
      inputDecorationTheme: const InputDecorationTheme(
        border: OutlineInputBorder(borderRadius: BorderRadius.all(Radius.circular(12))),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size.fromHeight(48),
          shape: const RoundedRectangleBorder(
            borderRadius: BorderRadius.all(Radius.circular(12)),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AppearanceScope(
      mode: _mode,
      select: (mode) => setState(() => _mode = mode),
      child: MaterialApp(
        title: 'Onskore',
        debugShowCheckedModeBanner: false,
        theme: _theme(Brightness.light),
        darkTheme: _theme(Brightness.dark),
        themeMode: _mode,
        supportedLocales: const [Locale('en'), Locale('ar')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        initialRoute: Routes.splash,
        onGenerateInitialRoutes: (_) => [_splash()],
        onGenerateRoute: (settings) {
          final arguments = settings.arguments;
          final Widget page = switch (settings.name) {
            Routes.signup => AccountForm(service: widget.service, mode: FormMode.signup),
            Routes.reset => AccountForm(
                service: widget.service,
                mode: FormMode.reset,
                initialIdentifier: arguments is String ? arguments : '',
              ),
            Routes.main when arguments is AccountSession => MainShell(
                service: widget.service,
                session: arguments,
                courseServiceFactory: widget.courseServiceFactory,
                subscriptionServiceFactory: widget.subscriptionServiceFactory,
                studyServiceFactory: widget.studyServiceFactory,
              ),
            _ => AccountForm(service: widget.service, mode: FormMode.login),
          };
          return MaterialPageRoute<void>(settings: settings, builder: (_) => page);
        },
      ),
    );
  }

  Route<void> _splash() => MaterialPageRoute<void>(
        settings: const RouteSettings(name: Routes.splash),
        builder: (_) => SplashScreen(service: widget.service),
      );
}

String copy(BuildContext context, String en, String ar) =>
    Localizations.localeOf(context).languageCode == 'ar' ? ar : en;

void replaceStack(BuildContext context, String route, [Object? arguments]) {
  Navigator.of(context).pushNamedAndRemoveUntil(
    route, (_) => false, arguments: arguments,
  );
}

class BrandLogo extends StatelessWidget {
  const BrandLogo({super.key, required this.size});
  final double size;
  @override
  Widget build(BuildContext context) => Image.asset(
        'assets/logo.png',
        width: size,
        height: size,
        fit: BoxFit.contain,
        semanticLabel: 'Onskore',
      );
}

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key, required this.service});
  final AccountService service;

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _restore();
  }

  Future<void> _restore() async {
    try {
      final session = await widget.service.restore();
      await Future<void>.delayed(const Duration(milliseconds: 550));
      if (!mounted) return;
      replaceStack(context, session == null ? Routes.login : Routes.main, session);
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const BrandLogo(size: 106),
              const SizedBox(height: 24),
              if (_failed)
                TextButton(
                  onPressed: () {
                    setState(() => _failed = false);
                    _restore();
                  },
                  child: Text(copy(context, 'Retry Connection', 'أعد محاولة الاتصال')),
                )
              else
                const SizedBox(width: 24, height: 24, child: CircularProgressIndicator()),
            ],
          ),
        ),
      );
}

enum FormMode { login, signup, reset }

class AccountForm extends StatefulWidget {
  const AccountForm({
    super.key,
    required this.service,
    required this.mode,
    this.initialIdentifier = '',
  });

  final AccountService service;
  final FormMode mode;
  final String initialIdentifier;

  @override
  State<AccountForm> createState() => _AccountFormState();
}

class _AccountFormState extends State<AccountForm> {
  final _form = GlobalKey<FormState>();
  final _identifier = TextEditingController();
  final _password = TextEditingController();
  final _repeat = TextEditingController();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _username = TextEditingController();
  final _code = TextEditingController();
  bool _showPassword = false;
  bool _showRepeat = false;
  bool _busy = false;
  bool _codeRequested = false;
  String? _message;
  bool _isError = false;

  bool get _login => widget.mode == FormMode.login;
  bool get _signup => widget.mode == FormMode.signup;
  bool get _reset => widget.mode == FormMode.reset;

  @override
  void initState() {
    super.initState();
    _identifier.text = widget.initialIdentifier;
  }

  @override
  void dispose() {
    for (final controller in [
      _identifier, _password, _repeat, _name, _email, _username, _code,
    ]) {
      controller.dispose();
    }
    super.dispose();
  }

  String _t(String en, String ar) => copy(context, en, ar);

  String? _required(String? value, String message) =>
      value == null || value.trim().isEmpty ? message : null;

  String? _checkPassword(String? value) {
    if (value == null || value.isEmpty) {
      return _t('Enter your password.', 'أدخل كلمة المرور.');
    }
    if (!_login && value.length < 8) {
      return _t(
        'Password must be at least 8 characters.',
        'يجب أن تتكوّن كلمة المرور من 8 أحرف على الأقل.',
      );
    }
    return null;
  }

  Future<void> _run(Future<void> Function() action) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _message = null;
      _isError = false;
    });
    try {
      await action();
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _isError = true;
        _message = switch (error) {
          AccountFailure.duplicate => _t('An account already exists.', 'الحساب موجود بالفعل.'),
          AccountFailure.invalidCode => _t('Failed to reset password', 'تعذّرت إعادة تعيين كلمة المرور.'),
          AccountFailure.rejected => _t('Check your sign-in details and try again.', 'راجع بيانات الدخول وحاول مرة أخرى.'),
          _ => _t('Something went wrong. Try again.', 'حدث خطأ. حاول مرة أخرى.'),
        };
      });
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _openMain(AccountSession session, {String? feedback}) {
    if (!mounted) return;
    if (feedback != null) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(feedback)));
    }
    replaceStack(context, Routes.main, session);
  }

  Future<void> _requestCode() async {
    await widget.service.requestPasswordReset(_identifier.text);
    if (!mounted) return;
    setState(() {
      _codeRequested = true;
      _message = _t('Enter the code we sent you and your new password.', 'أدخل الرمز المُرسل إليك وكلمة المرور الجديدة.');
    });
  }

  void _submit() {
    if (_busy || !(_form.currentState?.validate() ?? false)) return;
    FocusScope.of(context).unfocus();
    _run(() async {
      final identifier = _identifier.text;
      final password = _password.text;
      if (_login) {
        _openMain(await widget.service.signIn(identifier, password));
        return;
      }
      if (_signup) {
        final session = await widget.service.createAccount(
          name: _name.text, phone: identifier, password: password,
          email: _email.text, username: _username.text,
        );
        if (mounted) {
          _openMain(session, feedback: _t('Account created successfully!', 'تم إنشاء الحساب بنجاح!'));
        }
        return;
      }
      if (!_codeRequested) {
        await _requestCode();
        return;
      }
      await widget.service.resetPassword(identifier, _code.text, password);
      if (!mounted) return;
      Navigator.of(context).pop();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(_t('Your password has been reset successfully.', 'تمت إعادة تعيين كلمة المرور بنجاح.'))),
      );
    });
  }

  Widget _field(
    TextEditingController controller,
    String label, {
    String? Function(String?)? validator,
    String? hint,
    TextInputType? keyboard,
    Iterable<String>? autofill,
  }) {
    return TextFormField(
      controller: controller,
      enabled: !_busy,
      keyboardType: keyboard,
      autofillHints: autofill,
      validator: validator,
      textInputAction: TextInputAction.next,
      decoration: InputDecoration(labelText: label, hintText: hint),
    );
  }

  Widget _passwordField({bool repeat = false}) {
    final visible = repeat ? _showRepeat : _showPassword;
    final label = repeat
        ? (_reset ? _t('Repeat new password', 'كرّر كلمة المرور الجديدة') : _t('Repeat password', 'كرّر كلمة المرور'))
        : (_reset ? _t('New password', 'كلمة المرور الجديدة') : _t('Password', 'كلمة المرور'));
    return TextFormField(
      controller: repeat ? _repeat : _password,
      enabled: !_busy,
      obscureText: !visible,
      enableSuggestions: false,
      autocorrect: false,
      autofillHints: [_login ? AutofillHints.password : AutofillHints.newPassword],
      textInputAction: _login || repeat ? TextInputAction.done : TextInputAction.next,
      onFieldSubmitted: _login || repeat ? (_) => _submit() : null,
      validator: repeat
          ? (value) => value != _password.text ? _t('Passwords do not match.', 'كلمتا المرور غير متطابقتين.') : null
          : _checkPassword,
      decoration: InputDecoration(
        labelText: label,
        suffixIcon: IconButton(
          tooltip: visible ? _t('Hide password', 'إخفاء كلمة المرور') : _t('Show password', 'إظهار كلمة المرور'),
          onPressed: () => setState(() {
            if (repeat) {
              _showRepeat = !visible;
            } else {
              _showPassword = !visible;
            }
          }),
          icon: Icon(visible ? Icons.visibility_off_outlined : Icons.visibility_outlined),
        ),
      ),
    );
  }

  List<Widget> _fields() {
    final needsPassword = !_reset || _codeRequested;
    return [
      if (_signup)
        _field(_name, _t('Full name', 'الاسم بالكامل'),
          autofill: const [AutofillHints.name],
          validator: (value) => _required(value, _t('Enter your full name.', 'أدخل الاسم بالكامل.'))),
      if (!_codeRequested)
        _field(
          _identifier,
          _signup ? _t('Phone (with country code)', 'الهاتف مع رمز الدولة') : _t('Phone or email', 'الهاتف أو البريد الإلكتروني'),
          hint: _signup ? '+20' : null,
          keyboard: _signup ? TextInputType.phone : TextInputType.emailAddress,
          autofill: [_signup ? AutofillHints.telephoneNumber : AutofillHints.username],
          validator: (value) {
            if (!_signup) return _required(value, _t('Enter your phone or email.', 'أدخل رقم الهاتف أو البريد الإلكتروني.'));
            final phone = value?.trim().replaceAll(RegExp(r'[ ()-]'), '') ?? '';
            if (!RegExp(r'^\+?[0-9]{7,15}$').hasMatch(phone)) {
              return _t('Enter a valid phone number.', 'أدخل رقم هاتف صحيحًا.');
            }
            return null;
          },
        ),
      if (_signup) ...[
        _field(_email, _t('Email (optional)', 'البريد الإلكتروني (اختياري)'),
          keyboard: TextInputType.emailAddress,
          autofill: const [AutofillHints.email],
          validator: (value) {
            final email = value?.trim() ?? '';
            return email.isNotEmpty && !RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(email)
                ? _t('Enter a valid email address.', 'أدخل بريدًا إلكترونيًا صحيحًا.') : null;
          }),
        _field(_username, _t('Username (optional)', 'اسم المستخدم (اختياري)')),
      ],
      if (_codeRequested)
        _field(
          _code, _t('Reset code', 'رمز إعادة التعيين'),
          keyboard: TextInputType.number,
          autofill: const [AutofillHints.oneTimeCode],
          validator: (value) => _required(value, _t('Enter the reset code.', 'أدخل رمز إعادة التعيين.')),
        ),
      if (needsPassword) _passwordField(),
      if (needsPassword && !_login) _passwordField(repeat: true),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final title = switch (widget.mode) {
      FormMode.login => _t('Welcome back', 'مرحبًا بعودتك'),
      FormMode.signup => _t('Create your account', 'أنشئ حسابك'),
      FormMode.reset => _codeRequested ? _t('Enter Reset Code', 'أدخل رمز إعادة التعيين') : _t('Reset Password', 'إعادة تعيين كلمة المرور'),
    };
    final submit = switch (widget.mode) {
      FormMode.login => _t('SIGN IN', 'تسجيل الدخول'),
      FormMode.signup => _t('CREATE ACCOUNT', 'إنشاء حساب'),
      FormMode.reset => _codeRequested ? _t('Reset Password', 'إعادة تعيين كلمة المرور') : _t('SEND CODE', 'إرسال الرمز'),
    };
    final styles = Theme.of(context);
    return Scaffold(
      appBar: _login ? null : AppBar(),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, viewport) => SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: (viewport.maxHeight - 40).clamp(0.0, double.infinity).toDouble()),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 420),
                  child: AutofillGroup(
                    child: Form(
                      key: _form,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Center(child: BrandLogo(size: 84)),
                          const SizedBox(height: 18),
                          Text(title, textAlign: TextAlign.center, style: styles.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold)),
                          if (_signup) ...[
                            const SizedBox(height: 8),
                            Text(
                              _t('Phone is required to sign up. Email and username are optional.', 'رقم الهاتف مطلوب لإنشاء الحساب. البريد واسم المستخدم اختياريان.'),
                              textAlign: TextAlign.center,
                            ),
                          ],
                          const SizedBox(height: 24),
                          for (final field in _fields()) ...[field, const SizedBox(height: 12)],
                          if (_login)
                            Align(
                              alignment: AlignmentDirectional.centerEnd,
                              child: TextButton(
                                onPressed: _busy ? null : () => Navigator.of(context).pushNamed(Routes.reset, arguments: _identifier.text),
                                child: Text(_t('Forgot password?', 'نسيت كلمة المرور؟')),
                              ),
                            ),
                          if (_message != null)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 12),
                              child: Semantics(
                                liveRegion: true,
                                child: Text(_message!, style: TextStyle(color: _isError ? styles.colorScheme.error : styles.colorScheme.onSurface)),
                              ),
                            ),
                          FilledButton(
                            onPressed: _busy ? null : _submit,
                            child: _busy
                                ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                                : Text(submit),
                          ),
                          if (_codeRequested)
                            TextButton(onPressed: _busy ? null : () => _run(_requestCode), child: Text(_t('Resend code', 'إعادة إرسال الرمز'))),
                          if (_login) ...[
                            const SizedBox(height: 16),
                            Row(children: [
                              const Expanded(child: Divider()),
                              Padding(padding: const EdgeInsets.symmetric(horizontal: 12), child: Text(_t('or', 'أو'))),
                              const Expanded(child: Divider()),
                            ]),
                            const SizedBox(height: 12),
                            OutlinedButton.icon(
                              onPressed: _busy ? null : () => _run(() async => _openMain(await widget.service.signInWithGoogle())),
                              icon: const Text('G', style: TextStyle(fontWeight: FontWeight.bold, color: brandLightBlue)),
                              label: Text(_t('Continue with Google', 'المتابعة باستخدام Google')),
                            ),
                            TextButton(
                              onPressed: _busy ? null : () => _run(() async => _openMain(await widget.service.enterAsGuest())),
                              child: Text(_t('Continue as Guest', 'المتابعة كضيف')),
                            ),
                          ],
                          if (_login || _signup)
                            Wrap(
                              alignment: WrapAlignment.center,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                Text(_login ? _t("Don't have an account?", 'ليس لديك حساب؟') : _t('Already have an account?', 'لديك حساب بالفعل؟')),
                                TextButton(
                                  onPressed: _busy ? null : () {
                                    if (_signup) {
                                      Navigator.of(context).pop();
                                    } else {
                                      Navigator.of(context).pushNamed(Routes.signup);
                                    }
                                  },
                                  child: Text(_login ? _t('Sign up', 'إنشاء حساب') : _t('Sign in', 'تسجيل الدخول')),
                                ),
                              ],
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class MainShell extends StatefulWidget {
  const MainShell({super.key, required this.service, required this.session, this.courseServiceFactory, this.subscriptionServiceFactory, this.studyServiceFactory});
  final CourseService Function(AccountSession)? courseServiceFactory;
  final SubscriptionService Function(AccountSession)? subscriptionServiceFactory;
  final StudyService Function(AccountSession)? studyServiceFactory;
  final AccountService service;
  final AccountSession session;

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  int _tab = 0;
  int _courseRevision = 0;
  late AccountSession _session = widget.session;
  late final CourseArea _courseArea = CourseArea(
    widget.courseServiceFactory?.call(_session) ?? MockCourseService(_session),
    _session,
    _leave,
    () {
      if (mounted) setState(() => _courseRevision++);
    },
    openSubscriptions: (context) => _studentArea.offers(context),
    download: (context, course, lesson) => _studentArea.download(context, course, lesson),
  );
  late final StudentArea _studentArea = StudentArea(
    session: _session,
    account: widget.service,
    courses: _courseArea,
    subscriptions: widget.subscriptionServiceFactory?.call(_session) ?? MockSubscriptionService(),
    study: widget.studyServiceFactory?.call(_session) ?? MockStudyService(),
    onSession: _updateSession,
    signOut: _leave,
  );

  void _updateSession({String? name, SubscriptionStatus? status}) {
    if (!mounted) return;
    final account = widget.service;
    final next = account is AccountEditor
      ? account.updateSession(name: name, subscription: status)
      : AccountSession(name: name ?? _session.name, isGuest: _session.isGuest,
          subscription: status ?? _session.subscription);
    setState(() {
      _session = next;
      _courseArea.session = next;
      _studentArea.session = next;
      final courseService = _courseArea.service;
      if (courseService is MockCourseService) courseService.session = next;
      _courseRevision++;
    });
  }

  @override
  void dispose() {
    _studentArea.dispose();
    super.dispose();
  }

  bool _leaving = false;

  Future<void> _leave() async {
    if (_leaving) return;
    setState(() => _leaving = true);
    try {
      await widget.service.signOut();
      if (mounted) replaceStack(context, Routes.login);
    } catch (_) {
      if (!mounted) return;
      setState(() => _leaving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(copy(context, 'Try again.', 'حاول مرة أخرى.'))),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    String t(String en, String ar) => copy(context, en, ar);
    final labels = [
      t('Home', 'الرئيسية'), t('Courses', 'الكورسات'),
      t('Learning', 'التعلّم'), t('Profile', 'الملف الشخصي'),
    ];
    final icons = [Icons.home_outlined, Icons.school_outlined, Icons.play_lesson_outlined, Icons.person_outline];
    return Scaffold(
      appBar: AppBar(title: Text(labels[_tab])),
      body: IndexedStack(
        index: _tab,
        children: [
          for (final page in CoursePage.values)
            CourseTab(
              area: _courseArea,
              page: page,
              openCatalog: () => setState(() => _tab = 1),
              revision: _courseRevision,
            ),
          ProfileCenter(area: _studentArea),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (index) => setState(() => _tab = index),
        destinations: [
          for (var i = 0; i < labels.length; i++)
            NavigationDestination(icon: Icon(icons[i]), label: labels[i]),
        ],
      ),
    );
  }
}

