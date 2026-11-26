
import 'account.dart';

enum LessonKind { video, article, quiz }
enum AccessAction { login, subscribe, renew, pending }

class Lesson {
  const Lesson(this.id, this.title, this.duration, {
    this.kind = LessonKind.video, this.preview = false, this.body = '',
  });
  final String id;
  final String title;
  final String duration;
  final LessonKind kind;
  final bool preview;
  final String body;
}

class CourseModule {
  const CourseModule(this.title, this.lessons);
  final String title;
  final List<Lesson> lessons;
}

class Course {
  const Course(this.id, this.title, this.description, this.instructor, this.modules, {
    this.free = false, this.featured = false,
  });
  final String id;
  final String title;
  final String description;
  final String instructor;
  final List<CourseModule> modules;
  final bool free;
  final bool featured;
  List<Lesson> get lessons => [for (final module in modules) ...module.lessons];
}

class CourseProgress {
  const CourseProgress({
    this.lessonId, this.completed = const {}, this.positions = const {},
  });
  final String? lessonId;
  final Set<String> completed;
  final Map<String, Duration> positions;
}

class CourseReview {
  const CourseReview(this.author, this.rating, this.comment, {this.mine = false});
  final String author;
  final int rating;
  final String comment;
  final bool mine;
}

class VideoSource {
  const VideoSource.network(Uri value) : uri = value, asset = null;
  const VideoSource.asset(String value) : asset = value, uri = null;
  final Uri? uri;
  final String? asset;
}

AccessAction? courseGate(AccountSession session, Course course, {Lesson? lesson}) {
  if (lesson?.preview == true) return null;
  if (session.isGuest) return AccessAction.login;
  if (course.free) return null;
  return switch (session.subscription) {
    SubscriptionStatus.active => null,
    SubscriptionStatus.none => AccessAction.subscribe,
    SubscriptionStatus.expired => AccessAction.renew,
    SubscriptionStatus.pending => AccessAction.pending,
  };
}

abstract interface class CourseService {
  Future<List<Course>> catalog();
  Future<CourseProgress> progress(Course course);
  Future<void> updateProgress(Course course, Lesson lesson, {
    Duration? position, bool complete = false,
  });
  Future<List<CourseReview>> reviews(Course course);
  Future<void> saveReview(Course course, int rating, String comment);
  Future<VideoSource> video(Course course, Lesson lesson);
}

class MockCourseService implements CourseService {
  MockCourseService(this.session);
  AccountSession session;
  final _progress = <String, CourseProgress>{};
  final _reviews = <String, CourseReview>{};

  static const _catalog = [
    Course('mrcp-core', 'MRCP Clinical Foundations',
      'Review common clinical presentations and practise a structured approach to MRCP questions.',
      'Onskore Academy', [
        CourseModule('Getting started', [
          Lesson('intro', 'Course intro', '0:10', preview: true),
          Lesson('approach', 'Clinical reasoning', '0:10'),
        ]),
        CourseModule('Clinical practice', [
          Lesson('revision', 'Revision notes', 'Reading', kind: LessonKind.article,
            body: 'Start with a problem list and formulate a differential diagnosis. Use the examination and initial investigations to narrow it.'),
          Lesson('check', 'Knowledge check', 'Quiz', kind: LessonKind.quiz,
            body: 'What is the first step in structuring a clinical case?'),
          Lesson('next', 'Applying the framework', '0:10'),
        ]),
      ], featured: true),
    Course('mrcp-case', 'MRCP Case Review',
      'Work through short clinical scenarios and review common examination patterns.',
      'Onskore Academy', [
        CourseModule('Sample cases', [
          Lesson('example', 'Case walkthrough', '0:10', preview: true),
          Lesson('review', 'Case review', '0:10'),
        ]),
      ], free: true, featured: true),
  ];

  void _require(Course course, {Lesson? lesson}) {
    if (courseGate(session, course, lesson: lesson) != null) {
      throw StateError('Please enroll to view this content.');
    }
  }

  @override
  Future<List<Course>> catalog() async => _catalog;

  @override
  Future<CourseProgress> progress(Course course) async =>
      _progress[course.id] ?? const CourseProgress();

  @override
  Future<void> updateProgress(Course course, Lesson lesson, {
    Duration? position, bool complete = false,
  }) async {
    _require(course, lesson: lesson);
    if (session.isGuest) return;
    final old = _progress[course.id] ?? const CourseProgress();
    _progress[course.id] = CourseProgress(
      lessonId: lesson.id,
      completed: Set.unmodifiable({...old.completed, if (complete) lesson.id}),
      positions: Map.unmodifiable({...old.positions, if (position != null) lesson.id: position}),
    );
  }

  @override
  Future<List<CourseReview>> reviews(Course course) async => [
    if (_reviews.containsKey(course.id)) _reviews[course.id]!,
  ];

  @override
  Future<void> saveReview(Course course, int rating, String comment) async {
    _require(course);
    if (rating < 1 || rating > 5) throw ArgumentError.value(rating, 'rating');
    _reviews[course.id] = CourseReview(session.name, rating, comment.trim(), mine: true);
  }

  @override
  Future<VideoSource> video(Course course, Lesson lesson) async {
    _require(course, lesson: lesson);
    if (lesson.kind != LessonKind.video) throw StateError('Video not available');
    return const VideoSource.asset('assets/demo.mp4');
  }
}

