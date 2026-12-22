import 'package:flutter/material.dart';

import '../l10n/app_localizations.dart';
import '../model/link.dart';
import '../render/page_painter.dart';
import '../render/pdf_pages.dart';
import 'kk.dart';

/// What [LinkDialog] pops: the new target, or null [to] to remove the link.
typedef LinkChoice = ({LinkTo? to});

/// Where the selection links to (spec/link.md): an address, or a page of the
/// note ([pages] is empty on a canvas).
class LinkDialog extends StatefulWidget {
  const LinkDialog({
    super.key,
    required this.link,
    required this.pages,
    required this.current,
    this.pdf,
  });

  final LinkTo? link;
  final List<Map<String, dynamic>> pages;
  final int current;
  final PdfPages? pdf;

  @override
  State<LinkDialog> createState() => _LinkDialogState();
}

class _LinkDialogState extends State<LinkDialog> {
  late final _text = TextEditingController(text: widget.link?['url']);
  bool _bad = false;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _pick(LinkTo? to) => Navigator.of(context).pop<LinkChoice>((to: to));

  void _submit() {
    final url = linkUrl(_text.text);
    if (url == null) {
      setState(() => _bad = true);
    } else {
      _pick({'url': url});
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return AlertDialog(
      title: Text(l10n.linkEdit),
      content: SizedBox(
        width: 420,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              controller: _text,
              keyboardType: TextInputType.url,
              autocorrect: false,
              textInputAction: TextInputAction.done,
              onChanged: (_) => setState(() => _bad = false),
              onSubmitted: (_) => _submit(),
              decoration: InputDecoration(
                labelText: l10n.linkAddress,
                hintText: 'https://',
                errorText: _bad ? l10n.linkAddressInvalid : null,
                errorMaxLines: 2,
              ),
            ),
            if (widget.pages.isNotEmpty) ...[
              const SizedBox(height: 16),
              Text(l10n.linkToPage),
              const SizedBox(height: 8),
              Flexible(
                child: GridView.builder(
                  shrinkWrap: true,
                  gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                    maxCrossAxisExtent: 96,
                    mainAxisExtent: 124,
                    crossAxisSpacing: 8,
                    mainAxisSpacing: 8,
                  ),
                  itemCount: widget.pages.length,
                  itemBuilder: (_, i) => _PageChoice(
                    page: widget.pages[i],
                    number: i + 1,
                    chosen: widget.link?['page'] == widget.pages[i]['id'],
                    current: i == widget.current,
                    pdf: widget.pdf,
                    onTap: () =>
                        _pick({'page': widget.pages[i]['id'] as String}),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
      actions: [
        if (widget.link != null)
          TextButton(
            onPressed: () => _pick(null),
            child: Text(l10n.linkRemove),
          ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.cancel),
        ),
        FilledButton(onPressed: _submit, child: Text(l10n.linkSetAddress)),
      ],
    );
  }
}

class _PageChoice extends StatefulWidget {
  const _PageChoice({
    required this.page,
    required this.number,
    required this.chosen,
    required this.current,
    required this.pdf,
    required this.onTap,
  });

  final Map<String, dynamic> page;
  final int number;
  final bool chosen, current;
  final PdfPages? pdf;
  final VoidCallback onTap;

  @override
  State<_PageChoice> createState() => _PageChoiceState();
}

class _PageChoiceState extends State<_PageChoice> {
  final _cache = StrokePathCache();

  @override
  void dispose() {
    _cache.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.page;
    return Semantics(
      button: true,
      selected: widget.chosen,
      label: AppLocalizations.of(context).linkPage(widget.number),
      excludeSemantics: true,
      onTap: widget.onTap,
      child: Material(
        color: widget.chosen ? Kk.colorAccentSoft : Colors.transparent,
        child: InkWell(
          onTap: widget.onTap,
          child: Padding(
            padding: const EdgeInsets.all(4),
            child: Column(
              children: [
                Expanded(
                  child: AspectRatio(
                    aspectRatio: (p['width'] as num) / (p['height'] as num),
                    child: DecoratedBox(
                      position: DecorationPosition.foreground,
                      decoration: BoxDecoration(
                        border: Border.all(
                          color: widget.current
                              ? Kk.componentsPageThumbnailCurrentRing
                              : Kk.componentsPageThumbnailBorder,
                          width: widget.current ? 3 : 1,
                        ),
                      ),
                      child: RepaintBoundary(
                        child: CustomPaint(
                          painter: PagePainter(
                            page: p,
                            cache: _cache,
                            pdf: widget.pdf,
                            repaint: widget.pdf,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                Text('${widget.number}'),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
