import 'dart:collection' show IterableExtensions;

import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:image_picker/image_picker.dart';

import 'account.dart';
import 'appearance.dart';
import 'course_service.dart';
import 'course_ui.dart';
import 'student_services.dart';

typedef SessionChange = void Function({String? name, SubscriptionStatus? status});

class StudentArea extends ChangeNotifier {
  StudentArea({
    required this.session, required this.account, required this.courses,
    required this.subscriptions, required this.study, required this.onSession,
    required this.signOut,
  }) : profile = StudentProfile(session.name);
  AccountSession session;
  final AccountService account;
  final CourseArea courses;
  final SubscriptionService subscriptions;
  final StudyService study;
  final SessionChange onSession;
  final VoidCallback signOut;
  StudentProfile profile;
  Uint8List? avatar;
  bool emailVerified = false;
  bool phoneVerified = false;
  bool googleLinked = false;
  bool get canEdit => account is AccountEditor && !session.isGuest;
  bool get demo => subscriptions is MockSubscriptionService && canEdit;

  void changed() => notifyListeners();

  void setStatus(SubscriptionStatus status) {
    if (session.subscription != status) onSession(status: status);
    changed();
  }

  void setProfile(StudentProfile value) {
    onSession(name: value.name);
    if (profile.email != value.email) emailVerified = false;
    if (profile.phone != value.phone) phoneVerified = false;
    profile = value;
    changed();
  }

  void demoStatus(SubscriptionStatus status) {
    if (!demo) return;
    (subscriptions as MockSubscriptionService).resetDemo();
    setStatus(status);
  }

  Future<void> open(BuildContext context, Widget page) async {
    await Navigator.of(context).push<void>(MaterialPageRoute<void>(builder: (_) => page));
  }

  Future<void> offers(BuildContext context) => open(context, SubscriptionScreen(area: this));

  Future<void> download(BuildContext context, Course course, Lesson lesson) async {
    final gate = courseGate(session, course);
    if (gate != null) {
      await courses.locked(context, gate);
      return;
    }
    if (study.downloads.any((item) => item.course.id == course.id && item.lesson.id == lesson.id)) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(tx(context, 'Already downloaded', 'تم التنزيل بالفعل'))));
      return;
    }
    final quality = await showModalBottomSheet<String>(context: context, showDragHandle: true,
      builder: (sheet) => SafeArea(child: Column(mainAxisSize: MainAxisSize.min, children: [
        ListTile(title: Text(tx(sheet, 'Choose download quality', 'اختر جودة التنزيل'))),
        for (final value in ['360p', '480p', '720p'])
          ListTile(title: Text(value), onTap: () => Navigator.pop(sheet, value)),
      ])),
    );
    if (quality == null || !context.mounted) return;
    study.download(course, lesson, quality);
    changed();
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(tx(context, 'Downloaded video', 'تم تنزيل الفيديو'))));
  }
}

String subscriptionLabel(BuildContext context, SubscriptionStatus status) => switch (status) {
  SubscriptionStatus.none => tx(context, 'No subscriptions yet', 'لا توجد اشتراكات بعد'),
  SubscriptionStatus.pending => tx(context, 'Pending payment', 'الدفع قيد الانتظار'),
  SubscriptionStatus.active => tx(context, 'Your subscription is now active.', 'اشتراكك مفعّل الآن.'),
  SubscriptionStatus.expired => tx(context, 'Subscription expired', 'انتهى الاشتراك'),
};

class ProfileCenter extends StatelessWidget {
  const ProfileCenter({super.key, required this.area});
  final StudentArea area;

