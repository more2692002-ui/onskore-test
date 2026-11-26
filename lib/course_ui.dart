import 'dart:collection' show IterableExtensions;

import 'package:flutter/material.dart';
import 'account.dart';
import 'course_service.dart';
import 'lesson_video.dart';

String tx(BuildContext c, String en, String ar) =>
    Localizations.localeOf(c).languageCode == 'ar' ? ar : en;

class CourseArea {
  CourseArea(this.service, this.session, this.signIn, this.refresh, {
    this.openSubscriptions, this.download,
  });
  final Future<void> Function(BuildContext)? openSubscriptions;
  final Future<void> Function(BuildContext, Course, Lesson)? download;
  final CourseService service;
  AccountSession session;
  final VoidCallback signIn;
  final VoidCallback refresh;

  void details(BuildContext c, Course course) {
    Navigator.of(c).push(MaterialPageRoute<void>(
      builder: (_) => CourseDetails(area: this, course: course),
    ));
  }

  Future<void> player(BuildContext c, Course course, [Lesson? initial]) async {
    await Navigator.of(c).push(MaterialPageRoute<void>(
      builder: (_) => ContentPlayer(area: this, course: course, initial: initial),
    ));
    refresh();
  }

  String actionLabel(BuildContext c, AccessAction? action) => switch (action) {
    null => tx(c, 'Continue Learning', 'تابع التعلّم'),
    AccessAction.login => tx(c, 'LOGIN TO ENROLL', 'سجّل الدخول للاشتراك'),
    AccessAction.subscribe => tx(c, 'Enroll', 'اشترك'),
    AccessAction.renew => tx(c, 'Extend Subscription', 'جدّد الاشتراك'),
    AccessAction.pending => tx(c, 'Pending payment', 'الدفع قيد الانتظار'),
  };

  Future<void> locked(BuildContext c, AccessAction action) async {
    final proceed = await showModalBottomSheet<bool>(context: c, showDragHandle: true,
      builder: (sheet) => SafeArea(child: Padding(padding: const EdgeInsets.all(20),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const Icon(Icons.lock_outline),
          Text(action == AccessAction.pending ? actionLabel(sheet, action) :
            tx(sheet, 'Please enroll to view this content.', 'اشترك لعرض هذا المحتوى.')),
          if (action != AccessAction.pending || openSubscriptions != null)
            FilledButton(onPressed: () => Navigator.pop(sheet, true), child: Text(action == AccessAction.pending ? tx(sheet, 'Subscriptions', 'الاشتراكات') : actionLabel(sheet, action))),
          TextButton(onPressed: () => Navigator.pop(sheet), child: Text(tx(sheet, 'Close', 'إغلاق'))),
        ]),
      )),
    );
    if (!c.mounted || proceed != true) return;
    if (action == AccessAction.login) {
      signIn();
      return;
    }
    final subscriptions = openSubscriptions;
    if (subscriptions != null) {
      await subscriptions(c);
      return;
    }
    await showDialog<void>(context: c, builder: (dialog) => AlertDialog(
      title: Text(actionLabel(dialog, action)),
      content: Text(tx(dialog, 'Checkout unavailable', 'إتمام الشراء غير متاح حاليًا.')),
      actions: [TextButton(onPressed: () => Navigator.pop(dialog), child: Text(tx(dialog, 'Close', 'إغلاق')))],
    ));
  }
}

enum CoursePage { home, catalog, learning }

class CourseTab extends StatefulWidget {
  const CourseTab({super.key, required this.area, required this.page, required this.openCatalog, required this.revision});
  final CourseArea area;
  final CoursePage page;
  final VoidCallback openCatalog;
  final int revision;
  @override
  State<CourseTab> createState() => _CourseTabState();
}

