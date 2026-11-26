
import 'package:flutter_test/flutter_test.dart';
import 'package:onskore_batch_one/account.dart';
import 'package:onskore_batch_one/course_service.dart';

void main() {
  test('all subscription states preserve preview access and gate paid lessons', () async {
    for (final (status, expected) in [
      (SubscriptionStatus.none, AccessAction.subscribe),
      (SubscriptionStatus.active, null),
      (SubscriptionStatus.expired, AccessAction.renew),
      (SubscriptionStatus.pending, AccessAction.pending),
    ]) {
      final session = AccountSession(name: 'Student', subscription: status);
      final service = MockCourseService(session);
      final courses = await service.catalog();
      final paid = courses.firstWhere((course) => !course.free);
      final free = courses.firstWhere((course) => course.free);
      final preview = paid.lessons.firstWhere((lesson) => lesson.preview);
      final locked = paid.lessons.firstWhere((lesson) => !lesson.preview && lesson.kind == LessonKind.video);
      expect(courseGate(session, paid, lesson: preview), isNull);
      expect(courseGate(session, paid, lesson: locked), expected);
      expect(courseGate(session, free), isNull);
      if (expected != null) {
        await expectLater(service.video(paid, locked), throwsStateError);
      } else {
        expect((await service.video(paid, locked)).asset, 'assets/demo.mp4');
      }
    }
  });

  test('guest preview does not unlock a lesson or create learning progress', () async {
    const guest = AccountSession(name: 'Guest', isGuest: true);
    final service = MockCourseService(guest);
    final course = (await service.catalog()).first;
    final preview = course.lessons.firstWhere((lesson) => lesson.preview);
    expect(courseGate(guest, course), AccessAction.login);
    expect((await service.video(course, preview)).asset, isNotNull);
    await service.updateProgress(course, preview, complete: true);
    expect((await service.progress(course)).completed, isEmpty);
  });
}