  Future<void> _signOut(BuildContext context) async {
    final yes = await showDialog<bool>(context: context, builder: (dialog) => AlertDialog(
      title: Text(tx(dialog, 'Sign out?', 'تسجيل الخروج؟')),
      actions: [
        TextButton(onPressed: () => Navigator.pop(dialog), child: Text(tx(dialog, 'Cancel', 'إلغاء'))),
        FilledButton(onPressed: () => Navigator.pop(dialog, true), child: Text(tx(dialog, 'SIGN OUT', 'تسجيل الخروج'))),
      ],
    ));
    if (yes == true && context.mounted) area.signOut();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: area,
    builder: (context, _) {
      String t(String en, String ar) => tx(context, en, ar);
      final appearance = AppearanceScope.maybeOf(context);
      Widget row(IconData icon, String label, VoidCallback action, [String? subtitle]) =>
        ListTile(leading: Icon(icon), title: Text(label),
          subtitle: subtitle == null ? null : Text(subtitle),
          trailing: const Icon(Icons.chevron_right), onTap: action);
      return ListView(padding: const EdgeInsets.all(16), children: [
        ListTile(
          leading: CircleAvatar(
            backgroundImage: area.avatar == null ? null : MemoryImage(area.avatar!),
            child: area.avatar == null ? const Icon(Icons.person_outline) : null,
          ),
          title: Text(area.session.isGuest ? t('Guest', 'ضيف') : area.profile.name),
          subtitle: Text(area.session.isGuest ? t('Sign in to view your profile', 'سجّل الدخول لعرض ملفك الشخصي')
            : t('Manage your details, password, and linked accounts.', 'أدر بياناتك وكلمة المرور والحسابات المرتبطة.')),
        ),
        if (area.session.isGuest)
          FilledButton(onPressed: area.signOut, child: Text(t('Sign In / Sign Up', 'تسجيل الدخول أو إنشاء حساب')))
        else ...[
          row(Icons.manage_accounts_outlined, t('Edit Profile', 'تعديل الملف الشخصي'), () => area.open(context, EditProfile(area: area))),
          row(Icons.card_membership, t('Subscriptions', 'الاشتراكات'), () => area.offers(context), subscriptionLabel(context, area.session.subscription)),
          row(Icons.calendar_today_outlined, t('Study plan', 'خطة الدراسة'), () => area.open(context, StudyPlanScreen(area: area))),
          row(Icons.notifications_outlined, t('Study notifications', 'تنبيهات الدراسة'), () => area.open(context, StudyRemindersScreen(area: area))),
          row(Icons.download_outlined, t('Downloads', 'التنزيلات'), () => area.open(context, DownloadsScreen(area: area))),
        ],
        const Divider(),
        if (appearance != null)
          ListTile(
            leading: const Icon(Icons.brightness_6_outlined),
            title: Text(t('Appearance', 'المظهر')),
            trailing: DropdownButton<ThemeMode>(
              value: appearance.mode,
              items: [
                DropdownMenuItem(value: ThemeMode.system, child: Text(t('System', 'النظام'))),
                DropdownMenuItem(value: ThemeMode.light, child: Text(t('Light', 'فاتح'))),
                DropdownMenuItem(value: ThemeMode.dark, child: Text(t('Dark', 'داكن'))),
              ],
              onChanged: (mode) { if (mode != null) appearance.select(mode); },
            ),
          ),
        Text(t('Legal & About', 'عن التطبيق والمعلومات القانونية')),
        for (final (icon, title, body) in [
          (Icons.info_outline, t('About Us', 'عن التطبيق'), t('Onskore is a study platform for clinical courses and exam preparation.', 'أونسكور منصة للدورات السريرية والتحضير للامتحانات.')),
          (Icons.description_outlined, t('Terms & Conditions', 'الشروط والأحكام'), t('Demo content. Production terms can be supplied through the new content service.', 'محتوى تجريبي. يمكن توفير الشروط النهائية عبر خدمة المحتوى الجديدة.')),
          (Icons.privacy_tip_outlined, t('Privacy Policy', 'سياسة الخصوصية'), t('The demo stores the current session and practice data in memory.', 'تحفظ النسخة التجريبية بيانات التدريب والجلسة في الذاكرة.')),
          (Icons.help_outline, t('Support', 'الدعم'), t('For app or course questions, open the support information in the internal browser.', 'للاستفسارات عن التطبيق أو الكورسات، افتح معلومات الدعم في المتصفح الداخلي.')),
        ]) row(icon, title, () => area.open(context, ContentPage(title: title, body: body))),
        if (!area.session.isGuest)
          OutlinedButton(onPressed: () => _signOut(context), child: Text(t('SIGN OUT', 'تسجيل الخروج'))),
      ]);
    },
  );
}

class EditProfile extends StatefulWidget {
  const EditProfile({super.key, required this.area});
  final StudentArea area;
  @override
  State<EditProfile> createState() => _EditProfileState();
}