class _CourseTabState extends State<CourseTab> {
  late Future<List<(Course, CourseProgress)>> _data;
  String _search = '';
  bool _free = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant CourseTab oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.revision != oldWidget.revision) _load();
  }

  void _load() {
    final service = widget.area.service;
    _data = service.catalog().then((courses) => Future.wait([
      for (final course in courses)
        service.progress(course).then((progress) => (course, progress)),
    ]));
  }

  Widget _card(Course course, {CourseProgress? progress}) => Card(child: ListTile(
    leading: const Icon(Icons.ondemand_video),
    title: Text(course.title),
    subtitle: progress == null
      ? Text(course.free ? tx(context, 'FREE COURSE', 'كورس مجاني') : course.instructor)
      : LinearProgressIndicator(value: course.lessons.isEmpty ? 0.0 :
          (progress.completed.length / course.lessons.length).clamp(0.0, 1.0).toDouble()),
    trailing: progress == null ? const Icon(Icons.chevron_right) : TextButton(
      onPressed: () => widget.area.player(context, course),
      child: Text(tx(context, 'Continue Learning', 'تابع التعلّم')),
    ),
    onTap: () => widget.area.details(context, course),
  ));

  @override
  Widget build(BuildContext context) {
    String t(String en, String ar) => tx(context, en, ar);
    final area = widget.area;
    final page = widget.page;
    if (page == CoursePage.learning && area.session.isGuest) {
      return Center(child: Padding(padding: const EdgeInsets.all(20),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text(t('Sign in to see your enrolled courses and progress.', 'سجّل الدخول لعرض كورساتك وتقدّمك.'), textAlign: TextAlign.center),
          TextButton(onPressed: area.signIn, child: Text(t('Sign In / Sign Up', 'تسجيل الدخول أو إنشاء حساب'))),
        ]),
      ));
    }
    return FutureBuilder<List<(Course, CourseProgress)>>(
      future: _data,
      builder: (context, result) {
        if (result.hasError) return Center(child: TextButton(
          onPressed: () => setState(_load), child: Text(t('Failed to fetch courses · Retry', 'تعذّر تحميل الكورسات. حاول مجددًا.'))));
        if (!result.hasData) return const Center(child: CircularProgressIndicator());
        final rows = result.data!;
        final accessible = rows.where((row) => courseGate(area.session, row.$1) == null).toList();
        final started = accessible.where((row) => row.$2.lessonId != null);
        final query = _search.trim().toLowerCase();
        final matches = rows.map((row) => row.$1).where((course) => (!_free || course.free) &&
          (course.title + ' ' + course.instructor).toLowerCase().contains(query)).toList();
        final learning = area.session.subscription == SubscriptionStatus.active ? accessible : started;
        return ListView(padding: const EdgeInsets.all(16), children: [
          if (page == CoursePage.home) ...[
            Text(area.session.isGuest ? t('Guest', 'ضيف') : t('Welcome, ', 'مرحبًا، ') + area.session.name,
              style: Theme.of(context).textTheme.headlineSmall),
            if (started.isNotEmpty) Text(t('Continue Learning', 'تابع التعلّم')),
            for (final (course, progress) in started) _card(course, progress: progress),
            ListTile(title: Text(t('Featured Courses', 'الكورسات المميزة')),
              trailing: TextButton(onPressed: widget.openCatalog, child: Text(t('All Courses', 'كل الكورسات')))),
            for (final (course, _) in rows) if (course.featured) _card(course),
            if (rows.isEmpty) Text(t('No courses available.', 'لا توجد كورسات متاحة.')),
          ],
          if (page == CoursePage.catalog) ...[
            TextField(onChanged: (value) => setState(() => _search = value), decoration: InputDecoration(
              prefixIcon: const Icon(Icons.search), hintText: t('Search courses...', 'ابحث عن كورس...'))),
            Wrap(spacing: 8, children: [
              ChoiceChip(label: Text(t('All Courses', 'كل الكورسات')), selected: !_free, onSelected: (_) => setState(() => _free = false)),
              ChoiceChip(label: Text(t('FREE COURSE', 'الكورسات المجانية')), selected: _free, onSelected: (_) => setState(() => _free = true)),
            ]),
            if (matches.isEmpty) Text(t('No courses found.', 'لا توجد كورسات مطابقة.')),
            for (final course in matches) _card(course),
          ],
          if (page == CoursePage.learning) ...[
            Text(t('My Courses', 'كورساتي'), style: Theme.of(context).textTheme.headlineSmall),
            if (area.session.subscription == SubscriptionStatus.expired)
              Text(t('Renew your course subscription to continue your study plan.', 'جدّد الاشتراك لمتابعة خطة الدراسة.')),
            if (area.session.subscription == SubscriptionStatus.pending)
              Text(t('Pending payment', 'الدفع قيد الانتظار')),
            if (learning.isEmpty) ...[
              Text(t('You are not enrolled in any courses yet.', 'لم تشترك في أي كورسات بعد.')),
              TextButton(onPressed: widget.openCatalog, child: Text(t('All Courses', 'كل الكورسات'))),
            ],
            for (final (course, progress) in learning) _card(course, progress: progress),
          ],
        ]);
      },
    );
  }
}

class Modules extends StatelessWidget {
  const Modules({super.key, required this.course, required this.area, required this.select,
    this.selected, this.completed = const {}});
  final Course course;
  final CourseArea area;
  final ValueChanged<Lesson> select;
  final String? selected;
  final Set<String> completed;

