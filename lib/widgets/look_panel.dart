import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../models/book.dart';
import '../models/reading_theme.dart';
import '../services/library.dart';
import 'colour_editor.dart';

/// The customisation panel. It covers only the lower part of the screen, so the
/// real page above it is the preview.
class LookPanel extends StatefulWidget {
  const LookPanel({required this.library, required this.book, required this.onChanged, required this.onClose, super.key});

  final Library library;
  final Book book;
  final ValueChanged<ReadingTheme> onChanged;
  final VoidCallback onClose;

  @override
  State<LookPanel> createState() => _LookPanelState();
}

class _LookPanelState extends State<LookPanel> {
  final List<ReadingTheme> _undo = [];
  DateTime _lastEdit = DateTime(2000);
  String? _message;

  ReadingTheme get theme => widget.library.themeFor(widget.book);
  bool get isPdf => widget.book.isPdf;

  String get _title => [...presetThemes, ...widget.library.savedThemes].any(theme.looksLike)
      ? theme.name
      : '${theme.name}, edited';

  void _apply(ReadingTheme next) {
    // One slider drag is one undo step.
    final now = DateTime.now();
    if (now.difference(_lastEdit) > const Duration(milliseconds: 700)) _undo.add(theme);
    _lastEdit = now;
    _message = null;
    widget.onChanged(next);
    setState(() {});
  }

  void _undoLast() {
    _lastEdit = DateTime(2000);
    widget.onChanged(_undo.removeLast());
    setState(() {});
  }

