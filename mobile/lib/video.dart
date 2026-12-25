import 'package:material_ui/material_ui.dart';
import 'package:video_player/video_player.dart';

import 'tally.dart';
import 'theme.dart';

/// Plays a video stored on the server. Nothing is fetched until the person
/// taps play, so opening a card stays fast.
class StoredVideo extends StatefulWidget {
  final String url;
  final Map<String, String> headers;

  /// What stands in for the video before it plays (its first frame).
  final Widget? poster;
  final String playLabel;
  final double maxHeight;
  const StoredVideo({
    super.key,
    required this.url,
    required this.headers,
    this.poster,
    this.playLabel = 'Play the saved video',
    this.maxHeight = 460,
  });

  @override
  State<StoredVideo> createState() => StoredVideoState();
}

class StoredVideoState extends State<StoredVideo> {
  VideoPlayerController? _c;
  bool _loading = false;
  String? _error;

  /// Start playing, from [at] if given. Source tags with a time call this.
  Future<void> playFrom([Duration? at]) async {
    var c = _c;
    if (c == null) {
      setState(() {
        _loading = true;
        _error = null;
      });
      c = VideoPlayerController.networkUrl(Uri.parse(widget.url),
          httpHeaders: widget.headers);
      try {
        await c.initialize();
        c.addListener(_onTick);
        if (!mounted) {
          c.dispose();
          return;
        }
        setState(() => _c = c);
      } catch (_) {
        c.dispose();
        if (mounted) {
          setState(() {
            _loading = false;
            _error = 'This video couldn’t be played.';
          });
        }
        return;
      }
      if (mounted) setState(() => _loading = false);
    }
    if (at != null) await c.seekTo(at);
    await c.play();
  }

  void _onTick() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _c?.removeListener(_onTick);
    _c?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cs = context.colors;
    final c = _c;
    if (c == null) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(14),
        child: Material(
          color: cs.surfaceContainerHigh,
          child: InkWell(
            onTap: _loading ? null : playFrom,
            child: Stack(alignment: Alignment.center, children: [
              widget.poster ?? const SizedBox(height: 160, width: double.infinity),
              if (_loading)
                Container(
                  width: 48,
                  height: 48,
                  alignment: Alignment.center,
                  decoration: const BoxDecoration(
                      color: Colors.white, shape: BoxShape.circle),
                  child: const InkLoader(size: 18, color: Color(0xFF4F46E5)),
                )
              else
                Semantics(
                  button: true,
                  label: _error == null ? widget.playLabel : 'Try again',
                  child: Container(
                    width: 48,
                    height: 48,
                    decoration: const BoxDecoration(
                        color: Colors.white, shape: BoxShape.circle),
                    child: Icon(
                        _error == null ? Icons.play_arrow : Icons.refresh,
                        color: const Color(0xFF1C1917)),
                  ),
                ),
              if (_error != null)
                Positioned(
                  bottom: 10,
                  left: 10,
                  right: 10,
                  child: Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                        color: const Color(0xE61C1917),
                        borderRadius: BorderRadius.circular(8)),
                    child: Text(_error!,
                        textAlign: TextAlign.center,
                        style: context.text.bodySmall
                            ?.copyWith(color: const Color(0xFFF5F5F4))),
                  ),
                ),
            ]),
          ),
        ),
      );
    }
    final playing = c.value.isPlaying;
    return ClipRRect(
      borderRadius: BorderRadius.circular(14),
      child: ColoredBox(
        color: const Color(0xFF0C0A09),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          ConstrainedBox(
            constraints: BoxConstraints(maxHeight: widget.maxHeight),
            child: AspectRatio(
              aspectRatio:
                  c.value.aspectRatio == 0 ? 16 / 9 : c.value.aspectRatio,
              child: GestureDetector(
                onTap: () => playing ? c.pause() : c.play(),
                child: Stack(alignment: Alignment.center, children: [
                  VideoPlayer(c),
                  if (!playing)
                    const Icon(Icons.play_arrow, size: 56, color: Colors.white70),
                ]),
              ),
            ),
          ),
          Row(children: [
            IconButton(
              tooltip: playing ? 'Pause' : 'Play',
              color: const Color(0xFFF5F5F4),
              icon: Icon(playing ? Icons.pause : Icons.play_arrow),
              onPressed: () => playing ? c.pause() : c.play(),
            ),
            Expanded(
              child: VideoProgressIndicator(c,
                  allowScrubbing: true,
                  colors: VideoProgressColors(
                      playedColor: const Color(0xFFA5B4FC),
                      bufferedColor: const Color(0xFF57534E),
                      backgroundColor: const Color(0xFF292524)),
                  padding: const EdgeInsets.symmetric(vertical: 20)),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Text(
                  '${_mmss(c.value.position)} / ${_mmss(c.value.duration)}',
                  style: context.text.labelSmall
                      ?.tnum.copyWith(color: const Color(0xFFD6D3D1))),
            ),
          ]),
        ]),
      ),
    );
  }

  static String _mmss(Duration d) =>
      '${d.inMinutes}:${(d.inSeconds % 60).toString().padLeft(2, '0')}';
}
