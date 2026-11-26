
import 'package:flutter_test/flutter_test.dart';
import 'package:onskore_batch_one/account.dart';
import 'package:onskore_batch_one/course_service.dart';
import 'package:onskore_batch_one/student_services.dart';

void main() {
  test('pending payment keeps its reference and confirmation unlocks the lesson', () async {
    final accounts = MockAccountService();
    var session = await accounts.signIn('inactive@example.test', MockAccountService.demoPassword);
    final subscriptions = MockSubscriptionService();
    final courses = MockCourseService(session);
    final course = (await courses.catalog()).first;
    final lesson = course.lessons.firstWhere((item) => !item.preview && item.kind == LessonKind.video);
    expect(courseGate(session, course, lesson: lesson), AccessAction.subscribe);
    final order = subscriptions.start(subscriptions.offers.first, session.subscription);
    expect(subscriptions.issueReference().reference, order.reference);
    session = accounts.updateSession(subscription: SubscriptionStatus.pending);
    courses.session = session;
    expect(courseGate(session, course, lesson: lesson), AccessAction.pending);
    expect(subscriptions.start(subscriptions.offers.last, session.subscription).reference, order.reference);
    session = accounts.updateSession(subscription: subscriptions.confirm());
    courses.session = session;
    expect(subscriptions.payment?.state, PaymentState.confirmed);
    expect((await courses.video(course, lesson)).asset, 'assets/demo.mp4');
    expect((await accounts.restore())?.subscription, SubscriptionStatus.active);
  });

  test('cancelling checkout restores the previous state and prevents late confirmation', () {
    final subscriptions = MockSubscriptionService();
    subscriptions.start(subscriptions.offers.first, SubscriptionStatus.expired);
    subscriptions.issueReference();
    expect(subscriptions.cancel(), SubscriptionStatus.expired);
    expect(subscriptions.payment?.state, PaymentState.cancelled);
    expect(subscriptions.confirm, throwsStateError);
  });

  test('course weeks and download mutations are isolated', () async {
    const session = AccountSession(name: 'Student', subscription: SubscriptionStatus.active);
    final study = MockStudyService();
    final courses = await MockCourseService(session).catalog();
    final first = courses.first;
    final second = courses.last;
    final date = study.scheduledWeek(first.id, 1);
    study.advance(first.id);
    expect(study.unlockedWeeks(first.id), 2);
    expect(study.unlockedWeeks(second.id), 1);
    expect(study.scheduledWeek(first.id, 1), date);
    study.download(first, first.lessons.first, '720p');
    study.download(second, second.lessons.first, '480p');
    study.removeDownload(first, first.lessons.first);
    expect(study.downloads.single.course, second);
    study.setReminders(true, 19 * 60);
    study.markAllRead();
    expect(study.notices.every((notice) => notice.read), isTrue);
  });
}

