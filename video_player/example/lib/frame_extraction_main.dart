// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

// ignore_for_file: public_member_api_docs

import 'dart:async';
import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:video_player/video_player.dart';

void main() {
  runApp(const _BenchmarkApp());
}

class _BenchmarkApp extends StatefulWidget {
  const _BenchmarkApp();

  @override
  State<_BenchmarkApp> createState() => _BenchmarkAppState();
}

class _BenchmarkAppState extends State<_BenchmarkApp> {
  bool _arabic = true;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      locale: Locale(_arabic ? 'ar' : 'en'),
      supportedLocales: const <Locale>[Locale('ar'), Locale('en')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: FrameExtractionDemo(
        arabic: _arabic,
        onLanguageChanged: () => setState(() => _arabic = !_arabic),
      ),
    );
  }
}

typedef _Message = ({String en, String ar});

/// Standalone benchmark: only one playback controller, with no thumbnail cache.
/// The slider requests previews independently of the actual playback position.
class FrameExtractionDemo extends StatefulWidget {
  const FrameExtractionDemo({
    super.key,
    required this.arabic,
    required this.onLanguageChanged,
  });

  final bool arabic;
  final VoidCallback onLanguageChanged;

  @override
  State<FrameExtractionDemo> createState() => _FrameExtractionDemoState();
}

class _FrameExtractionDemoState extends State<FrameExtractionDemo> {
  final TextEditingController _url = TextEditingController(
    text: 'https://flutter.github.io/assets-for-api-docs/assets/videos/bee.mp4',
  );
  final TextEditingController _seconds = TextEditingController(text: '0');
  VideoPlayerController? _player;
  _Message _source = (en: '', ar: '');
  _Message? _error;

  String _t(String en, String ar) => widget.arabic ? ar : en;

  String _message(_Message message) => _t(message.en, message.ar);
  bool _loading = false;
  bool _picking = false;
  bool _busy = false;
  bool? _supported;
  int _generation = 0;
  int _selectedMs = 0;
  int? _pendingMs;
  int? _imageMs;
  int? _lastMs;
  Uint8List? _image;
  int _successes = 0;
  int _failures = 0;
  int _totalMs = 0;
  int? _minMs;
  int _maxMs = 0;

  bool get _android =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;
  bool get _canChangeSource => !_loading && !_busy && !_picking;

  @override
  void initState() {
    super.initState();
    unawaited(_openAsset());
  }

  Future<void> _openAsset() => _open(
    (en: 'Bundled MP4', ar: 'فيديو MP4 مضمّن'),
    () => VideoPlayerController.asset('assets/Butterfly-209.mp4'),
  );

  Future<void> _openNetwork() async {
    final Uri? uri = Uri.tryParse(_url.text.trim());
    if (uri == null ||
        !const <String>['http', 'https'].contains(uri.scheme) ||
        uri.host.isEmpty) {
      setState(() => _error = (en: 'Enter a valid HTTP or HTTPS video URL.', ar: 'أدخل رابط فيديو HTTP أو HTTPS صالحًا.'));
      return;
    }
    await _open((en: 'Network video', ar: 'فيديو من الإنترنت'), () => VideoPlayerController.networkUrl(uri));
  }

  Future<void> _pickFile() async {
    if (!_canChangeSource || !_android) {
      return;
    }
    setState(() => _picking = true);
    XFile? file;
    try {
      file = await openFile(
        acceptedTypeGroups: <XTypeGroup>[
          XTypeGroup(label: _t('Videos', 'الفيديوهات'), mimeTypes: const <String>['video/*']),
        ],
      );
    } catch (error) {
      if (mounted) {
        setState(() => _error = (en: 'File selection failed: $error', ar: 'تعذر اختيار الملف: $error'));
      }
    } finally {
      if (mounted) {
        setState(() => _picking = false);
      }
    }
    if (!mounted || file == null) {
      return;
    }
    final XFile selected = file;
    await _open((en: selected.name, ar: selected.name), () {
      final Uri? uri = Uri.tryParse(selected.path);
      if (uri?.scheme == 'content') {
        return VideoPlayerController.contentUri(uri!);
      }
      return VideoPlayerController.file(
        uri?.scheme == 'file' ? File.fromUri(uri!) : File(selected.path),
      );
    });
  }

