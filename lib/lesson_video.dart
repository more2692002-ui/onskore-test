
import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';

import 'course_service.dart';

typedef VideoText = String Function(String en, String ar);

class StandaloneVideo extends StatefulWidget {
  const StandaloneVideo({
    super.key, required this.course, required this.service, required this.initial,
    required this.access, required this.onLocked, required this.t,
  });
  final Course course;
  final CourseService service;
  final int initial;
  final AccessAction? Function(Lesson) access;
  final Future<void> Function(BuildContext, AccessAction) onLocked;
  final VideoText t;

  @override
  State<StandaloneVideo> createState() => _StandaloneVideoState();
}

class _StandaloneVideoState extends State<StandaloneVideo> {
  late int _index;
  VideoPlayerController? _controller;
  bool _loading = true;
  bool _failed = false;
  bool _completed = false;
  bool _full = false;
  bool _switching = false;
  double _speed = 1;
  int _generation = 0;
  List<Lesson> get _lessons => widget.course.lessons;
  Lesson get _lesson => _lessons[_index];
  String t(String en, String ar) => widget.t(en, ar);

  @override
  void initState() {
    super.initState();
    _index = widget.initial;
    _load();
  }

  Future<void> _load() async {
    final generation = ++_generation;
    final lesson = _lesson;
    VideoPlayerController? next;
    try {
      final source = await widget.service.video(widget.course, lesson);
      final progress = await widget.service.progress(widget.course);
      if (!mounted || generation != _generation) return;
      final controller = source.asset != null ? VideoPlayerController.asset(source.asset!)
        : VideoPlayerController.networkUrl(source.uri!);
      next = controller;
      await controller.initialize();
      final resume = progress.positions[lesson.id] ?? Duration.zero;
      if (resume > Duration.zero && resume < controller.value.duration) {
        await controller.seekTo(resume);
      }
      await controller.setPlaybackSpeed(_speed);
      if (!mounted || generation != _generation) {
        await controller.dispose();
        return;
      }
      _controller = controller;
      _completed = progress.completed.contains(lesson.id);
      controller.addListener(_handleVideo);
      setState(() => _loading = false);
      await controller.play();
    } catch (_) {
      if (identical(_controller, next)) _controller = null;
      await next?.dispose();
      if (mounted && generation == _generation) {
        setState(() {
          _loading = false;
          _failed = true;
        });
      }
    }
  }

  void _handleVideo() {
    final v = _controller?.value;
    if (v == null || _completed || !v.isCompleted) return;
    _completed = true;
    _save();
  }

  ({Lesson lesson, Duration position, bool complete})? _snapshot() {
    final video = _controller?.value;
    if (video == null || !video.isInitialized) return null;
    return (lesson: _lesson, position: video.position, complete: _completed);
  }

  Future<void> _save() async {
    final state = _snapshot();
    if (state == null) return;
    try {
      await widget.service.updateProgress(widget.course, state.lesson,
        position: state.position, complete: state.complete);
    } catch (_) {
      // Playback can continue if the progress service is temporarily unavailable.
    }
  }

  void _pause() {
    _controller?.pause();
    _save();
  }

  Future<void> _move(int offset, [BuildContext? fullscreen]) async {
    final index = _index + offset;
    if (_switching || index < 0 || index >= _lessons.length) return;
    final lesson = _lessons[index];
    final gate = widget.access(lesson);
    if (gate != null) {
      await widget.onLocked(fullscreen ?? context, gate);
      return;
    }
    _switching = true;
    try {
      await _save();
      if (!mounted) return;
      if (fullscreen != null && fullscreen.mounted) Navigator.of(fullscreen).pop();
      if (lesson.kind != LessonKind.video) {
        Navigator.of(context).pop(index);
        return;
      }
      final old = _controller;
      old?.removeListener(_handleVideo);
      setState(() {
        _index = index;
        _controller = null;
        _loading = true;
        _failed = false;
      });
      await old?.dispose();
      if (mounted) await _load();
    } finally {
      _switching = false;
    }
  }