class _EditProfileState extends State<EditProfile> {
  final _form = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.area.profile.name);
  late final _email = TextEditingController(text: widget.area.profile.email);
  late final _phone = TextEditingController(text: widget.area.profile.phone);
  final _current = TextEditingController();
  final _new = TextEditingController();
  final _repeat = TextEditingController();
  bool _password = false;
  bool _visible = false;
  bool _busy = false;
  String t(String en, String ar) => tx(context, en, ar);

  @override
  void dispose() {
    for (final field in [_name, _email, _phone, _current, _new, _repeat]) {
      field.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    if (_busy || !widget.area.canEdit || !(_form.currentState?.validate() ?? false)) return;
    setState(() => _busy = true);
    try {
      if (_password) {
        await (widget.area.account as AccountEditor).changePassword(_current.text, _new.text);
      }
      if (!mounted) return;
      widget.area.setProfile(StudentProfile(_name.text.trim(), email: _email.text.trim(), phone: _phone.text.trim()));
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(
        _password ? t('Password changed successfully', 'تم تغيير كلمة المرور') : t('Profile updated successfully!', 'تم تحديث الملف الشخصي!'),
      )));
      Navigator.pop(context);
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(
        _password ? t('Failed to change password', 'تعذّر تغيير كلمة المرور') : t('Failed to update profile', 'تعذّر تحديث الملف الشخصي'),
      )));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _avatar() async {
    try {
      final image = await ImagePicker().pickImage(source: ImageSource.gallery,
        maxWidth: 512, maxHeight: 512, imageQuality: 85);
      if (image == null || !mounted) return;
      final data = await image.readAsBytes();
      if (!mounted) return;
      widget.area.avatar = data;
      widget.area.changed();
      setState(() {});
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(
        t('Avatar updated successfully!', 'تم تحديث الصورة الشخصية!'),
      )));
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(
        t('Could not update avatar', 'تعذّر تحديث الصورة الشخصية'),
      )));
    }
  }

  Future<void> _verify({required bool email}) async {
    final area = widget.area;
    final target = email ? area.profile.email : area.profile.phone;
    if (target.isEmpty) return;
    String code = '';
    bool invalid = false;
    final confirmed = await showDialog<bool>(context: context, builder: (dialog) =>
      StatefulBuilder(builder: (context, refresh) => AlertDialog(
        title: Text(email ? t('Verify email', 'تحقّق من البريد الإلكتروني') : t('Verify phone', 'تحقّق من الهاتف')),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          Text(target),
          Text(t('Demo verification code: 123456', 'رمز التحقّق التجريبي: 123456')),
          TextField(keyboardType: TextInputType.number, onChanged: (input) => code = input,
            decoration: InputDecoration(errorText: invalid ? t('Invalid code', 'الرمز غير صحيح') : null)),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialog), child: Text(t('Cancel', 'إلغاء'))),
          FilledButton(onPressed: () {
            if (code.trim() == MockAccountService.resetCode) {
              Navigator.pop(dialog, true);
            } else {
              refresh(() => invalid = true);
            }
          }, child: Text(t('Verify', 'تحقّق'))),
        ],
      )),
    );
    if (!mounted || confirmed != true) return;
    setState(() {
      if (email) {
        area.emailVerified = true;
      } else {
        area.phoneVerified = true;
      }
    });
    area.changed();
  }

  Widget _field(TextEditingController controller, String label, {
    String? Function(String?)? validate, bool secret = false, TextInputType? keyboard,
  }) => Padding(padding: const EdgeInsets.only(bottom: 14), child: TextFormField(
    controller: controller, enabled: !_busy, obscureText: secret && !_visible,
    keyboardType: keyboard, validator: validate, decoration: InputDecoration(labelText: label),
  ));

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(t('Edit Profile', 'تعديل الملف الشخصي'))),
    body: Form(key: _form, child: ListView(padding: const EdgeInsets.all(20), children: [
      Center(child: CircleAvatar(
        radius: 32,
        backgroundImage: widget.area.avatar == null ? null : MemoryImage(widget.area.avatar!),
        child: widget.area.avatar == null ? const Icon(Icons.person_outline) : null,
      )),
      TextButton(onPressed: _busy || !widget.area.canEdit ? null : _avatar,
        child: Text(t('Change avatar', 'غيّر الصورة الشخصية'))),
      _field(_name, t('Full name', 'الاسم بالكامل'), validate: (value) =>
        (value ?? '').trim().isEmpty ? t('Enter your full name.', 'أدخل الاسم بالكامل.') : null),
      _field(_email, t('Email address', 'البريد الإلكتروني'), keyboard: TextInputType.emailAddress,
        validate: (value) {
          final email = (value ?? '').trim();
          return email.isNotEmpty && !RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(email)
            ? t('Enter a valid email address.', 'أدخل بريدًا صحيحًا.') : null;
        }),
      _field(_phone, t('Phone (with country code)', 'الهاتف مع رمز الدولة'), keyboard: TextInputType.phone,
        validate: (value) {
          final phone = (value ?? '').trim().replaceAll(RegExp(r'[ ()-]'), '');
          return phone.isNotEmpty && !RegExp(r'^\+?[0-9]{7,15}$').hasMatch(phone)
            ? t('Enter a valid phone number.', 'أدخل رقم هاتف صحيحًا.') : null;
        }),
      if (widget.area.profile.email.isNotEmpty)
        ListTile(
          title: Text(widget.area.emailVerified ? t('Email verified.', 'البريد موثّق.') : t('Verify email', 'تحقّق من البريد الإلكتروني')),
          onTap: _busy || widget.area.emailVerified ? null : () => _verify(email: true),
        ),
      if (widget.area.profile.phone.isNotEmpty)
        ListTile(
          title: Text(widget.area.phoneVerified ? t('Phone linked.', 'الهاتف مرتبط.') : t('Verify phone', 'تحقّق من الهاتف')),
          onTap: _busy || widget.area.phoneVerified ? null : () => _verify(email: false),
        ),
      SwitchListTile(
        title: Text(t('Linked Google account · Demo', 'ربط حساب Google · تجريبي')),
        value: widget.area.googleLinked,
        onChanged: _busy || !widget.area.canEdit ? null : (value) {
          setState(() => widget.area.googleLinked = value);
          widget.area.changed();
        },
      ),
      SwitchListTile(title: Text(t('Change Password', 'تغيير كلمة المرور')), value: _password,
        onChanged: _busy ? null : (value) => setState(() => _password = value)),
      if (_password) ...[
        _field(_current, t('Current Password', 'كلمة المرور الحالية'), secret: true,
          validate: (value) => (value ?? '').isEmpty ? t('Enter your current password.', 'أدخل كلمة المرور الحالية.') : null),
        _field(_new, t('New Password', 'كلمة المرور الجديدة'), secret: true,
          validate: (value) => (value ?? '').length < 8 ? t('Password must be at least 8 characters.', 'كلمة المرور 8 أحرف على الأقل.') : null),
        _field(_repeat, t('Repeat new password', 'كرّر كلمة المرور الجديدة'), secret: true,
          validate: (value) => value == _new.text ? null : t('Passwords do not match.', 'كلمتا المرور غير متطابقتين.')),
        TextButton(onPressed: () => setState(() => _visible = !_visible),
          child: Text(_visible ? t('Hide password', 'إخفاء كلمة المرور') : t('Show password', 'إظهار كلمة المرور'))),
      ],
      FilledButton(onPressed: _busy || !widget.area.canEdit ? null : _save,
        child: Text(t('Save changes', 'احفظ التعديلات'))),
    ])),
  );
}

