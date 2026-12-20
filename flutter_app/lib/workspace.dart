import 'dart:async';

import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'api.dart';
import 'ui.dart';
import 'reader.dart';
import 'library.dart';
import 'conversation.dart';

class Workspace extends StatefulWidget {
  const Workspace({super.key, required this.session});
  final Session session;
  @override
  State<Workspace> createState() => _WorkspaceState();
}

class _WorkspaceState extends State<Workspace> {
  final scaffold = GlobalKey<ScaffoldState>();
  final focus = FocusNode();
  final question = TextEditingController();
  final scroll = ScrollController();
  final selected = <String>{};
  List<Json> docs = [], history = [], turns = [];
  String? thread, error;
  String pending = '';
  bool busy = false, loading = true, collapsed = false;
  Source? source;
  Timer? timer;
  int refreshVersion = 0;
  Session get session => widget.session;
  Api get api => session.api;
  List<Json> get chosen =>
      docs.where((d) => selected.contains(d['_id'])).toList();
  bool get ready =>
      selected.isNotEmpty &&
      chosen.length == selected.length &&
      chosen.every((d) => d['status'] == 'ready');
  @override
  void initState() {
    super.initState();
    question.text = session.draft;
    session.draft = '';
    final files = session.pending;
    session.pending = [];
    run(() async {
      await refresh();
      if (files.isNotEmpty) {
        await upload(files);
      }
    });
  }

  @override
  void dispose() {
    timer?.cancel();
    scroll.dispose();
    question.dispose();
    focus.dispose();
    super.dispose();
  }

