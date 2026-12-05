/// 公有領域古籍原文庫閱讀頁（全書／骨髓賦／全集）與格局雙向溯源 UI
library;

import 'package:material_ui/material_ui.dart';

import 'encyclopedia.dart';

class ClassicalTextsPage extends StatefulWidget {
  const ClassicalTextsPage({
    super.key,
    required this.library,
    this.encyclopedia,
    this.initialParagraphId,
    this.onOpenPattern,
  });

  final ClassicalTextsLibrary library;
  final EncyclopediaData? encyclopedia;
  final String? initialParagraphId;
  final void Function(String patternId)? onOpenPattern;

  @override
  State<ClassicalTextsPage> createState() => _ClassicalTextsPageState();
}

class _ClassicalTextsPageState extends State<ClassicalTextsPage> {
  String _query = '';
  bool _showPlain = true;
  late String _bookSlug;
  late String _chapterId;
  String? _highlightId;
  final GlobalKey _highlightKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    final books = widget.library.books;
    _bookSlug = books.isNotEmpty ? books.first.slug : '';
    _chapterId = (books.isNotEmpty && books.first.chapters.isNotEmpty)
        ? books.first.chapters.first.id
        : '';

    final initId = widget.initialParagraphId;
    if (initId != null && initId.isNotEmpty) {
      final hit = findClassicalParagraph(widget.library, initId);
      if (hit != null) {
        _bookSlug = hit.book.slug;
        _chapterId = hit.chapter.id;
        _highlightId = hit.paragraph.id;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          final ctx = _highlightKey.currentContext;
          if (mounted && ctx != null) {
            Scrollable.ensureVisible(
              ctx,
              duration: const Duration(milliseconds: 280),
              alignment: 0.12,
            );
          }
        });
      }
    }
  }

  ClassicalTextBook? get _activeBook {
    return widget.library.bookBySlug(_bookSlug) ??
        (widget.library.books.isEmpty ? null : widget.library.books.first);
  }

  ClassicalTextChapter? get _activeChapter {
    final b = _activeBook;
    if (b == null || b.chapters.isEmpty) return null;
    for (final c in b.chapters) {
      if (c.id == _chapterId) return c;
    }
    return b.chapters.first;
  }

  void _selectBook(ClassicalTextBook b) {
    setState(() {
      _bookSlug = b.slug;
      _chapterId = b.chapters.isNotEmpty ? b.chapters.first.id : '';
      _highlightId = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final searching = _query.trim().isNotEmpty;
    final hits = searching ? searchClassicalTexts(widget.library, _query) : const <ClassicalTextSearchHit>[];
    final book = _activeBook;
    final chapter = _activeChapter;

    return Scaffold(
      appBar: AppBar(
        title: const Text('古籍原典閱讀'),
        actions: [
          IconButton(
            tooltip: _showPlain ? '隱藏白話語譯' : '顯示白話語譯',
            icon: Icon(_showPlain ? Icons.translate : Icons.translate_outlined),
            onPressed: () => setState(() => _showPlain = !_showPlain),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
            child: TextField(
              decoration: InputDecoration(
                hintText: '跨書全文檢索（全書／骨髓賦／全集 ${widget.library.totalParagraphs} 段）',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: searching
                    ? IconButton(
                        tooltip: '清除',
                        icon: const Icon(Icons.clear),
                        onPressed: () => setState(() => _query = ''),
                      )
                    : null,
                border: const OutlineInputBorder(),
                isDense: true,
              ),
              onChanged: (v) => setState(() => _query = v),
            ),
          ),
          if (!searching) ...[
            SizedBox(
              height: 44,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                children: [
                  for (final b in widget.library.books)
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        label: Text(b.title),
                        selected: b.slug == _bookSlug,
                        onSelected: (_) => _selectBook(b),
                      ),
                    ),
                ],
              ),
            ),
            if (book != null && book.chapters.isNotEmpty)
              SizedBox(
                height: 42,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  children: [
                    for (final c in book.chapters)
                      Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: ChoiceChip(
                          label: Text('${c.title} (${c.paragraphs.length})'),
                          selected: c.id == chapter?.id,
                          onSelected: (_) => setState(() {
                            _chapterId = c.id;
                            _highlightId = null;
                          }),
                        ),
                      ),
                  ],
                ),
              ),
          ],
          const Divider(height: 1),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (searching) ...[
                    Text(
                      '檢索結果：共 ${hits.length} 段',
                      style: TextStyle(fontSize: 12.5, color: cs.onSurfaceVariant),
                    ),
                    const SizedBox(height: 8),
                    if (hits.isEmpty)
                      const Card(
                        child: Padding(
                          padding: EdgeInsets.all(20),
                          child: Text('查無符合關鍵字的古籍段落。'),
                        ),
                      )
                    else
                      for (final h in hits)
                        _paragraphCard(
                          context,
                          h.paragraph,
                          sourceLabel: '${h.book.title} ・ ${h.chapter.title}',
                          highlighted: h.paragraph.id == _highlightId,
                        ),
                  ] else if (book != null) ...[
                    Card(
                      color: cs.surfaceContainerHighest.withValues(alpha: 0.45),
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${book.title}（${book.dynasty}・${book.author}）',
                              style: const TextStyle(fontWeight: FontWeight.w700),
                            ),
                            if (book.intro.isNotEmpty) ...[
                              const SizedBox(height: 4),
                              Text(book.intro, style: const TextStyle(fontSize: 12.5, height: 1.45)),
                            ],
                            if (chapter != null && chapter.subtitle.isNotEmpty) ...[
                              const SizedBox(height: 6),
                              Text(
                                '${chapter.title}：${chapter.subtitle}',
                                style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    if (chapter != null)
                      for (final p in chapter.paragraphs)
                        _paragraphCard(
                          context,
                          p,
                          highlighted: p.id == _highlightId,
                        ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _paragraphCard(
    BuildContext context,
    ClassicalTextParagraph p, {
    String? sourceLabel,
    required bool highlighted,
  }) {
    final cs = Theme.of(context).colorScheme;
    return Card(
      key: highlighted ? _highlightKey : ValueKey(p.id),
      margin: const EdgeInsets.only(bottom: 10),
      color: highlighted ? cs.primaryContainer.withValues(alpha: 0.42) : null,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: highlighted
            ? BorderSide(color: cs.primary, width: 1.6)
            : BorderSide(color: cs.outlineVariant.withValues(alpha: 0.4)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (sourceLabel != null) ...[
              Text(sourceLabel, style: TextStyle(fontSize: 11.5, color: cs.primary, fontWeight: FontWeight.w600)),
              const SizedBox(height: 4),
            ],
            Row(
              children: [
                Expanded(
                  child: Text(
                    p.title.isNotEmpty ? p.title : '第 ${p.idx} 段',
                    style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700),
                  ),
                ),
                if (highlighted)
                  Chip(
                    label: const Text('目前出處', style: TextStyle(fontSize: 11)),
                    visualDensity: VisualDensity.compact,
                    backgroundColor: cs.primaryContainer,
                  ),
              ],
            ),
            const SizedBox(height: 8),
            SelectableText(
              p.text,
              style: const TextStyle(fontSize: 14.5, height: 1.65),
            ),
            if (_showPlain && p.plain.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(
                '白話：${p.plain}',
                style: TextStyle(fontSize: 13, height: 1.5, color: cs.onSurfaceVariant),
              ),
            ],
            if (p.patternIds.isNotEmpty) ...[
              const SizedBox(height: 10),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final pid in p.patternIds) _patternChip(pid),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _patternChip(String pid) {
    final pat = widget.encyclopedia?.byId(pid);
    final label = pat != null ? pat.name : pid;
    if (widget.onOpenPattern == null) {
      return Chip(
        avatar: const Icon(Icons.auto_stories_outlined, size: 15),
        label: Text(label),
        visualDensity: VisualDensity.compact,
      );
    }
    return ActionChip(
      avatar: const Icon(Icons.open_in_new, size: 15),
      label: Text(label),
      onPressed: () => widget.onOpenPattern!(pid),
    );
  }
}
