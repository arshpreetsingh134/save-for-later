import 'dart:io';

import 'package:material_ui/material_ui.dart';

import '../cache.dart';
import '../theme.dart';

/// One picture to look at, and what on the card it backs up.
class ViewerPicture {
  final String assetId;

  /// "Step 3 on your card" and the step, for each thing this picture backs.
  final List<(String, String)> backs;
  ViewerPicture(this.assetId, [this.backs = const []]);
}

const _bg = Color(0xFF0B0D14);
const _fg = Color(0xFFF1F3FA);
const _accent = Color(0xFFBAC4FF);
const _button = Color(0xFF1C212E);

/// Checking a slide or screenshot against the card. Always dark.
class ViewerScreen extends StatefulWidget {
  final List<ViewerPicture> pictures;
  final int initial;

  /// "Slide" or "Screenshot".
  final String noun;
  final VoidCallback? onOpenOriginal;
  const ViewerScreen({
    super.key,
    required this.pictures,
    this.initial = 0,
    this.noun = 'Slide',
    this.onOpenOriginal,
  });

  @override
  State<ViewerScreen> createState() => _ViewerScreenState();
}

class _ViewerScreenState extends State<ViewerScreen> {
  late final _pages = PageController(initialPage: widget.initial);
  late int _at = widget.initial;
  final _zoom = <int, TransformationController>{};

  @override
  void dispose() {
    _pages.dispose();
    for (final z in _zoom.values) {
      z.dispose();
    }
    super.dispose();
  }

  void _go(int to) => _pages.animateToPage(to,
      duration: Durations.medium2, curve: Easing.standard);

  @override
  Widget build(BuildContext context) {
    final n = widget.pictures.length;
    final noun = widget.noun;
    final backs = widget.pictures[_at].backs;
    Widget round(IconData icon, String label, VoidCallback? onTap) => IconButton(
          tooltip: label,
          onPressed: onTap,
          style: IconButton.styleFrom(
              backgroundColor: _button,
              foregroundColor: _fg,
              disabledForegroundColor: const Color(0xFF434B62),
              disabledBackgroundColor: _button,
              fixedSize: const Size(56, 56)),
          icon: Icon(icon),
        );
    return Theme(
      data: appTheme(Brightness.dark),
      child: Scaffold(
        backgroundColor: _bg,
        body: SafeArea(
          child: Column(children: [
            SizedBox(
              height: 56,
              child: Row(children: [
                const SizedBox(width: 4),
                IconButton(
                    tooltip: 'Close',
                    color: _fg,
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.pop(context)),
                Expanded(
                  child: Text(
                      n == 1 ? noun : '$noun ${_at + 1} of $n',
                      textAlign: TextAlign.center,
                      style: context.text.titleMedium?.copyWith(color: _fg)),
                ),
                if (widget.onOpenOriginal != null)
                  IconButton(
                      tooltip: 'Open original',
                      color: _fg,
                      icon: const Icon(Icons.open_in_new),
                      onPressed: widget.onOpenOriginal)
                else
                  const SizedBox(width: 48),
                const SizedBox(width: 4),
              ]),
            ),
            Expanded(
              child: PageView.builder(
                controller: _pages,
                itemCount: n,
                onPageChanged: (i) => setState(() => _at = i),
                itemBuilder: (_, i) {
                  final z = _zoom[i] ??= TransformationController();
                  return Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: GestureDetector(
                      onDoubleTap: () => z.value =
                          z.value.isIdentity()
                              ? (Matrix4.identity()..scaleByDouble(2.5, 2.5, 1, 1))
                              : Matrix4.identity(),
                      child: InteractiveViewer(
                        transformationController: z,
                        maxScale: 5,
                        child: Center(
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(18),
                            child: FutureBuilder<File?>(
                              future: Cache.picture(
                                  widget.pictures[i].assetId, 1080),
                              builder: (_, s) => s.data != null
                                  ? Image.file(s.data!, fit: BoxFit.contain)
                                  : s.connectionState == ConnectionState.done
                                      ? Text(
                                          'This picture is on your server. It opens when you’re back online.',
                                          textAlign: TextAlign.center,
                                          style: context.text.bodyMedium
                                              ?.copyWith(color: _fg))
                                      : const SizedBox(
                                          width: 28,
                                          height: 28,
                                          child: CircularProgressIndicator(
                                              color: _accent, strokeWidth: 3)),
                            ),
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
            if (backs.isNotEmpty)
              ConstrainedBox(
                constraints: BoxConstraints(
                    maxHeight: MediaQuery.sizeOf(context).height * 0.26),
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        for (final (label, text) in backs) ...[
                          Text(label,
                              style: context.text.labelLarge
                                  ?.copyWith(color: _accent)),
                          const SizedBox(height: 4),
                          Text(text, style: SflText.gist.copyWith(color: _fg)),
                          const SizedBox(height: 10),
                        ],
                      ]),
                ),
              ),
            if (n > 1)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
                child: Row(children: [
                  round(Icons.chevron_left, 'Previous ${noun.toLowerCase()}',
                      _at > 0 ? () => _go(_at - 1) : null),
                  Expanded(
                    child: n > 10
                        ? const SizedBox()
                        : ExcludeSemantics(
                            child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  for (var i = 0; i < n; i++)
                                    AnimatedContainer(
                                      duration: Durations.short4,
                                      margin: const EdgeInsets.symmetric(
                                          horizontal: 3),
                                      width: i == _at ? 22 : 8,
                                      height: 8,
                                      decoration: BoxDecoration(
                                          color: i == _at
                                              ? _accent
                                              : const Color(0xFF434B62),
                                          borderRadius:
                                              BorderRadius.circular(4)),
                                    ),
                                ]),
                          ),
                  ),
                  round(Icons.chevron_right, 'Next ${noun.toLowerCase()}',
                      _at < n - 1 ? () => _go(_at + 1) : null),
                ]),
              )
            else
              const SizedBox(height: 12),
          ]),
        ),
      ),
    );
  }
}