  @override
  Widget build(BuildContext context) {
    if (course.modules.isEmpty) return Center(child: Text(tx(context, 'Curriculum not available yet.', 'المنهج غير متاح بعد.')));
    return ListView(padding: const EdgeInsets.all(16), children: [
      for (final (index, module) in course.modules.indexed)
        ExpansionTile(
          key: PageStorageKey((course.id, index)),
          title: Text(module.title),
          initiallyExpanded: module.lessons.any((lesson) => lesson.id == selected),
          children: [
            if (module.lessons.isEmpty) Text(tx(context, 'No items available in this module.', 'لا توجد دروس في الوحدة.')),
            for (final lesson in module.lessons)
              ListTile(
                selected: lesson.id == selected,
                title: Text(lesson.title),
                subtitle: Text(lesson.preview ? tx(context, 'Preview', 'معاينة') : lesson.duration),
                leading: Icon(courseGate(area.session, course, lesson: lesson) != null ? Icons.lock_outline
                  : completed.contains(lesson.id) ? Icons.check_circle_outline
                  : switch (lesson.kind) {
                    LessonKind.video => Icons.play_circle_outline,
                    LessonKind.article => Icons.article_outlined,
                    LessonKind.quiz => Icons.quiz_outlined,
                  }),
                onTap: () => select(lesson),
              ),
          ],
        ),
    ]);
  }
}

class CourseDetails extends StatefulWidget {
  const CourseDetails({super.key, required this.area, required this.course});
  final CourseArea area;
  final Course course;
  @override
  State<CourseDetails> createState() => _CourseDetailsState();
}

class _CourseDetailsState extends State<CourseDetails> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final area = widget.area;
    final course = widget.course;
    final gate = courseGate(area.session, course);
    final preview = course.lessons.where((lesson) => lesson.preview).firstOrNull;
    String t(String en, String ar) => tx(context, en, ar);
    Future<void> select(Lesson lesson) async {
      final blocked = courseGate(area.session, course, lesson: lesson);
      if (blocked == null) {
        area.player(context, course, lesson);
      } else {
        await area.locked(context, blocked);
        if (mounted) setState(() {});
      }
    }
    return DefaultTabController(length: 3, child: Scaffold(
      appBar: AppBar(title: Text(course.title), bottom: TabBar(tabs: [
        Tab(text: t('Overview', 'نظرة عامة')), Tab(text: t('Curriculum', 'المنهج')), Tab(text: t('Reviews', 'التقييمات')),
      ])),
      body: TabBarView(children: [
        ListView(padding: const EdgeInsets.all(20), children: [
          if (preview != null) FilledButton.tonalIcon(
            onPressed: () => select(preview), icon: const Icon(Icons.play_arrow), label: Text(t('Course Intro', 'مقدمة الكورس'))),
          Text(course.instructor),
          const SizedBox(height: 20),
          Text(t('About the Course', 'عن الكورس'), style: Theme.of(context).textTheme.titleLarge),
          Text(course.description, maxLines: _expanded ? null : 2, overflow: _expanded ? null : TextOverflow.ellipsis),
          TextButton(onPressed: () => setState(() => _expanded = !_expanded),
            child: Text(_expanded ? t('Show less', 'عرض أقل') : t('Read more', 'اقرأ المزيد'))),
        ]),
        Modules(course: course, area: area, select: select),
        Reviews(area: area, course: course),
      ]),
      bottomNavigationBar: SafeArea(child: Padding(padding: const EdgeInsets.all(12),
        child: FilledButton(onPressed: () async {
          if (gate == null) {
            await area.player(context, course);
          } else {
            await area.locked(context, gate);
          }
          if (mounted) setState(() {});
        }, child: Text(area.actionLabel(context, gate))),
      )),
    ));
  }
}

class Reviews extends StatefulWidget {
  const Reviews({super.key, required this.area, required this.course});
  final CourseArea area;
  final Course course;
  @override
  State<Reviews> createState() => _ReviewsState();
}

class _ReviewsState extends State<Reviews> {
  late Future<List<CourseReview>> _reviews;
  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() => _reviews = widget.area.service.reviews(widget.course);