class ContentPage extends StatelessWidget {
  const ContentPage({super.key, required this.title, required this.body});
  final String title, body;
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(title)),
    body: ListView(padding: const EdgeInsets.all(20), children: [
      Text(body),
      const SizedBox(height: 20),
      OutlinedButton.icon(
        onPressed: () => Navigator.push<void>(context, MaterialPageRoute<void>(
          builder: (_) => Scaffold(appBar: AppBar(title: Text(title)),
            body: LocalBrowser(title: title, body: body)),
        )),
        icon: const Icon(Icons.open_in_browser),
        label: Text(tx(context, 'Open in browser', 'افتح في المتصفح')),
      ),
    ]),
  );
}

class LocalBrowser extends StatefulWidget {
  const LocalBrowser({super.key, required this.title, required this.body});
  final String title, body;
  @override
  State<LocalBrowser> createState() => _LocalBrowserState();
}

class _LocalBrowserState extends State<LocalBrowser> {
  WebViewController? _controller;
  bool _failed = false;
  bool _ready = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant LocalBrowser oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.title != widget.title || oldWidget.body != widget.body) _load();
  }

  Future<void> _load() async {
    if (kIsWeb || (defaultTargetPlatform != TargetPlatform.android &&
        defaultTargetPlatform != TargetPlatform.iOS)) return;
    try {
      final controller = _controller ??= WebViewController();
      await controller.setJavaScriptMode(JavaScriptMode.disabled);
      await controller.setNavigationDelegate(NavigationDelegate(onNavigationRequest: (request) {
        final uri = Uri.tryParse(request.url);
        return uri?.scheme == 'about' || uri?.scheme == 'data'
          ? NavigationDecision.navigate : NavigationDecision.prevent;
      }));
      final title = const HtmlEscape().convert(widget.title);
      final body = const HtmlEscape().convert(widget.body).replaceAll('\n', '<br>');
      await controller.loadHtmlString(
        '<!doctype html><meta charset="utf-8"><meta name="viewport" content="width=device-width">'
        '<meta name="color-scheme" content="light dark"><style>body{font:16px system-ui;padding:18px;line-height:1.55}</style>'
        '<main dir="auto"><h2>' + title + '</h2><p>' + body + '</p></main>',
      );
      if (mounted) setState(() { _ready = true; _failed = false; });
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  @override
  Widget build(BuildContext context) => _ready && !_failed
    ? WebViewWidget(controller: _controller!)
    : ListView(padding: const EdgeInsets.all(20), children: [
        Text(widget.title, style: Theme.of(context).textTheme.titleLarge),
        Text(widget.body),
        if (_failed) TextButton(onPressed: _load, child: Text(tx(context, 'Retry', 'حاول مجددًا'))),
      ]);
}


class SubscriptionScreen extends StatelessWidget {
  const SubscriptionScreen({super.key, required this.area});
  final StudentArea area;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: area,
    builder: (context, _) {
      String t(String en, String ar) => tx(context, en, ar);
      final expiry = area.subscriptions.expiry;
      final order = area.subscriptions.payment;
      final pending = order?.state == PaymentState.pending ? order : null;
      final status = area.session.subscription;
      return Scaffold(
        appBar: AppBar(title: Text(t('Subscriptions', 'الاشتراكات'))),
        body: ListView(padding: const EdgeInsets.all(16), children: [
          Card(child: ListTile(
            leading: Icon(status == SubscriptionStatus.active ? Icons.verified_outlined : Icons.card_membership),
            title: Text(subscriptionLabel(context, status)),
            subtitle: expiry == null ? null : Text(t('Ends on ', 'ينتهي في ') +
              MaterialLocalizations.of(context).formatMediumDate(expiry)),
          )),
          if (pending != null)
            FilledButton(
              onPressed: () => area.open(context, CheckoutScreen(area: area, offer: pending.offer)),
              child: Text(t('Continue payment', 'تابع الدفع')),
            ),
          Text(t('Available plans', 'الباقات المتاحة'), style: Theme.of(context).textTheme.titleLarge),
          for (final offer in area.subscriptions.offers)
            Card(child: ListTile(
              title: Text(offer.months == 1 ? t('Monthly', 'شهري') : t('Three months', 'ثلاثة أشهر')),
              subtitle: Text(offer.price.toString() + t(' EGP · Demo', ' جنيه · تجريبي')),
              trailing: FilledButton.tonal(
                onPressed: pending == null
                  ? () => area.open(context, CheckoutScreen(area: area, offer: offer)) : null,
                child: Text(status == SubscriptionStatus.active || status == SubscriptionStatus.expired
                  ? t('Extend Subscription', 'جدّد الاشتراك') : t('Choose', 'اختر')),
              ),
            )),
          if (area.demo) ...[
            const SizedBox(height: 20),
            ExpansionTile(
              key: const PageStorageKey('subscription-demo-controls'),
              initiallyExpanded: false,
              title: Text(t('Demo controls', 'أدوات الاختبار')),
              children: [
                ListTile(subtitle: Text(t('Switch subscription status', 'بدّل حالة الاشتراك'))),
                Wrap(spacing: 8, children: [
                  for (final (value, label) in [
                    (SubscriptionStatus.none, t('None', 'غير مشترك')),
                    (SubscriptionStatus.pending, t('Pending', 'دفع معلّق')),
                    (SubscriptionStatus.active, t('Active', 'مفعّل')),
                    (SubscriptionStatus.expired, t('Expired', 'منتهي')),
                  ]) ChoiceChip(selected: status == value, label: Text(label),
                    onSelected: (selected) { if (selected) area.demoStatus(value); }),
                ]),
                const SizedBox(height: 12),
              ],
            ),
          ],
        ]),
      );
    },
  );
}