  // Serialize mutations, and let the indexing poll refresh the file list in between.
  Future<void> run(Future<void> Function() action) async {
    if (busy) return;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await action();
    } catch (e) {
      handleError(e);
    } finally {
      if (mounted) {
        setState(() {
          busy = false;
          loading = false;
        });
      }
    }
  }

  void handleError(Object e) {
    if (!mounted) return;
    if (e is RequestError && e.status == 401) {
      session.clear();
      context.go('/login');
      return;
    }
    closeDrawer();
    setState(
      () => error = e is RequestError
          ? e.message
          : 'Something went wrong. Please try again.',
    );
  }

  Future<void> refresh({bool onlyDocs = false}) async {
    timer?.cancel();
    final version = ++refreshVersion;
    final files = await api.list('documents');
    final chats = onlyDocs ? history : await api.list('conversations');
    if (!mounted || version != refreshVersion) return;
    setState(() {
      docs = files;
      history = chats;
      selected.removeWhere((id) => !docs.any((d) => d['_id'] == id));
      if (!onlyDocs &&
          thread != null &&
          !history.any((t) => t['_id'] == thread)) {
        reset();
      }
    });
    if (files.any((d) => d['status'] == 'processing')) {
      timer = Timer(const Duration(milliseconds: 850), () {
        if (mounted) refresh(onlyDocs: true).catchError(handleError);
      });
    }
  }

  void closeDrawer() {
    if (scaffold.currentState?.isDrawerOpen ?? false) {
      scaffold.currentState!.closeDrawer();
    }
  }

  void library() {
    if (scaffold.currentState!.hasDrawer) {
      scaffold.currentState!.openDrawer();
    } else {
      setState(() => collapsed = false);
    }
  }

  Future<void> chooseSources() async {
    if (docs.isEmpty) {
      pick();
      return;
    }
    final ids = selected.toSet();
    final files = docs.where((d) => d['status'] == 'ready').toList();
    if (files.isEmpty) {
      library();
      return;
    }
    final accepted = await showDialog<bool>(
      context: context,
      builder: (dialog) => StatefulBuilder(
        builder: (ctx, update) => AlertDialog(
          title: Text('Select PDFs', style: type(24, weight: 700)),
          backgroundColor: Colors.white,
          content: SizedBox(
            width: 400,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Choose up to ten PDFs. Changing the selection starts a new chat.',
                    style: type(14, color: muted),
                  ),
                  const SizedBox(height: 12),
                  for (final d in files)
                    CheckboxListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(d['filename'], style: type(15)),
                      value: ids.contains(d['_id']),
                      onChanged: ids.length >= 10 && !ids.contains(d['_id'])
                          ? null
                          : (checked) => update(() {
                              if (checked == true) {
                                ids.add(d['_id']);
                              } else {
                                ids.remove(d['_id']);
                              }
                            }),
                    ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialog, false),
              child: const Text('Cancel'),
            ),
            ActionButton(
              'Use PDFs',
              ids.isEmpty ? null : () => Navigator.pop(dialog, true),
              compact: true,
            ),
          ],
        ),
      ),
    );
    if (accepted == true &&
        mounted &&
        (ids.length != selected.length || !ids.containsAll(selected))) {
      setState(() {
        reset();
        selected
          ..clear()
          ..addAll(ids);
      });
    }
  }

  void reset() {
    thread = null;
    turns = [];
    source = null;
    pending = '';
    error = null;
  }

  void select(Json d) {
    final id = d['_id'] as String;
    if (selected.length == 10 && !selected.contains(id)) {
      notice(context, 'Select up to ten documents.');
      return;
    }
    setState(() {
      reset();
      if (!selected.remove(id)) selected.add(id);
    });
  }

  void open(Source s) {
    closeDrawer();
    setState(() => source = s);
  }

  void preview(Json d) =>
      open((id: d['_id'], name: d['filename'], page: 1, quote: ''));
  Future<void> upload(List<Upload> files) async {
    if (files.isEmpty) return;
    closeDrawer();
    setState(() {
      reset();
      selected.clear();
    });
    for (final file in files) {
      final doc = await api.upload(file);
      if (!mounted) return;
      setState(() {
        selected.add(doc['_id']);
        docs = [doc, ...docs.where((d) => d['_id'] != doc['_id'])];
      });
      await refresh(onlyDocs: true);
    }
  }

  void pick() => run(() async {
    final files = await choosePdfs();
    if (mounted) await upload(files);
  });
  void scrollDown() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (scroll.hasClients) scroll.jumpTo(scroll.position.maxScrollExtent);
    });
  }

  void load(Json entry) => run(() async {
    closeDrawer();
    final Json item = await api.request('conversations/${entry["_id"]}');
    if (!mounted) return;
    setState(() {
      reset();
      thread = item['_id'];
      turns = (item['turns'] as List).cast<Json>();
      selected
        ..clear()
        ..addAll((item['documentIds'] as List).cast<String>());
      question.clear();
    });
    scrollDown();
  });
  void send() {
    if (!ready) {
      if (docs.isEmpty) {
        pick();
        return;
      }
      chooseSources();
      return;
    }
    final text = question.text.trim();
    if (text.isEmpty) {
      focus.requestFocus();
      return;
    }
    run(() async {
      question.clear();
      setState(() => pending = text);
      scrollDown();
      try {
        final Json turn = await api.request(
          'chat',
          method: 'POST',
          body: {
            'documentIds': selected.toList(),
            'question': text,
            if (thread != null) 'conversationId': thread,
          },
        );
        if (!mounted) return;
        setState(() {
          thread = turn['conversationId'];
          turns = [...turns, turn];
          pending = '';
        });
        scrollDown();
      } catch (_) {
        if (mounted) {
          if (question.text.isEmpty) {
            question.text = text;
          }
          setState(() => pending = '');
        }
        rethrow;
      }
      if (mounted) {
        await refresh();
      }
    });
  }

  void remove(Json d) async {
    if (!await confirm(
          context,
          'Delete PDF?',
          'This removes ${d["filename"]}, its indexed passages and every chat that used it.',
          'Delete',
        ) ||
        !mounted) {
      return;
    }
    run(() async {
      try {
        await api.request('documents/${d["_id"]}', method: 'DELETE');
        if (!mounted) return;
        if (selected.contains(d['_id'])) reset();
        if (source?.id == d['_id']) source = null;
      } finally {
        await refresh();
      }
    });
  }

  void deleteChat() async {
    if (!await confirm(
          context,
          'Reset conversation?',
          'This permanently deletes this chat. Your PDFs will stay in the library.',
          'Reset',
        ) ||
        !mounted) {
      return;
    }
    run(() async {
      await api.request('conversations/$thread', method: 'DELETE');
      if (!mounted) return;
      setState(() {
        reset();
        question.clear();
      });
      await refresh();
    });
  }

  void logout() async {
    if (!await confirm(
          context,
          'Log out?',
          session.user!['email'],
          'Log out',
        ) ||
        !mounted) {
      return;
    }
    run(() async {
      await api.request('auth/logout', method: 'POST');
      if (mounted) {
        session.clear();
        context.go('/');
      }
    });
  }

  Widget sidebar() => Library(
    docs: docs,
    threads: history,
    selected: selected,
    active: thread,
    user: session.user!['name'],
    busy: busy,
    newChat: () {
      closeDrawer();
      setState(() {
        reset();
        question.clear();
      });
      focus.requestFocus();
    },
    upload: pick,
    logout: logout,
    select: select,
    preview: preview,
    remove: remove,
    load: load,
    retry: (d) => run(() async {
      await api.request('documents/${d["_id"]}/retry', method: 'POST');
      await refresh();
    }),
  );
  Widget empty(bool small) {
    final processing = chosen
        .where((d) => d['status'] == 'processing')
        .toList();
    final failed = chosen.any((d) => d['status'] == 'failed');
    final name = (session.user!['name'] as String).split(' ').first;
    final title = ready
        ? 'Ask about your PDFs'
        : processing.isNotEmpty
        ? 'Indexing your PDFs…'
        : failed
        ? 'Check your upload'
        : docs.isEmpty
        ? 'Let’s chat with a PDF.'
        : 'Choose a PDF to chat.';
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(vertical: 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Bot(small ? 109 : 153),
            const SizedBox(height: 21),
            Text(
              'Hi $name,',
              style: type(small ? 22 : 28, color: muted),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            Text(
              title,
              textAlign: TextAlign.center,
              style: type(small ? 31 : 42, weight: 700, height: 1.18),
            ),
            const SizedBox(height: 15),
            Text(
              ready
                  ? 'Ask a question or start with a suggestion below.'
                  : processing.isNotEmpty
                  ? 'Preparing searchable passages for your chat.'
                  : failed
                  ? 'Open the library to see the file error and retry.'
                  : docs.isEmpty
                  ? 'Upload a text-based PDF up to 20 MB.'
                  : 'Select up to ten documents from your library.',
              textAlign: TextAlign.center,
              style: type(16, color: muted, weight: 400),
            ),
            const SizedBox(height: 24),
            if (ready)
              Wrap(
                alignment: WrapAlignment.center,
                spacing: 10,
                runSpacing: 10,
                children: [
                  for (final q in [
                    'Summarize the main points',
                    'What are the key findings?',
                  ])
                    ActionButton(
                      q,
                      () {
                        question.text = q;
                        focus.requestFocus();
                      },
                      compact: true,
                      light: true,
                    ),
                ],
              )
            else if (processing.isNotEmpty)
              for (final d in processing)
                Container(
                  constraints: const BoxConstraints(maxWidth: 360),
                  padding: const EdgeInsets.symmetric(vertical: 7),
                  child: Column(
                    spacing: 6,
                    children: [
                      Text(
                        '${d["filename"]} · ${d["progress"]}%',
                        style: type(14),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      LinearProgressIndicator(value: d['progress'] / 100),
                    ],
                  ),
                )
            else
              ActionButton(
                docs.isEmpty
                    ? 'Upload a PDF'
                    : failed
                    ? 'Open library'
                    : 'Choose PDFs',
                busy
                    ? null
                    : docs.isEmpty
                    ? pick
                    : failed
                    ? library
                    : chooseSources,
                icon: docs.isEmpty
                    ? Icons.file_upload_outlined
                    : Icons.folder_open_rounded,
              ),
          ],
        ),
      ),
    );
  }

  Widget chat(bool drawer) {
    final title = chosen.isEmpty
        ? 'Select PDFs'
        : chosen.length == 1
        ? chosen.first['filename'] as String
        : '${chosen.length} PDFs selected';
    return LayoutBuilder(
      builder: (_, bounds) {
        final small = bounds.maxWidth < 600;
        return Sky(
          child: SafeArea(
            child: Column(
              children: [
                Padding(
                  padding: EdgeInsets.fromLTRB(
                    small ? 6 : 18,
                    14,
                    small ? 6 : 18,
                    14,
                  ),
                  child: Row(
                    children: [
                      IconButton(
                        tooltip: drawer ? 'Open library' : 'Toggle library',
                        onPressed: drawer
                            ? library
                            : () => setState(() => collapsed = !collapsed),
                        icon: Icon(
                          drawer
                              ? Icons.menu_rounded
                              : Icons.view_sidebar_outlined,
                          size: 21,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: TextButton(
                            style: TextButton.styleFrom(
                              backgroundColor: Colors.white,
                            ),
                            onPressed: busy ? null : chooseSources,
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              spacing: 8,
                              children: [
                                Flexible(
                                  child: Text(
                                    title,
                                    style: type(14, weight: 600),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                                const Icon(
                                  Icons.expand_more_rounded,
                                  color: ink,
                                  size: 17,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      if (chosen.isNotEmpty)
                        IconButton(
                          tooltip: 'View PDF',
                          onPressed: () => preview(chosen.first),
                          icon: const Icon(Icons.menu_book_rounded, size: 21),
                        ),
                      IconButton(
                        tooltip: 'Upload PDF',
                        onPressed: busy ? null : pick,
                        icon: const Icon(Icons.file_upload_outlined, size: 22),
                      ),
                      if (thread != null)
                        IconButton(
                          tooltip: 'Reset conversation',
                          onPressed: busy ? null : deleteChat,
                          icon: const Icon(Icons.restart_alt_rounded, size: 22),
                        ),
                    ],
                  ),
                ),
                Expanded(
                  child: Container(
                    width: double.infinity,
                    constraints: const BoxConstraints(maxWidth: 800),
                    padding: EdgeInsets.symmetric(horizontal: small ? 12 : 26),
                    child: Column(
                      children: [
                        Expanded(
                          child: loading
                              ? const Center(child: CircularProgressIndicator())
                              : turns.isEmpty && pending.isEmpty
                              ? empty(small)
                              : Conversation(
                                  turns: turns,
                                  pending: pending,
                                  open: open,
                                  scroll: scroll,
                                ),
                        ),
                        if (error != null)
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  error!,
                                  style: type(14, color: Colors.red.shade800),
                                ),
                              ),
                              TextButton(
                                onPressed: busy
                                    ? null
                                    : () => run(() => refresh()),
                                child: const Text('Refresh'),
                              ),
                            ],
                          ),
                        Composer(
                          question: question,
                          focus: focus,
                          send: send,
                          upload: pick,
                          busy: busy,
                        ),
                        Padding(
                          padding: EdgeInsets.symmetric(
                            vertical: small ? 9 : 15,
                          ),
                          child: Text(
                            'Check important answers against the cited pages.',
                            style: type(12, color: muted, weight: 400),
                            textAlign: TextAlign.center,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    if (session.user == null) return const SizedBox.shrink();
    final width = MediaQuery.sizeOf(context).width;
    final drawer = width < 940 || (source != null && width < 1320);
    final overlay = source != null && width < 930;
    final reader = source == null
        ? null
        : Reader(
            key: ValueKey(source),
            source: source!,
            close: () => setState(() => source = null),
          );
    return Scaffold(
      key: scaffold,
      drawer: drawer ? Drawer(width: 302, child: sidebar()) : null,
      body: Stack(
        children: [
          Row(
            children: [
              if (!drawer && !collapsed) SizedBox(width: 282, child: sidebar()),
              Expanded(child: chat(drawer)),
              if (reader != null && !overlay) Expanded(child: reader),
            ],
          ),
          if (overlay) Positioned.fill(child: reader!),
        ],
      ),
    );
  }
}
