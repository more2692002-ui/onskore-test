
import 'account.dart';
import 'course_service.dart';

class PlanOffer {
  const PlanOffer(this.id, this.title, this.months, this.price);
  final String id, title;
  final int months, price;
}

enum PaymentState { created, pending, confirmed, cancelled }

class DemoPayment {
  const DemoPayment(this.offer, this.reference, this.state);
  final PlanOffer offer;
  final String reference;
  final PaymentState state;
  DemoPayment to(PaymentState next) => DemoPayment(offer, reference, next);
}

abstract interface class SubscriptionService {
  List<PlanOffer> get offers;
  DemoPayment? get payment;
  DateTime? get expiry;
  DemoPayment start(PlanOffer offer, SubscriptionStatus previous);
  DemoPayment issueReference();
  SubscriptionStatus confirm();
  SubscriptionStatus cancel();
}

class MockSubscriptionService implements SubscriptionService {
  @override
  final offers = const [
    PlanOffer('monthly', 'Monthly', 1, 250),
    PlanOffer('quarterly', 'Three months', 3, 650),
  ];
  @override
  DemoPayment? get payment => _payment;
  DemoPayment? _payment;
  SubscriptionStatus _previous = SubscriptionStatus.none;
  int _sequence = 0;
  @override
  DateTime? expiry;

  @override
  DemoPayment start(PlanOffer offer, SubscriptionStatus previous) {
    final existing = _payment;
    if (existing != null && existing.state == PaymentState.pending) return existing;
    _previous = previous;
    return _payment = DemoPayment(offer, 'DEMO-' + (++_sequence).toString().padLeft(6, '0'), PaymentState.created);
  }

  @override
  DemoPayment issueReference() {
    final current = _payment;
    if (current == null ||
        (current.state != PaymentState.created && current.state != PaymentState.pending)) {
      throw StateError('No payable order.');
    }
    return _payment = current.to(PaymentState.pending);
  }

  @override
  SubscriptionStatus confirm() {
    final current = _payment;
    if (current == null || current.state != PaymentState.pending) {
      throw StateError('No pending order.');
    }
    final now = DateTime.now();
    final oldExpiry = expiry;
    final start = _previous == SubscriptionStatus.active && oldExpiry != null && oldExpiry.isAfter(now) ? oldExpiry : now;
    final targetMonth = DateTime(start.year, start.month + current.offer.months);
    final lastDay = DateTime(targetMonth.year, targetMonth.month + 1, 0).day;
    expiry = DateTime(targetMonth.year, targetMonth.month, start.day > lastDay ? lastDay : start.day);
    _payment = current.to(PaymentState.confirmed);
    return SubscriptionStatus.active;
  }

  @override
  SubscriptionStatus cancel() {
    final current = _payment;
    if (current == null ||
        (current.state != PaymentState.created && current.state != PaymentState.pending)) {
      throw StateError('No cancellable order.');
    }
    _payment = current.to(PaymentState.cancelled);
    return _previous;
  }

  void resetDemo() {
    _payment = null;
    expiry = null;
  }
}

class StudentProfile {
  const StudentProfile(this.name, {this.email = '', this.phone = ''});
  final String name, email, phone;
}

class StudyNotice {
  const StudyNotice(this.id, this.title, {this.read = false});
  final String id, title;
  final bool read;
}

class DownloadedLesson {
  const DownloadedLesson(this.course, this.lesson, this.quality);
  final Course course;
  final Lesson lesson;
  final String quality;
}

abstract interface class StudyService {
  bool get reminders;
  int get reminderMinutes;
  int unlockedWeeks(String courseId);
  DateTime scheduledWeek(String courseId, int index);
  List<StudyNotice> get notices;
  List<DownloadedLesson> get downloads;
  void setReminders(bool enabled, int minutes);
  void markRead(String id);
  void markAllRead();
  void advance(String courseId);
  void download(Course course, Lesson lesson, String quality);
  void removeDownload(Course course, Lesson lesson);
}

class MockStudyService implements StudyService {
  @override
  bool get reminders => _reminders;
  bool _reminders = false;
  @override
  int get reminderMinutes => _reminderMinutes;
  int _reminderMinutes = 19 * 60;
  @override
  int unlockedWeeks(String courseId) => _unlockedWeeks[courseId] ?? 1;
  final _unlockedWeeks = <String, int>{};
  final _startDates = <String, DateTime>{};

  @override
  DateTime scheduledWeek(String courseId, int index) {
    final start = _startDates.putIfAbsent(courseId, () {
      final now = DateTime.now();
      return DateTime(now.year, now.month, now.day);
    });
    return DateTime(start.year, start.month, start.day + index * 7);
  }

  final _notices = [const StudyNotice('welcome', 'Your study plan has an update.')];
  final _downloads = <(String, String), DownloadedLesson>{};

  @override
  List<StudyNotice> get notices => List.unmodifiable(_notices);
  @override
  List<DownloadedLesson> get downloads => List.unmodifiable(_downloads.values);

  @override
  void setReminders(bool enabled, int minutes) {
    if (minutes < 0 || minutes >= 24 * 60) throw ArgumentError.value(minutes);
    if (enabled && !_reminders) {
      _notices.insert(0, StudyNotice('reminder-' + _notices.length.toString(), 'Study reminders enabled.'));
    }
    _reminders = enabled;
    _reminderMinutes = minutes;
  }

  @override
  void markRead(String id) {
    final index = _notices.indexWhere((notice) => notice.id == id);
    if (index == -1) return;
    _notices[index] = StudyNotice(id, _notices[index].title, read: true);
  }

  @override
  void markAllRead() {
    for (final notice in notices) markRead(notice.id);
  }

  @override
  void advance(String courseId) {
    final next = unlockedWeeks(courseId) + 1;
    _unlockedWeeks[courseId] = next;
    _notices.insert(0, StudyNotice('week-' + courseId + '-' + next.toString(), 'Your study plan has an update.'));
  }

  @override
  void download(Course course, Lesson lesson, String quality) {
    _downloads[(course.id, lesson.id)] = DownloadedLesson(course, lesson, quality);
  }

  @override
  void removeDownload(Course course, Lesson lesson) {
    _downloads.remove((course.id, lesson.id));
  }
}

