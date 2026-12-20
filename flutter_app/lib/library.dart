import 'package:material_ui/material_ui.dart';

import 'api.dart';
import 'ui.dart';

class Library extends StatefulWidget {
  final List<Json> docs, threads;
  final Set<String> selected;
  final String? active;
  final String user;
  final bool busy;
  final VoidCallback newChat, upload, logout;
  final ValueChanged<Json> select, preview, remove, retry, load;
  const Library({
    super.key,
    required this.docs,
    required this.threads,
    required this.selected,
    required this.active,
    required this.user,
    required this.busy,
    required this.newChat,
    required this.upload,
    required this.logout,
    required this.select,
    required this.preview,
    required this.remove,
    required this.retry,
    required this.load,
  });
  @override
  State<Library> createState() => _LibraryState();
}

class _LibraryState extends State<Library> {
  final search = TextEditingController();
  @override
  void dispose() {
    search.dispose();
    super.dispose();
  }

  Widget document(Json d) {
    final checked = widget.selected.contains(d['_id']),
        ready = d['status'] == 'ready',
        processing = d['status'] == 'processing',
        failed = d['status'] == 'failed';
    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      decoration: box(
        color: checked ? Colors.white : Colors.transparent,
        radius: 14,
        border: checked ? line : null,
      ),
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Column(
        children: [
          Row(
            children: [
              Checkbox(
                value: checked,
                semanticLabel: 'Select ${d["filename"]}',
                activeColor: accent,
                onChanged: ready && !widget.busy
                    ? (_) => widget.select(d)
                    : null,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(5),
                ),
              ),
              Expanded(
                child: TextButton(
                  style: TextButton.styleFrom(
                    alignment: Alignment.centerLeft,
                    padding: const EdgeInsets.symmetric(vertical: 5),
                    shape: const RoundedRectangleBorder(),
                  ),
                  onPressed: d['status'] == 'deleting'
                      ? null
                      : () => widget.preview(d),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        d['filename'],
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: type(14, weight: 600),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        ready
                            ? '${d["pages"]} ${d["pages"] == 1 ? "page" : "pages"}  ·  ${(d["size"] / 1024).ceil()} KB'
                            : processing
                            ? 'Indexing ${d["progress"]}%'
                            : failed
                            ? 'Indexing failed'
                            : 'Deletion pending',
                        style: type(
                          12,
                          color: failed ? Colors.red.shade800 : muted,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              PopupMenuButton<String>(
                tooltip: 'File menu',
                icon: const Icon(Icons.more_horiz_rounded, size: 18),
                enabled: !widget.busy,
                onSelected: (v) {
                  if (v == 'delete') {
                    widget.remove(d);
                  } else if (v == 'retry') {
                    widget.retry(d);
                  } else {
                    widget.preview(d);
                  }
                },
                itemBuilder: (_) => [
                  if (d['status'] != 'deleting')
                    const PopupMenuItem(value: 'open', child: Text('View PDF')),
                  if (failed)
                    const PopupMenuItem(
                      value: 'retry',
                      child: Text('Retry indexing'),
                    ),
                  PopupMenuItem(
                    value: 'delete',
                    enabled: !processing,
                    child: const Text('Delete PDF'),
                  ),
                ],
              ),
            ],
          ),
          if (processing)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              child: LinearProgressIndicator(value: d['progress'] / 100),
            ),
          if (failed)
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 4, 14, 6),
              child: Text(
                d['error'] ?? 'Choose Retry indexing in the file menu.',
                style: type(13, color: muted),
              ),
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final filter = search.text.toLowerCase();
    final docs = widget.docs.where(
      (d) => d['filename'].toLowerCase().contains(filter),
    );
    final history = widget.threads.where(
      (t) => t['title'].toLowerCase().contains(filter),
    );
    return Material(
      color: const Color(0xfff6f7fd),
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 20, 16, 14),
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Padding(
                    padding: EdgeInsets.only(left: 6),
                    child: Brand(small: true),
                  ),
                  if (Scaffold.of(context).isDrawerOpen)
                    IconButton(
                      tooltip: 'Close library',
                      onPressed: () => Scaffold.of(context).closeDrawer(),
                      icon: const Icon(Icons.close_rounded, size: 19),
                    ),
                ],
              ),
              const SizedBox(height: 24),
              SizedBox(
                width: double.infinity,
                child: ActionButton(
                  'New chat',
                  widget.busy ? null : widget.newChat,
                  compact: true,
                  icon: Icons.add_rounded,
                ),
              ),
              const SizedBox(height: 14),
              TextField(
                controller: search,
                onChanged: (_) => setState(() {}),
                style: type(14),
                decoration: InputDecoration(
                  hintText: 'Search files and chats',
                  hintStyle: type(14, color: muted, weight: 400),
                  isDense: true,
                  filled: true,
                  fillColor: Colors.white,
                  contentPadding: const EdgeInsets.all(12),
                  prefixIcon: const Icon(
                    Icons.search_rounded,
                    size: 19,
                    color: muted,
                  ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide.none,
                  ),
                  suffixIcon: filter.isEmpty
                      ? null
                      : IconButton(
                          icon: const Icon(Icons.close, size: 16),
                          onPressed: () => setState(search.clear),
                        ),
                ),
              ),
              const SizedBox(height: 14),
              Expanded(
                child: ListView(
                  padding: EdgeInsets.zero,
                  children: [
                    Row(
                      children: [
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            'Documents',
                            style: type(15, weight: 700),
                          ),
                        ),
                        IconButton(
                          tooltip: 'Upload PDF',
                          onPressed: widget.busy ? null : widget.upload,
                          icon: const Icon(
                            Icons.file_upload_outlined,
                            size: 19,
                          ),
                        ),
                      ],
                    ),
                    if (docs.isEmpty)
                      Padding(
                        padding: const EdgeInsets.all(7),
                        child: Text(
                          filter.isEmpty
                              ? 'Upload your first PDF to get started.'
                              : 'No matching files.',
                          style: type(14, color: muted, weight: 400),
                        ),
                      ),
                    for (final d in docs) document(d),
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 14),
                      child: Divider(color: line, height: 1),
                    ),
                    Padding(
                      padding: const EdgeInsets.all(6),
                      child: Text('Chat history', style: type(15, weight: 700)),
                    ),
                    if (history.isEmpty)
                      Padding(
                        padding: const EdgeInsets.all(7),
                        child: Text(
                          filter.isEmpty
                              ? 'Your saved chats will appear here.'
                              : 'No matching chats.',
                          style: type(14, color: muted, weight: 400),
                        ),
                      ),
                    for (final t in history)
                      Padding(
                        padding: const EdgeInsets.only(top: 3),
                        child: TextButton(
                          style: TextButton.styleFrom(
                            backgroundColor: t['_id'] == widget.active
                                ? const Color(0xffe4e7ff)
                                : null,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                            padding: const EdgeInsets.all(12),
                          ),
                          onPressed: widget.busy ? null : () => widget.load(t),
                          child: Row(
                            spacing: 10,
                            children: [
                              const Icon(
                                Icons.chat_bubble_outline_rounded,
                                size: 16,
                                color: muted,
                              ),
                              Expanded(
                                child: Text(
                                  t['title'],
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: type(14),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              const Divider(color: line, height: 28),
              Row(
                spacing: 10,
                children: [
                  CircleAvatar(
                    backgroundColor: const Color(0xffdfdfff),
                    radius: 17,
                    child: Text(
                      widget.user.characters.first.toUpperCase(),
                      style: type(14, weight: 700, color: accent),
                    ),
                  ),
                  Expanded(
                    child: Text(
                      widget.user,
                      overflow: TextOverflow.ellipsis,
                      style: type(14, weight: 600),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Log out',
                    onPressed: widget.busy ? null : widget.logout,
                    icon: const Icon(
                      Icons.logout_rounded,
                      size: 19,
                      color: muted,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