  Future<void> _open(
    _Message source,
    VideoPlayerController Function() create,
  ) async {
    if (!_canChangeSource) {
      return;
    }
    final int generation = ++_generation;
    final VideoPlayerController? previous = _player;
    setState(() {
      _loading = true;
      _player = null;
      _source = source;
      _error = null;
      _supported = null;
      _selectedMs = 0;
      _pendingMs = null;
      _image = null;
      _imageMs = null;
      _lastMs = null;
      _successes = 0;
      _failures = 0;
      _totalMs = 0;
      _minMs = null;
      _maxMs = 0;
    });
    _seconds.text = '0';
    VideoPlayerController? next;
    try {
      await previous?.dispose();
      if (!mounted || generation != _generation) {
        return;
      }
      final VideoPlayerController controller = create();
      next = controller;
      // Store during initialization so dispose also releases a loading player.
      _player = controller;
      await controller.initialize();
      if (!mounted || generation != _generation) {
        return;
      }
      final bool supported = await controller.isFrameExtractionSupported();
      if (!mounted || generation != _generation) {
        return;
      }
      setState(() => _supported = supported);
      debugPrint('[FramePreview] source=${source.en} supported=$supported');
    } catch (error) {
      if (!mounted || generation != _generation) {
        return;
      }
      _player = null;
      setState(() => _error = (en: 'Open failed: $error', ar: 'تعذر فتح الفيديو: $error'));
      await next?.dispose();
    } finally {
      if (mounted && generation == _generation) {
        setState(() => _loading = false);
      }
    }
  }

  void _select(int ms) {
    setState(() => _selectedMs = ms);
    _seconds.text = (ms / 1000).toStringAsFixed(3);
  }

  void _requestSelectedTime() {
    final VideoPlayerController? player = _player;
    final String input = _seconds.text.trim()
        .replaceAll('٫', '.')
        .replaceAllMapped(RegExp('[٠-٩۰-۹]'), (Match match) {
          final int code = match.group(0)!.codeUnitAt(0);
          return (code >= 0x06F0 ? code - 0x06F0 : code - 0x0660).toString();
        });
    final double? seconds = double.tryParse(input);
    if (player == null ||
        seconds == null ||
        !seconds.isFinite ||
        seconds < 0 ||
        seconds * 1000 > player.value.duration.inMilliseconds) {
      setState(() => _error = (en: 'Enter seconds within the video duration.', ar: 'أدخل توقيتًا بالثواني ضمن مدة الفيديو.'));
      return;
    }
    final int ms = (seconds * 1000).round();
    _select(ms);
    _request(ms);
  }

  // At most one request in flight; rapid slider changes retain only the latest
  // requested position. No debounce or cached frames obscure native latency.
  void _request(int ms) {
    final VideoPlayerController? player = _player;
    if (_loading || player == null || !player.value.isInitialized) {
      return;
    }
    _pendingMs = ms;
    if (!_busy) {
      unawaited(_drain());
    }
  }

  Future<void> _drain() async {
    final VideoPlayerController? player = _player;
    if (_busy || player == null) {
      return;
    }
    final int generation = _generation;
    setState(() => _busy = true);
    try {
      while (mounted && generation == _generation && _pendingMs != null) {
        final int ms = _pendingMs!;
        _pendingMs = null;
        final Stopwatch watch = Stopwatch()..start();
        Uint8List? bytes;
        _Message? error;
        try {
          bytes = await player.getFrameAt(
            Duration(milliseconds: ms),
            maxWidth: 240,
            maxHeight: 135,
            quality: 75,
          );
          if (bytes == null || bytes.isEmpty) {
            error = (en: 'No frame returned (unsupported, busy, timeout or decode error).', ar: 'لم تُستخرج صورة (مصدر غير مدعوم، انشغال المستخرج، انتهاء المهلة أو خطأ في فك الترميز).');
          }
        } catch (exception) {
          error = (en: 'Extraction failed: $exception', ar: 'فشل استخراج الصورة: $exception');
        }
        watch.stop();
        final int elapsed = watch.elapsedMilliseconds;
        debugPrint(
          '[FramePreview] requestedMs=$ms elapsedMs=$elapsed '
          'bytes=${bytes?.length ?? 0} error=${error?.en ?? "none"}',
        );
        if (!mounted || generation != _generation) {
          return;
        }
        setState(() {
          _lastMs = elapsed;
          _error = error;
          if (bytes != null && bytes.isNotEmpty && error == null) {
            _image = bytes;
            _imageMs = ms;
            _successes++;
            _totalMs += elapsed;
            if (_minMs == null || elapsed < _minMs!) {
              _minMs = elapsed;
            }
            if (elapsed > _maxMs) {
              _maxMs = elapsed;
            }
          } else {
            _failures++;
          }
        });
      }
    } finally {
      if (mounted && generation == _generation) {
        setState(() => _busy = false);
      }
    }
  }