  Future<void> _edit(CourseReview? review) async {
    final result = await showDialog<(int, String)>(context: context,
      builder: (_) => ReviewEditor(review: review));
    if (result == null || !mounted) return;
    try {
      await widget.area.service.saveReview(widget.course, result.$1, result.$2);
      if (mounted) setState(_load);
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:
        Text(tx(context, 'Failed to submit review', 'تعذّر إرسال التقييم.'))));
    }
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<List<CourseReview>>(
    future: _reviews,
    builder: (context, result) {
      if (result.hasError) return TextButton(onPressed: () => setState(_load),
        child: Text(tx(context, 'Failed to load reviews.', 'تعذّر تحميل التقييمات.')));
      if (!result.hasData) return const Center(child: CircularProgressIndicator());
      final reviews = result.data!;
      final mine = reviews.where((review) => review.mine).firstOrNull;
      return ListView(padding: const EdgeInsets.all(20), children: [
        if (reviews.isEmpty) Text(tx(context, 'No reviews yet.', 'لا توجد تقييمات بعد.')),
        for (final review in reviews) ListTile(
          title: Text(review.author), subtitle: Text(review.comment),
          trailing: Text(review.rating.toString() + '/5')),
        if (courseGate(widget.area.session, widget.course) == null)
          FilledButton(onPressed: () => _edit(mine), child: Text(mine == null
            ? tx(context, 'Rate this course', 'قيّم الكورس')
            : tx(context, 'Edit your review', 'عدّل تقييمك')))
        else Text(tx(context, 'Enroll in this course to leave a review.', 'اشترك لتقييم الكورس.')),
      ]);
    },
  );
}

class ReviewEditor extends StatefulWidget {
  const ReviewEditor({super.key, this.review});
  final CourseReview? review;
  @override
  State<ReviewEditor> createState() => _ReviewEditorState();
}

class _ReviewEditorState extends State<ReviewEditor> {
  late int _rating = widget.review?.rating ?? 0;
  late final _comment = TextEditingController(text: widget.review?.comment);
  @override
  void dispose() {
    _comment.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(tx(context, 'Rate this course', 'قيّم الكورس')),
    content: Column(mainAxisSize: MainAxisSize.min, children: [
      Wrap(children: [
        for (var index = 1; index <= 5; index++)
          IconButton(tooltip: index.toString(), onPressed: () => setState(() => _rating = index),
            icon: Icon(index <= _rating ? Icons.star : Icons.star_border)),
      ]),
      TextField(controller: _comment, maxLines: 3),
    ]),
    actions: [
      TextButton(onPressed: () => Navigator.pop(context), child: Text(tx(context, 'Cancel', 'إلغاء'))),
      FilledButton(onPressed: _rating == 0 ? null : () => Navigator.pop(context, (_rating, _comment.text)),
        child: Text(widget.review == null ? tx(context, 'Submit Review', 'أرسل التقييم') : tx(context, 'Update Review', 'حدّث التقييم'))),
    ],
  );
}


class ContentPlayer extends StatefulWidget {
  const ContentPlayer({super.key, required this.area, required this.course, this.initial});
  final CourseArea area;
  final Course course;
  final Lesson? initial;
  @override
  State<ContentPlayer> createState() => _ContentPlayerState();
}

class _ContentPlayerState extends State<ContentPlayer> {
  Lesson? _selected;
  CourseProgress _progress = const CourseProgress();
  bool _videoOpen = false;
  bool _loaded = false;
  bool _failed = false;
  bool _markedBusy = false;
  int? _answer;
  Course get course => widget.course;
  CourseArea get area => widget.area;

  @override
  void initState() {
    super.initState();
    _restore().then((_) {
      if (!mounted || _failed) return;
      final initial = widget.initial;
      if (initial != null && initial.kind == LessonKind.video &&
          courseGate(area.session, course, lesson: initial) == null) {
        _watch(initial);
      }
    });
  }

  Future<void> _restore() async {
    try {
      final value = await area.service.progress(course);
      if (!mounted) return;
      final stored = course.lessons.where((lesson) => lesson.id == value.lessonId).firstOrNull;
      setState(() {
        _progress = value;
        _selected ??= widget.initial ?? stored ?? course.lessons.firstOrNull;
        _loaded = true;
        _failed = false;
      });
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  void _select(Lesson lesson, {bool openVideo = true}) {
    final gate = courseGate(area.session, course, lesson: lesson);
    if (gate != null) {
      area.locked(context, gate);
      return;
    }
    setState(() {
      _selected = lesson;
      _answer = null;
    });
    if (openVideo && lesson.kind == LessonKind.video) {
      _watch(lesson);
    }
  }

  Future<void> _watch(Lesson lesson) async {
    if (_videoOpen) return;
    _videoOpen = true;
    try {
      final language = Localizations.localeOf(context).languageCode;
      final result = await Navigator.of(context).push<int>(MaterialPageRoute(
        builder: (_) => StandaloneVideo(
          course: course, service: area.service, initial: course.lessons.indexOf(lesson),
          access: (target) => courseGate(area.session, course, lesson: target),
          onLocked: area.locked,
          t: (en, ar) => language == 'ar' ? ar : en,
        ),
      ));
      if (!mounted) return;
      if (result != null) {
        _select(course.lessons[result], openVideo: false);
      } else {
        final progress = await area.service.progress(course);
        if (!mounted) return;
        final last = course.lessons.where((item) => item.id == progress.lessonId).firstOrNull;
        if (last != null) _select(last, openVideo: false);
      }
      await _restore();
      area.refresh();
    } finally {
      _videoOpen = false;
    }
  }

  Future<void> _mark(Lesson lesson) async {
    if (_markedBusy) return;
    setState(() => _markedBusy = true);
    try {
      await area.service.updateProgress(course, lesson, complete: true);
      if (mounted) {
        await _restore();
        area.refresh();
      }
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(tx(context, 'Could not save progress', 'تعذّر حفظ التقدّم.')),
      ));
    } finally {
      if (mounted) setState(() => _markedBusy = false);
    }
  }

