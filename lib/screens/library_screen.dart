import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../models/book.dart';
import '../services/book_inspector.dart';
import '../services/library.dart';
import 'reader_screen.dart';

class LibraryScreen extends StatefulWidget {
  const LibraryScreen({required this.library, super.key});
  final Library library;

  @override
  State<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends State<LibraryScreen> {
  bool _adding = false;
  Library get library => widget.library;

  void _say(String message) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message), behavior: SnackBarBehavior.floating));

  Future<void> _add() async {
    if (!library.files.canImport) return _say('Adding books works in the phone app, not the browser preview.');
    // Any file type, because some phones hide EPUBs from a filtered picker.
    final picked = await FilePicker.pickFile();
    if (picked == null || !mounted) return;
    setState(() => _adding = true);
    try {
      final book = await library.import(picked.name, await picked.readAsBytes());
      if (mounted) _say('Added ${book.title}');
    } on ImportProblem catch (problem) {
      if (mounted) _say(problem.message);
    } catch (_) {
      if (mounted) _say('That file could not be read. Check there is free space, then try again.');
    } finally {
      if (mounted) setState(() => _adding = false);
    }
  }

  void _open(Book book) => Navigator.of(context).push(
    MaterialPageRoute<void>(builder: (_) => ReaderScreen(library: library, book: book)),
  );

  Future<void> _remove(Book book) async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Remove ${book.title}?'),
        content: const Text('This deletes the copy in Kernleaf, with its bookmarks and its look. Your original file is not touched.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Keep')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Remove')),
        ],
      ),
    );
    if (yes ?? false) await library.remove(book);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Kernleaf', style: TextStyle(fontFamily: 'Literata', fontWeight: FontWeight.w700)),
      actions: [
        IconButton(
          tooltip: 'About and licences',
          icon: const Icon(Icons.info_outline),
          onPressed: () => showAboutDialog(
            context: context,
            applicationName: 'Kernleaf',
            applicationVersion: '0.1.0 prototype',
            children: const [Text('Open source. No account, no ads, no tracking. Your books stay on this device.')],
          ),
        ),
      ],
    ),
    floatingActionButton: FloatingActionButton.extended(
      onPressed: _adding ? null : _add,
      icon: _adding
          ? const SizedBox.square(dimension: 18, child: CircularProgressIndicator(strokeWidth: 2))
          : const Icon(Icons.add),
      label: Text(_adding ? 'Adding' : 'Add book'),
    ),
    body: ListenableBuilder(
      listenable: library,
      builder: (context, _) => library.books.isEmpty
          ? const Center(
              child: Padding(
                padding: EdgeInsets.all(32),
                child: Text('No books yet. Add an EPUB or PDF from your device.', textAlign: TextAlign.center),
              ),
            )
          : GridView.builder(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 100),
              gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                maxCrossAxisExtent: 190, mainAxisExtent: 310, crossAxisSpacing: 20, mainAxisSpacing: 20,
              ),
              itemCount: library.books.length,
              itemBuilder: (context, i) => _BookTile(
                book: library.books[i],
                library: library,
                onOpen: () => _open(library.books[i]),
                onRemove: () => _remove(library.books[i]),
              ),
            ),
    ),
  );
}

class _BookTile extends StatelessWidget {
  const _BookTile({required this.book, required this.library, required this.onOpen, required this.onRemove});

  final Book book;
  final Library library;
  final VoidCallback onOpen, onRemove;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final look = library.themeFor(book);
    final cover = book.hasCover ? library.files.readCover(book.id) : null;
    final percent = (book.progress * 100).round();
    // With no cover image, the book wears the look you gave it.
    final plain = ColoredBox(
      color: look.background,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Align(
          alignment: Alignment.topLeft,
          child: Text(
            book.title,
            maxLines: 6,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontFamily: look.fontFamily ?? 'Literata', color: look.text, fontSize: 19, height: 1.25, fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ),
    );
    return Semantics(
      button: true,
      label: '${book.title}, $percent percent read',
      child: InkWell(
        onTap: onOpen,
        onLongPress: onRemove,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Material(
                elevation: 2,
                clipBehavior: Clip.antiAlias,
                borderRadius: BorderRadius.circular(4),
                child: SizedBox.expand(
                  child: cover == null
                      ? plain
                      : Image.memory(cover, fit: BoxFit.cover, errorBuilder: (_, _, _) => plain),
                ),
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: Text(book.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: text.titleSmall),
                ),
                SizedBox.square(
                  dimension: 32,
                  child: IconButton(
                    padding: EdgeInsets.zero,
                    iconSize: 18,
                    tooltip: 'Remove ${book.title}',
                    icon: const Icon(Icons.delete_outline),
                    onPressed: onRemove,
                  ),
                ),
              ],
            ),
            Text(
              [if (book.author.isNotEmpty) book.author, if (percent > 0) '$percent%' else 'New'].join('  ·  '),
              maxLines: 1, overflow: TextOverflow.ellipsis,
              style: text.bodySmall?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
            ),
          ],
        ),
      ),
    );
  }
}