  Future<void> _fullscreen() async {
    if (_full || _controller == null) return;
    setState(() => _full = true);
    await Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (fullscreen) => Scaffold(
        backgroundColor: Colors.black,
        body: SafeArea(child: _panel(fullscreen, fullscreen: true)),
      ),
    ));
    if (mounted) setState(() => _full = false);
  }

  Future<void> _setSpeed(double value) async {
    final controller = _controller;
    if (controller == null) return;
    try {
      await controller.setPlaybackSpeed(value);
      if (mounted) setState(() => _speed = value);
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(t('Playback speed unavailable', 'سرعة التشغيل غير متاحة.')),
      ));
    }
  }

  String _clock(Duration length) {
    final seconds = (length.inSeconds % 60).toString().padLeft(2, '0');
    return length.inMinutes.toString() + ':' + seconds;
  }

  Widget _panel(BuildContext c, {bool fullscreen = false}) {
    final controller = _controller;
    if (controller == null) return const SizedBox.shrink();
    return ValueListenableBuilder<VideoPlayerValue>(
      valueListenable: controller,
      builder: (context, video, _) => Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Expanded(child: Center(child: video.hasError
            ? Text(t('Video not available', 'الفيديو غير متاح.'), style: const TextStyle(color: Colors.white))
            : AspectRatio(aspectRatio: video.aspectRatio, child: Stack(
                fit: StackFit.expand,
                children: [
                  VideoPlayer(controller),
                  if (video.isBuffering) const Center(child: CircularProgressIndicator()),
                ],
              )))),
          VideoProgressIndicator(controller, allowScrubbing: true,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8)),
          Text(_clock(video.position) + ' / ' + _clock(video.duration),
            style: TextStyle(color: fullscreen ? Colors.white : null)),
          IconTheme(
            data: IconThemeData(color: fullscreen ? Colors.white : Theme.of(c).colorScheme.onSurface),
            child: Wrap(alignment: WrapAlignment.center, crossAxisAlignment: WrapCrossAlignment.center, children: [
              IconButton(tooltip: t('PREVIOUS LESSON', 'الدرس السابق'), icon: const Icon(Icons.skip_previous),
                onPressed: _index == 0 ? null : () => _move(-1, fullscreen ? c : null)),
              IconButton(
                tooltip: video.isPlaying ? t('Pause', 'إيقاف مؤقت') : t('Play', 'تشغيل'),
                icon: Icon(video.isPlaying ? Icons.pause : Icons.play_arrow),
                onPressed: video.hasError ? null : () async {
                  if (video.isPlaying) {
                    _pause();
                  } else {
                    if (video.isCompleted) await controller.seekTo(Duration.zero);
                    if (mounted && identical(_controller, controller)) await controller.play();
                  }
                },
              ),
              PopupMenuButton<double>(
                initialValue: video.playbackSpeed,
                tooltip: t('Playback speed', 'سرعة التشغيل'),
                icon: const Icon(Icons.speed),
                onSelected: _setSpeed,
                itemBuilder: (_) => [
                  for (final speed in [0.5, 0.75, 1.0, 1.25, 1.5, 1.75, 2.0])
                    PopupMenuItem(value: speed, child: Text(speed.toString() + '×')),
                ],
              ),
              IconButton(tooltip: t('NEXT LESSON', 'الدرس التالي'), icon: const Icon(Icons.skip_next),
                onPressed: _index == _lessons.length - 1 ? null : () => _move(1, fullscreen ? c : null)),
              IconButton(
                tooltip: fullscreen ? t('Exit fullscreen', 'خروج من ملء الشاشة') : t('Fullscreen', 'ملء الشاشة'),
                icon: Icon(fullscreen ? Icons.fullscreen_exit : Icons.fullscreen),
                onPressed: fullscreen ? () => Navigator.of(c).pop() : _fullscreen,
              ),
            ]),
          ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    _generation++;
    _save();
    _controller?.removeListener(_handleVideo);
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(_lesson.title)),
    body: SafeArea(child: _full ? const SizedBox.expand()
      : _loading ? const Center(child: CircularProgressIndicator())
      : _failed ? Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
        Text(t('Video not available', 'الفيديو غير متاح.')),
        TextButton(onPressed: () {
          setState(() {
            _loading = true;
            _failed = false;
          });
          _load();
        }, child: Text(t('Retry', 'حاول مجددًا'))),
      ]))
      : _panel(context)),
  );
}