  Widget _body() {
    String t(String en, String ar) => tx(context, en, ar);
    final lesson = _selected;
    if (_failed) return Center(child: TextButton(onPressed: _restore, child: Text(t('Retry', 'حاول مجددًا'))));
    if (!_loaded) return const Center(child: CircularProgressIndicator());
    if (lesson == null) return Center(child: Text(t('Course has no content yet', 'الكورس بلا محتوى حاليًا.')));
    final gate = courseGate(area.session, course, lesson: lesson);
    if (gate != null) return Center(child: FilledButton(
      onPressed: () async {
        await area.locked(context, gate);
        if (mounted) setState(() {});
      }, child: Text(area.actionLabel(context, gate))));
    final index = course.lessons.indexOf(lesson);
    final done = _progress.completed.contains(lesson.id);
    return ListView(padding: const EdgeInsets.all(18), children: [
      Text(lesson.title, style: Theme.of(context).textTheme.headlineSmall),
      const SizedBox(height: 16),
      if (lesson.kind == LessonKind.video)
        FilledButton.icon(onPressed: () => _watch(lesson), icon: const Icon(Icons.play_arrow),
          label: Text(t('Play video', 'شغّل الفيديو'))),
      if (lesson.kind == LessonKind.video && area.download != null)
        OutlinedButton.icon(onPressed: () => area.download!(context, course, lesson),
          icon: const Icon(Icons.download_outlined), label: Text(t('Download', 'تنزيل'))),
      if (lesson.kind != LessonKind.video) Text(lesson.body),
      if (lesson.kind == LessonKind.quiz)
        for (final (i, option) in [
          t('Build a problem list', 'اكتب قائمة بالمشكلات'),
          t('Order every investigation', 'اطلب كل الفحوصات'),
        ].indexed)
          OutlinedButton(onPressed: () => setState(() => _answer = i), child: Text(option)),
      if (lesson.kind == LessonKind.quiz && _answer != null)
        Text(_answer == 0 ? t('Correct', 'صحيح') : t('Try again', 'حاول مجددًا')),
      if (lesson.kind != LessonKind.video)
        FilledButton(
          onPressed: done || _markedBusy || (lesson.kind == LessonKind.quiz && _answer != 0) ? null : () => _mark(lesson),
          child: Text(done ? t('Completed', 'مكتمل') : t('Mark complete', 'أكمل الدرس')),
        ),
      if (done && lesson.kind == LessonKind.video) Text(t('Completed', 'مكتمل')),
      Wrap(alignment: WrapAlignment.spaceBetween, children: [
        TextButton(onPressed: index > 0 ? () => _select(course.lessons[index - 1]) : null,
          child: Text(t('PREVIOUS LESSON', 'الدرس السابق'))),
        TextButton(onPressed: index + 1 < course.lessons.length ? () => _select(course.lessons[index + 1]) : null,
          child: Text(t('NEXT LESSON', 'الدرس التالي'))),
      ]),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    String t(String en, String ar) => tx(context, en, ar);
    return DefaultTabController(length: 2, child: Scaffold(
      appBar: AppBar(title: Text(course.title), bottom: TabBar(tabs: [
        Tab(text: t('Lesson', 'الدرس')), Tab(text: t('Curriculum', 'المنهج')),
      ])),
      body: Builder(builder: (tabContext) => TabBarView(children: [
        _body(),
        Modules(course: course, area: area, selected: _selected?.id, completed: _progress.completed,
          select: (lesson) {
            if (courseGate(area.session, course, lesson: lesson) == null) {
              DefaultTabController.of(tabContext).animateTo(0);
            }
            _select(lesson);
          }),
      ])),
    ));
  }
}