class CheckoutScreen extends StatefulWidget {
  const CheckoutScreen({super.key, required this.area, required this.offer});
  final StudentArea area;
  final PlanOffer offer;
  @override
  State<CheckoutScreen> createState() => _CheckoutState();
}

class _CheckoutState extends State<CheckoutScreen> {
  late DemoPayment _order = widget.area.subscriptions.start(widget.offer, widget.area.session.subscription);
  String t(String en, String ar) => tx(context, en, ar);

  Future<void> _fawry() async {
    final area = widget.area;
    await area.open(context, FawryScreen(area: area, order: _order));
    if (!mounted) return;
    setState(() => _order = area.subscriptions.payment ?? _order);
  }

  @override
  Widget build(BuildContext context) {
    final order = _order;
    final notice = switch (order.state) {
      PaymentState.created => t('Payment Required', 'الدفع مطلوب'),
      PaymentState.pending => t('Waiting for payment confirmation...', 'في انتظار تأكيد الدفع…'),
      PaymentState.confirmed => t('Payment successful', 'تم الدفع بنجاح'),
      PaymentState.cancelled => t('Payment was not completed or was cancelled.', 'لم يكتمل الدفع أو تم إلغاؤه.'),
    };
    return Scaffold(
      appBar: AppBar(title: Text(t('Checkout', 'إتمام الشراء'))),
      body: ListView(padding: const EdgeInsets.all(20), children: [
        ListTile(title: Text(order.offer.title), subtitle: Text(order.offer.price.toString() + t(' EGP', ' جنيه'))),
        Text(notice),
        const SizedBox(height: 16),
        if (order.state == PaymentState.created || order.state == PaymentState.pending)
          FilledButton(onPressed: _fawry, child: Text(t('Complete payment · Fawry demo', 'إتمام الدفع · محاكاة فوري'))),
        if (order.state == PaymentState.confirmed || order.state == PaymentState.cancelled)
          OutlinedButton(onPressed: () => Navigator.pop(context), child: Text(t('Back to subscriptions', 'العودة للاشتراكات'))),
      ]),
    );
  }
}

