import 'package:flutter_readium/flutter_readium.dart';
import 'package:material_ui/material_ui.dart';

import '../models/book.dart';

/// Contents, bookmarks and recent places.
class PlacesPanel extends StatefulWidget {
  const PlacesPanel({
    required this.publication, required this.book, required this.history,
    required this.onGo, required this.onChanged, super.key,
  });

  final Publication publication;
  final Book book;
  final List<Locator> history;
  final ValueChanged<Locator> onGo;
  final VoidCallback onChanged;

  @override
  State<PlacesPanel> createState() => _PlacesPanelState();
}

class _PlacesPanelState extends State<PlacesPanel> {
  static String percent(Locator place) {
    final total = place.locations?.totalProgression;
    return total == null ? '' : '${(total * 100).round()}%';
  }

  Future<void> _note(Bookmark bookmark) async {
    final controller = TextEditingController(text: bookmark.note);
    final note = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Bookmark note'),
        content: TextField(controller: controller, autofocus: true, maxLength: 200, maxLines: null),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(context, controller.text), child: const Text('Save')),
        ],
      ),
    );
    if (note == null || !mounted) return;
    setState(() => bookmark.note = note.trim());
    widget.onChanged();
  }

  Widget _empty(String text) => Center(
    child: Padding(padding: const EdgeInsets.all(32), child: Text(text, textAlign: TextAlign.center)),
  );

  @override
  Widget build(BuildContext context) {
    final toc = widget.publication.tocFlattened;
    final bookmarks = widget.book.bookmarks;
    return DefaultTabController(
      length: 3,
      child: Column(
        children: [
          const TabBar(tabs: [Tab(text: 'Contents'), Tab(text: 'Bookmarks'), Tab(text: 'Recent')]),
          Expanded(
            child: TabBarView(
              children: [
                toc.isEmpty
                    ? _empty('This book has no contents list.')
                    : ListView.builder(
                        itemCount: toc.length,
                        itemBuilder: (context, i) => ListTile(
                          title: Text(toc[i].title ?? 'Section ${i + 1}'),
                          onTap: () {
                            final place = widget.publication.locatorFromLink(toc[i]);
                            if (place != null) widget.onGo(place);
                          },
                        ),
                      ),
                bookmarks.isEmpty
                    ? _empty('No bookmarks yet. Tap the ribbon at the top of a page to save it.')
                    : ListView.builder(
                        itemCount: bookmarks.length,
                        itemBuilder: (context, i) {
                          final b = bookmarks[i];
                          return ListTile(
                            leading: const Icon(Icons.bookmark),
                            title: Text(b.note.isEmpty ? b.label : b.note),
                            subtitle: Text([if (b.note.isNotEmpty) b.label, percent(b.place)].where((t) => t.isNotEmpty).join('  ·  ')),
                            onTap: () => widget.onGo(b.place),
                            trailing: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                IconButton(tooltip: 'Edit note', icon: const Icon(Icons.edit_outlined), onPressed: () => _note(b)),
                                IconButton(
                                  tooltip: 'Delete bookmark',
                                  icon: const Icon(Icons.delete_outline),
                                  onPressed: () {
                                    setState(() => bookmarks.removeAt(i));
                                    widget.onChanged();
                                  },
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                widget.history.isEmpty
                    ? _empty('When you jump around the book, the places you left are kept here.')
                    : ListView.builder(
                        itemCount: widget.history.length,
                        itemBuilder: (context, i) => ListTile(
                          leading: const Icon(Icons.history),
                          title: Text(placeName(widget.publication, widget.history[i])),
                          subtitle: Text(percent(widget.history[i])),
                          onTap: () => widget.onGo(widget.history[i]),
                        ),
                      ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// The chapter a place is in, or the PDF page number.
String placeName(Publication publication, Locator place) {
  final path = place.href.split('#').first;
  for (final link in publication.tocFlattened) {
    if (link.href.split('#').first == path && link.title != null && !path.endsWith('.pdf')) return link.title!;
  }
  final position = place.locations?.position;
  return place.title ?? (position != null ? 'Page $position' : 'Saved place');
}
