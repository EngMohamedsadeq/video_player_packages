// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

// ignore_for_file: public_member_api_docs

import 'dart:async';
import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';

void main() {
  runApp(const MaterialApp(home: FrameExtractionDemo()));
}

/// Standalone benchmark: only one playback controller, with no thumbnail cache.
/// The slider requests previews independently of the actual playback position.
class FrameExtractionDemo extends StatefulWidget {
  const FrameExtractionDemo({super.key});

  @override
  State<FrameExtractionDemo> createState() => _FrameExtractionDemoState();
}

class _FrameExtractionDemoState extends State<FrameExtractionDemo> {
  final TextEditingController _url = TextEditingController(
    text: 'https://flutter.github.io/assets-for-api-docs/assets/videos/bee.mp4',
  );
  final TextEditingController _seconds = TextEditingController(text: '0');
  VideoPlayerController? _player;
  String _source = '';
  String? _error;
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
    'Bundled MP4',
    () => VideoPlayerController.asset('assets/Butterfly-209.mp4'),
  );

  Future<void> _openNetwork() async {
    final Uri? uri = Uri.tryParse(_url.text.trim());
    if (uri == null ||
        !const <String>['http', 'https'].contains(uri.scheme) ||
        uri.host.isEmpty) {
      setState(() => _error = 'Enter a valid HTTP or HTTPS video URL.');
      return;
    }
    await _open('Network video', () => VideoPlayerController.networkUrl(uri));
  }

  Future<void> _pickFile() async {
    if (!_canChangeSource || !_android) {
      return;
    }
    setState(() => _picking = true);
    XFile? file;
    try {
      file = await openFile(
        acceptedTypeGroups: const <XTypeGroup>[
          XTypeGroup(label: 'Videos', mimeTypes: <String>['video/*']),
        ],
      );
    } catch (error) {
      if (mounted) {
        setState(() => _error = 'File selection failed: $error');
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
    await _open(selected.name, () {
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
    String source,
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
      debugPrint('[FramePreview] source=$source supported=$supported');
    } catch (error) {
      if (!mounted || generation != _generation) {
        return;
      }
      _player = null;
      setState(() => _error = 'Open failed: $error');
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
    final double? seconds = double.tryParse(_seconds.text.trim());
    if (player == null ||
        seconds == null ||
        !seconds.isFinite ||
        seconds < 0 ||
        seconds * 1000 > player.value.duration.inMilliseconds) {
      setState(() => _error = 'Enter seconds within the video duration.');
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
        String? error;
        try {
          bytes = await player.getFrameAt(
            Duration(milliseconds: ms),
            maxWidth: 240,
            maxHeight: 135,
            quality: 75,
          );
          if (bytes == null || bytes.isEmpty) {
            error = 'No frame returned (unsupported, busy, timeout or decode error).';
          }
        } catch (exception) {
          error = exception.toString();
        }
        watch.stop();
        final int elapsed = watch.elapsedMilliseconds;
        debugPrint(
          '[FramePreview] requestedMs=$ms elapsedMs=$elapsed '
          'bytes=${bytes?.length ?? 0} error=${error ?? "none"}',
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
        setState(() => _error = 'Playback failed: $error');
      }
    }
  }

  Future<void> _seek(VideoPlayerController player) async {
    try {
      await player.seekTo(Duration(milliseconds: _selectedMs));
    } catch (error) {
      if (mounted) {
        setState(() => _error = 'Seek failed: $error');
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
      appBar: AppBar(title: const Text('Frame extraction benchmark')),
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
                  child: const Text('Bundled MP4'),
                ),
                OutlinedButton(
                  onPressed: _canChangeSource && _android ? _pickFile : null,
                  child: const Text('Pick local video'),
                ),
              ],
            ),
            TextField(
              controller: _url,
              enabled: _canChangeSource,
              keyboardType: TextInputType.url,
              decoration: InputDecoration(
                labelText: 'Network video URL',
                suffixIcon: IconButton(
                  tooltip: 'Open URL',
                  onPressed: _canChangeSource ? _openNetwork : null,
                  icon: const Icon(Icons.arrow_forward),
                ),
              ),
            ),
            const SizedBox(height: 12),
            Text('Source: $_source'),
            Text('Frame extraction supported at initialization: '
                '${_supported?.toString() ?? "not checked"}'),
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
                            tooltip: value.isPlaying ? 'Pause' : 'Play',
                            onPressed: () => _playPause(player),
                            icon: Icon(value.isPlaying ? Icons.pause : Icons.play_arrow),
                          ),
                          Text('Playback: ${value.position.inMilliseconds} ms'),
                          TextButton(
                            onPressed: () => _seek(player),
                            child: const Text('Seek player to selected time'),
                          ),
                        ],
                      ),
                      if (value.hasError) Text(value.errorDescription ?? 'Playback error'),
                    ],
                  );
                },
              ),
            ],
            const Divider(),
            const Text('Drag to request frames (does not seek the playback player).'),
            Slider(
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
            Row(
              children: <Widget>[
                Expanded(
                  child: TextField(
                    controller: _seconds,
                    enabled: ready,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(labelText: 'Time (seconds)'),
                    onSubmitted: (_) => _requestSelectedTime(),
                  ),
                ),
                const SizedBox(width: 12),
                FilledButton(
                  onPressed: ready ? _requestSelectedTime : null,
                  child: const Text('Extract frame'),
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
                      ? const Text('No preview yet')
                      : Image.memory(_image!, fit: BoxFit.contain),
                ),
              ),
            ),
            Text('Requested: $_selectedMs ms | Shown request: ${_imageMs ?? "-"} ms'),
            Text('Last request latency: ${_lastMs ?? "-"} ms'),
            Text('Success: $_successes | No frame/error: $_failures'),
            Text('Successful requests (ms) — min: ${_minMs ?? "-"}, '
                'avg: ${_successes == 0 ? "-" : (_totalMs / _successes).toStringAsFixed(1)}, '
                'max: ${_successes == 0 ? "-" : _maxMs}'),
            if (_error != null)
              Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
            const SizedBox(height: 12),
            const Text(
              'No thumbnail cache. Timings include the Flutter-to-native call, '
              'extraction and encoding. The shown request time is not necessarily '
              'the exact decoded keyframe timestamp.',
            ),
          ],
        ),
      ),
    );
  }
}