class FawryScreen extends StatefulWidget {
  const FawryScreen({super.key, required this.area, required this.order});
  final StudentArea area;
  final DemoPayment order;
  @override
  State<FawryScreen> createState() => _FawryState();
}

class _FawryState extends State<FawryScreen> {
  late DemoPayment _order = widget.order;
  bool _checked = false;
  String t(String en, String ar) => tx(context, en, ar);

  void _issue() {
    final area = widget.area;
    setState(() => _order = area.subscriptions.issueReference());
    if (area.session.subscription != SubscriptionStatus.active) area.setStatus(SubscriptionStatus.pending);
  }

  void _complete({required bool confirmed}) {
    final area = widget.area;
    final status = confirmed ? area.subscriptions.confirm() : area.subscriptions.cancel();
    setState(() => _order = area.subscriptions.payment!);
    area.setStatus(status);
  }

  @override
  Widget build(BuildContext context) {
    final state = _order.state;
    final headline = switch (state) {
      PaymentState.created => t('Request a payment reference', 'اطلب الرقم المرجعي للدفع'),
      PaymentState.pending => t('Waiting for payment confirmation...', 'في انتظار تأكيد الدفع…'),
      PaymentState.confirmed => t('Payment successful', 'تم الدفع بنجاح'),
      PaymentState.cancelled => t('Payment was not completed or was cancelled.', 'لم يكتمل الدفع أو تم إلغاؤه.'),
    };
    final body = headline + (state == PaymentState.pending || state == PaymentState.confirmed
      ? '\n' + t('Reference: ', 'الرقم المرجعي: ') + _order.reference : '') +
      '\n' + t('Simulation only. No payment is collected.', 'محاكاة فقط. لا يتم تحصيل أي أموال.');
    return Scaffold(
      appBar: AppBar(title: Text(t('Fawry · Demo', 'فوري · محاكاة'))),
      body: Column(children: [
        Expanded(child: LocalBrowser(title: t('Fawry payment', 'الدفع عبر فوري'), body: body)),
        SafeArea(top: false, child: Padding(padding: const EdgeInsets.all(16), child: Column(
          mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            if (state == PaymentState.created)
              FilledButton(onPressed: _issue, child: Text(t('Generate reference', 'أنشئ الرقم المرجعي'))),
            if (state == PaymentState.pending) ...[
              SelectableText(_order.reference, textAlign: TextAlign.center),
              TextButton.icon(onPressed: () async {
                await Clipboard.setData(ClipboardData(text: _order.reference));
                if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                  content: Text(t('Reference copied', 'تم نسخ الرقم المرجعي')),
                ));
              }, icon: const Icon(Icons.copy), label: Text(t('Copy reference', 'انسخ الرقم المرجعي'))),
              OutlinedButton(onPressed: () => setState(() => _checked = true),
                child: Text(t('Check payment status', 'تحقق من حالة الدفع'))),
              if (_checked) Text(t('Pending payment', 'الدفع قيد الانتظار'), textAlign: TextAlign.center),
              FilledButton(onPressed: () => _complete(confirmed: true),
                child: Text(t('Simulate payment confirmation', 'حاكِ تأكيد الدفع'))),
            ],
            if (state == PaymentState.created || state == PaymentState.pending)
              TextButton(onPressed: () => _complete(confirmed: false), child: Text(t('Cancel payment', 'ألغِ الدفع')))
            else FilledButton(onPressed: () => Navigator.pop(context), child: Text(t('Done', 'تم'))),
          ],
        ))),
      ]),
    );
  }
}

class StudyPlanScreen extends StatefulWidget {
  const StudyPlanScreen({super.key, required this.area});
  final StudentArea area;
  @override
  State<StudyPlanScreen> createState() => _StudyPlanState();
}

class _StudyPlanState extends State<StudyPlanScreen> {
  late Future<List<Course>> _catalog = widget.area.courses.service.catalog();
  Future<CourseProgress>? _progress;
  Course? _selected;
  String t(String en, String ar) => tx(context, en, ar);

  Future<void> _advance(Course course) async {
    final go = await showDialog<bool>(context: context, builder: (dialog) => AlertDialog(
      title: Text(t('Start next week', 'ابدأ الأسبوع التالي')),
      content: Text(t('Start the next week early. All scheduled dates stay the same.', 'ابدأ الأسبوع التالي مبكرًا. التواريخ المجدولة كما هي.')),
      actions: [
        TextButton(onPressed: () => Navigator.pop(dialog), child: Text(t('Cancel', 'إلغاء'))),
        FilledButton(onPressed: () => Navigator.pop(dialog, true), child: Text(t('Continue', 'متابعة'))),
      ],
    ));
    if (go == true && mounted) {
      widget.area.study.advance(course.id);
      widget.area.changed();
    }
  }