  Future<void> _playPause(VideoPlayerController player) async {
    try {
      if (player.value.isPlaying) {
        await player.pause();
      } else {
        await player.play();
      }
    } catch (error) {
      if (mounted) {
        setState(() => _error = (en: 'Playback failed: $error', ar: 'تعذر التشغيل: $error'));
      }
    }
  }

  Future<void> _seek(VideoPlayerController player) async {
    try {
      await player.seekTo(Duration(milliseconds: _selectedMs));
    } catch (error) {
      if (mounted) {
        setState(() => _error = (en: 'Seek failed: $error', ar: 'تعذر الانتقال إلى التوقيت: $error'));
      }
    }
  }

  @override
  void dispose() {
    _generation++;
    _pendingMs = null;
    final VideoPlayerController? player = _player;
    if (player != null) {
      unawaited(player.dispose());
    }
    _seconds.dispose();
    _url.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final VideoPlayerController? player = _player;
    final bool ready = !_loading && player != null && player.value.isInitialized;
    final int durationMs = ready ? player.value.duration.inMilliseconds : 0;
    final double max = durationMs > 0 ? durationMs.toDouble() : 1;
    return Scaffold(
      appBar: AppBar(
        title: Text(_t('Frame extraction benchmark', 'اختبار استخراج الإطارات')),
        actions: <Widget>[
          TextButton(
            onPressed: widget.onLanguageChanged,
            child: Text(_t('العربية', 'English')),
          ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: <Widget>[
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: <Widget>[
                OutlinedButton(
                  onPressed: _canChangeSource ? _openAsset : null,
                  child: Text(_t('Bundled MP4', 'فيديو MP4 مضمّن')),
                ),
                OutlinedButton(
                  onPressed: _canChangeSource && _android ? _pickFile : null,
                  child: Text(_t('Pick local video', 'اختيار فيديو من الهاتف')),
                ),
              ],
            ),
            TextField(
              controller: _url,
              textDirection: TextDirection.ltr,
              enabled: _canChangeSource,
              keyboardType: TextInputType.url,
              decoration: InputDecoration(
                labelText: _t('Network video URL', 'رابط فيديو من الإنترنت'),
                suffixIcon: IconButton(
                  tooltip: _t('Open URL', 'فتح الرابط'),
                  onPressed: _canChangeSource ? _openNetwork : null,
                  icon: const Icon(Icons.arrow_forward),
                ),
              ),
            ),
            const SizedBox(height: 12),
            Text(_t('Source: ${_source.en}', 'المصدر: ${_source.ar}')),
            Text(_t(
              'Frame extraction supported: ${_supported == null ? "not checked" : _supported! ? "yes" : "no"}',
              'دعم استخراج الإطارات: ${_supported == null ? "لم يُفحص" : _supported! ? "نعم" : "لا"}',
            )),
            if (_loading) const LinearProgressIndicator(),
            if (ready) ...<Widget>[
              ValueListenableBuilder<VideoPlayerValue>(
                valueListenable: player,
                builder: (BuildContext context, VideoPlayerValue value, Widget? child) {
                  return Column(
                    children: <Widget>[
                      SizedBox(
                        height: 180,
                        child: Center(
                          child: AspectRatio(
                            aspectRatio: value.aspectRatio,
                            child: VideoPlayer(player),
                          ),
                        ),
                      ),
                      Wrap(
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: <Widget>[
                          IconButton(
                            tooltip: value.isPlaying ? _t('Pause', 'إيقاف مؤقت') : _t('Play', 'تشغيل'),
                            onPressed: () => _playPause(player),
                            icon: Icon(value.isPlaying ? Icons.pause : Icons.play_arrow),
                          ),
                          Text(_t('Playback: ${value.position.inMilliseconds} ms', 'موضع التشغيل: ${value.position.inMilliseconds} مللي ثانية')),
                          TextButton(
                            onPressed: () => _seek(player),
                            child: Text(_t('Seek player to selected time', 'انتقال الفيديو إلى التوقيت المحدد')),
                          ),
                        ],
                      ),
                      if (value.hasError) Text(_t('Playback error: ${value.errorDescription ?? ""}', 'خطأ في التشغيل: ${value.errorDescription ?? ""}')),
                    ],
                  );
                },
              ),
            ],
            const Divider(),
            Text(_t('Drag to request frames (does not seek the playback player).', 'اسحب شريط التقدم لطلب الصور المصغرة (دون تغيير موضع تشغيل الفيديو).')),
            Directionality(
              textDirection: TextDirection.ltr,
              child: Slider(
              min: 0,
              max: max,
              value: _selectedMs.toDouble().clamp(0.0, max).toDouble(),
              onChanged: ready && durationMs > 0
                  ? (double value) {
                      _select(value.round());
                      _request(_selectedMs);
                    }
                  : null,
              ),
            ),
            Row(
              children: <Widget>[
                Expanded(
                  child: TextField(
                    controller: _seconds,
                    textDirection: TextDirection.ltr,
                    enabled: ready,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    decoration: InputDecoration(labelText: _t('Time (seconds)', 'التوقيت (ثوانٍ)')),
                    onSubmitted: (_) => _requestSelectedTime(),
                  ),
                ),
                const SizedBox(width: 12),
                FilledButton(
                  onPressed: ready ? _requestSelectedTime : null,
                  child: Text(_t('Extract frame', 'استخراج صورة')),
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (_busy) const LinearProgressIndicator(),
            SizedBox(
              height: 135,
              child: ColoredBox(
                color: Colors.black12,
                child: Center(
                  child: _image == null
                      ? Text(_t('No preview yet', 'لا توجد معاينة بعد'))
                      : Image.memory(_image!, fit: BoxFit.contain),
                ),
              ),
            ),
            Text(_t('Requested: $_selectedMs ms | Shown request: ${_imageMs ?? "-"} ms', 'التوقيت المطلوب: $_selectedMs مللي ثانية | توقيت طلب الصورة المعروضة: ${_imageMs ?? "-"} مللي ثانية')),
            Text(_t('Last request latency: ${_lastMs ?? "-"} ms', 'زمن آخر طلب: ${_lastMs ?? "-"} مللي ثانية')),
            Text(_t('Success: $_successes | No frame/error: $_failures', 'طلبات ناجحة: $_successes | طلبات فاشلة: $_failures')),
            Text(_t(
              'Successful requests (ms) — min: ${_minMs ?? "-"}, '
              'avg: ${_successes == 0 ? "-" : (_totalMs / _successes).toStringAsFixed(1)}, '
              'max: ${_successes == 0 ? "-" : _maxMs}',
              'زمن الطلبات الناجحة (مللي ثانية) — الأقل: ${_minMs ?? "-"}، '
              'المتوسط: ${_successes == 0 ? "-" : (_totalMs / _successes).toStringAsFixed(1)}، '
              'الأعلى: ${_successes == 0 ? "-" : _maxMs}',
            )),
            if (_error != null)
              Text(_message(_error!), style: TextStyle(color: Theme.of(context).colorScheme.error)),
            const SizedBox(height: 12),
            Text(_t(
              'No thumbnail cache. Timings include the Flutter-to-native call, '
              'extraction and encoding. The shown request time is not necessarily '
              'the exact decoded keyframe timestamp.',
              'لا تُخزّن الصور المصغرة مؤقتًا. تشمل القياسات الاتصال بين Flutter وAndroid '
              'واستخراج الصورة وترميزها. توقيت الطلب المعروض ليس بالضرورة '
              'التوقيت الدقيق للإطار المفتاحي المستخرج.',
            )),
          ],
        ),
      ),
    );
  }
}