  Future<void> _save() async {
    final controller = TextEditingController(text: 'My look');
    final name = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Save this look'),
        content: TextField(
          controller: controller, autofocus: true, maxLength: 40,
          decoration: const InputDecoration(labelText: 'Name'),
          onSubmitted: (value) => Navigator.pop(context, value),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(context, controller.text), child: const Text('Save')),
        ],
      ),
    );
    if (name == null || name.trim().isEmpty || !mounted) return;
    final saved = theme.copyWith(id: 'custom-${DateTime.now().microsecondsSinceEpoch}', name: name.trim());
    widget.library.saveTheme(saved);
    widget.onChanged(saved);
    setState(() => _message = 'Saved ${saved.name}.');
  }

  Future<void> _copy() async {
    await Clipboard.setData(ClipboardData(text: theme.toShareText()));
    if (mounted) setState(() => _message = 'Look copied. Paste it anywhere to share it.');
  }

  Future<void> _paste() async {
    final text = (await Clipboard.getData(Clipboard.kTextPlain))?.text ?? '';
    if (!mounted) return;
    try {
      final shared = ReadingTheme.fromShareText(text, id: 'custom-${DateTime.now().microsecondsSinceEpoch}');
      widget.library.saveTheme(shared);
      _apply(shared);
      setState(() => _message = 'Added ${shared.name}.');
    } on FormatException catch (e) {
      setState(() => _message = '${e.message} Copy a shared look first, then try again.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final tabs = <(String, Widget)>[
      ('Looks', _looks()),
      if (!isPdf) ...[('Text', _text()), ('Spacing', _spacing())],
      if (!isPdf) ('Colour', _colour()),
      (isPdf ? 'Effects' : 'Page', _page()),
    ];
    return Material(
      elevation: 12,
      color: Theme.of(context).colorScheme.surface,
      borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
      clipBehavior: Clip.antiAlias,
      child: DefaultTabController(
        length: tabs.length,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 4, 0),
              child: Row(
                children: [
                  Expanded(
                    child: Text(_message ?? _title, maxLines: 2, style: Theme.of(context).textTheme.titleSmall),
                  ),
                  IconButton(tooltip: 'Undo', icon: const Icon(Icons.undo), onPressed: _undo.isEmpty ? null : _undoLast),
                  IconButton(tooltip: 'Save this look', icon: const Icon(Icons.save_outlined), onPressed: _save),
                  IconButton(tooltip: 'Close', icon: const Icon(Icons.close), onPressed: widget.onClose),
                ],
              ),
            ),
            TabBar(
              isScrollable: true,
              tabAlignment: TabAlignment.start,
              dividerHeight: 1,
              tabs: [for (final (name, _) in tabs) Tab(text: name, height: 42)],
            ),
            Expanded(
              child: TabBarView(
                physics: const NeverScrollableScrollPhysics(), // Sliders own sideways drags.
                children: [
                  for (final (_, content) in tabs)
                    ListView(padding: const EdgeInsets.fromLTRB(16, 12, 16, 24), children: [content]),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _looks() {
    final saved = widget.library.savedThemes;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 10, runSpacing: 10,
          children: [
            for (final preset in [...presetThemes, ...saved])
              _LookCard(
                theme: preset,
                selected: preset.looksLike(theme),
                onTap: () => _apply(preset),
                onDelete: saved.contains(preset)
                    ? () => setState(() => widget.library.deleteTheme(preset))
                    : null,
              ),
          ],
        ),
        const SizedBox(height: 8),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Only for this book'),
          subtitle: const Text('Other books keep the shared look'),
          value: widget.book.theme != null,
          onChanged: (own) {
            widget.library.setOwnLook(widget.book, own: own);
            widget.onChanged(theme);
            setState(() {});
          },
        ),
        Wrap(
          spacing: 8,
          children: [
            OutlinedButton.icon(onPressed: _copy, icon: const Icon(Icons.copy, size: 18), label: const Text('Copy look')),
            OutlinedButton.icon(onPressed: _paste, icon: const Icon(Icons.paste, size: 18), label: const Text('Paste look')),
          ],
        ),
      ],
    );
  }

  Widget _styleSwitch() => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: SegmentedButton<bool>(
      segments: const [
        ButtonSegment(value: true, label: Text('Original')),
        ButtonSegment(value: false, label: Text('My style')),
      ],
      selected: {theme.original},
      onSelectionChanged: (s) => _apply(theme.copyWith(original: s.first)),
    ),
  );

  Widget _text() => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      _styleSwitch(),
      _slider('Size', 'fontSize', theme.fontSize, (v) => theme.copyWith(fontSize: v), always: true),
      _slider('Weight', 'fontWeight', theme.fontWeight, (v) => theme.copyWith(fontWeight: v)),
      const SizedBox(height: 4),
      for (final font in [null, ...readerFonts])
        ListTile(
          contentPadding: EdgeInsets.zero,
          enabled: !theme.original,
          selected: theme.fontFamily == font?.name,
          title: Text(font?.name ?? "The book's own font", style: TextStyle(fontFamily: font?.name, fontSize: 18)),
          subtitle: font == null ? null : Text(font.note),
          trailing: theme.fontFamily == font?.name ? const Icon(Icons.check) : null,
          onTap: () => _apply(theme.copyWith(fontFamily: () => font?.name)),
        ),
    ],
  );

  Widget _spacing() => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      _styleSwitch(),
      _slider('Letters', 'letterSpacing', theme.letterSpacing, (v) => theme.copyWith(letterSpacing: v)),
      _slider('Words', 'wordSpacing', theme.wordSpacing, (v) => theme.copyWith(wordSpacing: v)),
      _slider('Lines', 'lineHeight', theme.lineHeight, (v) => theme.copyWith(lineHeight: v)),
      _slider('Paragraphs', 'paragraphSpacing', theme.paragraphSpacing, (v) => theme.copyWith(paragraphSpacing: v)),
      _slider('Indent', 'paragraphIndent', theme.paragraphIndent, (v) => theme.copyWith(paragraphIndent: v)),
      _slider('Margins', 'pageMargins', theme.pageMargins, (v) => theme.copyWith(pageMargins: v), always: true),
      _toggle('Straight right edge', theme.justify, (v) => theme.copyWith(justify: v)),
      _toggle('Hyphenate long words', theme.hyphens, (v) => theme.copyWith(hyphens: v)),
    ],
  );

  Widget _colour() => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      if (theme.isHardToRead)
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Row(
            children: [
              Icon(Icons.visibility_off_outlined, color: Theme.of(context).colorScheme.error),
              const SizedBox(width: 10),
              Expanded(
                child: Text('These colours are close together (${theme.contrast.toStringAsFixed(1)} to 1). Long reading may tire your eyes.'),
              ),
              TextButton(
                onPressed: () => _apply(
                  theme.copyWith(text: theme.background.computeLuminance() > 0.18 ? const Color(0xFF111111) : const Color(0xFFF2F2F2)),
                ),
                child: const Text('Fix'),
              ),
            ],
          ),
        ),
      ColourEditor(
        label: 'Page', colour: theme.background,
        swatches: const [
          Color(0xFFFFFFFF), Color(0xFFF4ECDC), Color(0xFFE8F1F2), Color(0xFFDDE5D3), Color(0xFFF3E1E1),
          Color(0xFF2B211A), Color(0xFF1C2430), Color(0xFF000000),
        ],
        onChanged: (c) => _apply(theme.copyWith(background: c)),
      ),
      const SizedBox(height: 16),
      ColourEditor(
        label: 'Text', colour: theme.text,
        swatches: const [
          Color(0xFF111111), Color(0xFF33291D), Color(0xFF16303A), Color(0xFF22301F),
          Color(0xFFE9CFA6), Color(0xFFB9BEC6), Color(0xFFFFFFFF),
        ],
        onChanged: (c) => _apply(theme.copyWith(text: c)),
      ),
      const SizedBox(height: 12),
      const Text('Pictures'),
      const SizedBox(height: 6),
      SegmentedButton<ImageTreatment>(
        segments: const [
          ButtonSegment(value: ImageTreatment.none, label: Text('As they are')),
          ButtonSegment(value: ImageTreatment.darken, label: Text('Darker')),
          ButtonSegment(value: ImageTreatment.invert, label: Text('Inverted')),
        ],
        selected: {theme.images},
        onSelectionChanged: (s) => _apply(theme.copyWith(images: s.first)),
      ),
    ],
  );

  Widget _page() => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      _toggle('Scroll instead of turning pages', theme.scroll, (v) => theme.copyWith(scroll: v), always: true),
      _toggle('Reading ruler', theme.ruler, (v) => theme.copyWith(ruler: v), always: true),
      _slider('Warmth', 'warmth', theme.warmth, (v) => theme.copyWith(warmth: v), always: true),
      _slider('Dimming', 'dim', theme.dim, (v) => theme.copyWith(dim: v), always: true),
      _slider('Paper grain', 'grain', theme.grain, (v) => theme.copyWith(grain: v), always: true),
      if (!isPdf) ...[
        const SizedBox(height: 8),
        const Text('Columns'),
        const SizedBox(height: 6),
        SegmentedButton<PageColumns>(
          segments: const [
            ButtonSegment(value: PageColumns.auto, label: Text('Automatic')),
            ButtonSegment(value: PageColumns.one, label: Text('One')),
            ButtonSegment(value: PageColumns.two, label: Text('Two')),
          ],
          selected: {theme.columns},
          onSelectionChanged: (s) => _apply(theme.copyWith(columns: s.first)),
        ),
      ],
    ],
  );

  Widget _toggle(String name, bool value, ReadingTheme Function(bool) change, {bool always = false}) => SwitchListTile(
    contentPadding: EdgeInsets.zero,
    title: Text(name),
    value: value,
    onChanged: theme.original && !always ? null : (v) => _apply(change(v)),
  );

  Widget _slider(String name, String key, double value, ReadingTheme Function(double) change, {bool always = false}) {
    final (low, high) = ReadingTheme.ranges[key]!;
    final enabled = always || !theme.original;
    final shown = low == 0 && high <= 1 || key == 'fontSize' || key == 'fontWeight' || key == 'pageMargins'
        ? '${(value * 100).round()}%'
        : value.toStringAsFixed(1);
    return Row(
      children: [
        SizedBox(width: 92, child: Text(name)),
        Expanded(
          child: Slider(
            value: value.clamp(low, high), min: low, max: high,
            divisions: ((high - low) * 100 / (high > 1 ? 5 : 1)).round(),
            semanticFormatterCallback: (_) => '$name $shown',
            onChanged: enabled ? (v) => _apply(change(v)) : null,
          ),
        ),
        SizedBox(width: 46, child: Text(shown, textAlign: TextAlign.end)),
      ],
    );
  }
}

class _LookCard extends StatelessWidget {
  const _LookCard({required this.theme, required this.selected, required this.onTap, this.onDelete});

  final ReadingTheme theme;
  final bool selected;
  final VoidCallback onTap;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      button: true, selected: selected, label: '${theme.name} look',
      child: Material(
        color: theme.background,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
          side: BorderSide(color: selected ? scheme.primary : scheme.outlineVariant, width: selected ? 3 : 1),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: SizedBox(
            width: 104, height: 78,
            child: Stack(
              children: [
                Padding(
                  padding: const EdgeInsets.all(10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text('Aa', style: TextStyle(fontFamily: theme.fontFamily ?? 'serif', fontSize: 24, height: 1, color: theme.text)),
                      Text(theme.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12, color: theme.text)),
                    ],
                  ),
                ),
                if (onDelete != null)
                  Positioned(
                    top: 0, right: 0,
                    child: IconButton(
                      iconSize: 16, tooltip: 'Delete ${theme.name}',
                      icon: Icon(Icons.close, color: theme.text), onPressed: onDelete,
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