  @override
  Widget build(BuildContext context) {
    final area = widget.area;
    return Scaffold(
      appBar: AppBar(title: Text(t('Study plan', 'خطة الدراسة')), actions: [
        IconButton(tooltip: t('Study notifications', 'تنبيهات الدراسة'), icon: const Icon(Icons.notifications_outlined),
          onPressed: () => area.open(context, StudyRemindersScreen(area: area))),
      ]),
      body: FutureBuilder<List<Course>>(future: _catalog, builder: (context, result) {
        if (result.hasError) return Center(child: TextButton(
          onPressed: () => setState(() => _catalog = area.courses.service.catalog()), child: Text(t('Retry', 'حاول مجددًا'))));
        if (!result.hasData) return const Center(child: CircularProgressIndicator());
        final courses = result.data!;
        final course = _selected ?? courses.firstOrNull;
        if (course == null) return Center(child: Text(t('No courses available.', 'لا توجد كورسات متاحة.')));
        _progress ??= area.courses.service.progress(course);
        return ListenableBuilder(listenable: area, builder: (context, _) => FutureBuilder<CourseProgress>(
          future: _progress,
          builder: (context, progressData) {
            final value = progressData.data ?? const CourseProgress();
            final completed = course.lessons.where((lesson) => value.completed.contains(lesson.id)).length;
            final total = course.lessons.length;
            final count = area.study.unlockedWeeks(course.id);
            final gate = courseGate(area.session, course);
            return ListView(padding: const EdgeInsets.all(16), children: [
              DropdownButton<Course>(isExpanded: true, value: course,
                items: [
                  for (final item in courses) DropdownMenuItem(value: item, child: Text(item.title)),
                ], onChanged: (item) => setState(() {
                  if (item != null) {
                    _selected = item;
                    _progress = area.courses.service.progress(item);
                  }
                })),
              if (gate != null) Card(child: ListTile(
                leading: const Icon(Icons.lock_outline),
                title: Text(gate == AccessAction.renew
                  ? t('Renew your course subscription to continue your study plan.', 'جدّد الاشتراك لمتابعة خطة الدراسة.')
                  : subscriptionLabel(context, area.session.subscription)),
                onTap: () => area.courses.locked(context, gate),
              )),
              Text(t('Overall study plan progress', 'التقدّم الإجمالي لخطة الدراسة')),
              LinearProgressIndicator(value: total == 0 ? 0.0 : completed / total),
              Text(completed.toString() + ' / ' + total.toString()),
              if (progressData.hasError) TextButton(
                onPressed: () => setState(() => _progress = area.courses.service.progress(course)),
                child: Text(t('Failed to load progress', 'تعذّر تحميل التقدّم'))),
              if (total > 0 && completed == total)
                Text(t('You completed your study plan!', 'أكملت خطة الدراسة!')),
              for (final (index, module) in course.modules.indexed)
                Card(child: ExpansionTile(
                  key: PageStorageKey((course.id, 'week', index)),
                  leading: Icon(index >= count ? Icons.lock_outline : Icons.calendar_today_outlined),
                  title: Text(t('Week ', 'الأسبوع ') + (index + 1).toString() + ' · ' + module.title),
                  subtitle: Text(MaterialLocalizations.of(context).formatMediumDate(area.study.scheduledWeek(course.id, index)) +
                    ' · ' + t('Week progress', 'تقدّم الأسبوع') + ': ' +
                    module.lessons.where((lesson) => value.completed.contains(lesson.id)).length.toString() +
                    '/' + module.lessons.length.toString()),
                  children: [
                    if (index >= count)
                      ListTile(title: Text(t('This week is locked', 'هذا الأسبوع مقفول')))
                    else for (final lesson in module.lessons)
                      ListTile(
                        leading: Icon(value.completed.contains(lesson.id) ? Icons.check_circle_outline : Icons.play_circle_outline),
                        title: Text(lesson.title),
                        onTap: () async {
                          final blocked = courseGate(area.session, course, lesson: lesson);
                          if (blocked != null) {
                            await area.courses.locked(context, blocked);
                          } else {
                            await area.courses.player(context, course, lesson);
                            if (mounted) setState(() => _progress = area.courses.service.progress(course));
                          }
                        }),
                  ],
                )),
              if (gate == null && count < course.modules.length)
                OutlinedButton(onPressed: () => _advance(course), child: Text(t('Start next week', 'ابدأ الأسبوع التالي'))),
            ]);
          }));
      }),
    );
  }
}

class StudyRemindersScreen extends StatelessWidget {
  const StudyRemindersScreen({super.key, required this.area});
  final StudentArea area;

  @override
  Widget build(BuildContext context) => ListenableBuilder(listenable: area, builder: (context, _) {
    String t(String en, String ar) => tx(context, en, ar);
    final study = area.study;
    final minutes = study.reminderMinutes;
    final time = TimeOfDay(hour: minutes ~/ 60, minute: minutes % 60);
    return Scaffold(
      appBar: AppBar(title: Text(t('Study notifications', 'تنبيهات الدراسة')), actions: [
        IconButton(tooltip: t('Mark all as read', 'علّم الكل كمقروء'), icon: const Icon(Icons.done_all),
          onPressed: study.notices.any((notice) => !notice.read) ? () {
            study.markAllRead();
            area.changed();
          } : null),
      ]),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        SwitchListTile(title: Text(t('Enable study reminders', 'فعّل تذكيرات الدراسة')),
          value: study.reminders, onChanged: (enabled) { study.setReminders(enabled, minutes); area.changed(); }),
        if (study.reminders)
          ListTile(
            leading: const Icon(Icons.schedule),
            title: Text(t('Reminder time', 'وقت التذكير')),
            subtitle: Text(time.format(context)),
            onTap: () async {
              final picked = await showTimePicker(context: context, initialTime: time);
              if (picked == null || !context.mounted) return;
              study.setReminders(study.reminders, picked.hour * 60 + picked.minute);
              area.changed();
            },
          ),
        const Divider(),
        Text(t('Study updates', 'تحديثات الدراسة')),
        if (study.notices.isEmpty) Text(t('Your study updates will appear here.', 'ستظهر تحديثات دراستك هنا.')),
        for (final notice in study.notices)
          ListTile(
            leading: Icon(notice.read ? Icons.notifications_none : Icons.notifications_active_outlined),
            title: Text(notice.title == 'Study reminders enabled.'
              ? t(notice.title, 'تم تفعيل تذكيرات الدراسة.')
              : t(notice.title, 'هناك تحديث في خطتك الدراسية.')),
            onTap: () {
              study.markRead(notice.id);
              area.changed();
              area.open(context, StudyPlanScreen(area: area));
            },
          ),
      ]),
    );
  });
}

class DownloadsScreen extends StatelessWidget {
  const DownloadsScreen({super.key, required this.area});
  final StudentArea area;

  Future<void> _delete(BuildContext context, List<DownloadedLesson> items) async {
    final accepted = await showDialog<bool>(context: context, builder: (dialog) => AlertDialog(
      title: Text(tx(dialog, 'Delete Download', 'حذف التنزيل')),
      content: Text(items.length == 1
        ? tx(dialog, 'Are you sure you want to delete this downloaded video?', 'هل تريد حذف هذا الفيديو المحمّل؟')
        : tx(dialog, 'Delete all downloaded videos in this course?', 'هل تريد حذف كل تنزيلات هذا الكورس؟')),
      actions: [
        TextButton(onPressed: () => Navigator.pop(dialog), child: Text(tx(dialog, 'Cancel', 'إلغاء'))),
        FilledButton(onPressed: () => Navigator.pop(dialog, true), child: Text(tx(dialog, 'Delete', 'احذف'))),
      ],
    ));
    if (accepted != true || !context.mounted) return;
    for (final item in items) {
      area.study.removeDownload(item.course, item.lesson);
    }
    area.changed();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(listenable: area, builder: (context, _) {
    final grouped = <String, List<DownloadedLesson>>{};
    for (final item in area.study.downloads) {
      grouped.putIfAbsent(item.course.id, () => []).add(item);
    }
    return Scaffold(
      appBar: AppBar(title: Text(tx(context, 'Downloads', 'التنزيلات'))),
      body: grouped.isEmpty
        ? Center(child: Text(tx(context, 'No Downloads Yet', 'لا توجد تنزيلات بعد')))
        : ListView(padding: const EdgeInsets.all(16), children: [
          for (final group in grouped.values)
            ExpansionTile(
              key: PageStorageKey(group.first.course.id),
              initiallyExpanded: true,
              title: Text(group.first.course.title),
              subtitle: Text(group.length.toString() + tx(context, ' downloaded', ' تنزيل')),
              children: [
                for (final item in group)
                  ListTile(
                    leading: const Icon(Icons.play_circle_outline),
                    title: Text(item.lesson.title), subtitle: Text(item.quality),
                    onTap: () {
                      final gate = courseGate(area.session, item.course);
                      if (gate == null) {
                        area.courses.player(context, item.course, item.lesson);
                      } else {
                        area.courses.locked(context, gate);
                      }
                    },
                    trailing: IconButton(tooltip: tx(context, 'Delete download', 'احذف التنزيل'),
                      icon: const Icon(Icons.delete_outline), onPressed: () => _delete(context, [item])),
                  ),
                if (group.length > 1)
                  TextButton(onPressed: () => _delete(context, group),
                    child: Text(tx(context, 'Delete course downloads', 'احذف تنزيلات الكورس'))),
              ],
            ),
        ]),
    );
  });
}

