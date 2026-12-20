import 'dart:js_interop';
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import 'ui.dart';

@JS('openReader')
external JSPromise<_Pdf> _open(JSString id);

extension type _Pdf(JSObject _) implements JSObject {
  external int get pages;
  external void close();
  external JSPromise<JSUint8Array> render(int page);
}

typedef Source = ({String id, String name, int page, String quote});

class Reader extends StatefulWidget {
  final Source source;
  final VoidCallback close;
  const Reader({super.key, required this.source, required this.close});
  @override
  State<Reader> createState() => _ReaderState();
}

class _ReaderState extends State<Reader> {
  _Pdf? document;
  late int page = widget.source.page;
  double scale = 1;
  late final number = TextEditingController(text: '$page');
  late Future<Uint8List> image = load();
  final vertical = ScrollController(), horizontal = ScrollController();

  Future<Uint8List> load() async {
    if (document == null) {
      final pdf = await _open(widget.source.id.toJS).toDart;
      if (!mounted) {
        pdf.close();
        return Uint8List(0);
      }
      document = pdf;
      setState(() {});
    }
    return (await document!.render(page).toDart).toDart;
  }

  void jump(int next) {
    if (document == null || next < 1 || next > document!.pages) {
      number.text = '$page';
      return;
    }
    setState(() {
      page = next;
      number.text = '$page';
      image = load();
    });
  }

  @override
  void dispose() {
    document?.close();
    number.dispose();
    horizontal.dispose();
    vertical.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final source = widget.source;
    final count = document?.pages ?? 0;
    return Material(
      color: Colors.white,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 10, 8, 10),
            child: Row(
              spacing: 10,
              children: [
                const Icon(
                  Icons.picture_as_pdf_outlined,
                  color: Color(0xffe85358),
                  size: 20,
                ),
                Expanded(
                  child: Text(
                    source.name,
                    overflow: TextOverflow.ellipsis,
                    style: type(16, weight: 700),
                  ),
                ),
                IconButton(
                  tooltip: 'Close PDF',
                  onPressed: widget.close,
                  icon: const Icon(Icons.close_rounded),
                ),
              ],
            ),
          ),
          const Divider(height: 1, color: line),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    tooltip: 'Previous page',
                    onPressed: page > 1 ? () => jump(page - 1) : null,
                    icon: const Icon(Icons.chevron_left_rounded),
                  ),
                  SizedBox(
                    width: 50,
                    child: TextField(
                      controller: number,
                      keyboardType: TextInputType.number,
                      textAlign: TextAlign.center,
                      onSubmitted: (v) => jump(int.tryParse(v) ?? page),
                      style: type(14),
                      decoration: InputDecoration(
                        isDense: true,
                        contentPadding: const EdgeInsets.all(8),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(9),
                        ),
                        hintText: 'Page',
                      ),
                    ),
                  ),
                  Text('  /  ${count == 0 ? "…" : count}', style: type(14)),
                  IconButton(
                    tooltip: 'Next page',
                    onPressed: page < count ? () => jump(page + 1) : null,
                    icon: const Icon(Icons.chevron_right_rounded),
                  ),
                  const SizedBox(width: 12),
                  IconButton(
                    tooltip: 'Zoom out',
                    onPressed: scale > .5
                        ? () => setState(() => scale -= .25)
                        : null,
                    icon: const Icon(Icons.remove, size: 20),
                  ),
                  TextButton(
                    onPressed: () => setState(() => scale = 1),
                    child: Text('${(scale * 100).round()}%', style: type(14)),
                  ),
                  IconButton(
                    tooltip: 'Zoom in',
                    onPressed: scale < 3
                        ? () => setState(() => scale += .25)
                        : null,
                    icon: const Icon(Icons.add, size: 20),
                  ),
                ],
              ),
            ),
          ),
          if (source.quote.isNotEmpty)
            Container(
              color: soft,
              padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 10),
              child: Row(
                children: [
                  TextButton(
                    onPressed: () => jump(source.page),
                    child: Text(
                      'Page ${source.page}',
                      style: type(13, weight: 700, color: accent),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxHeight: 85),
                      child: SingleChildScrollView(
                        primary: false,
                        child: SelectableText(
                          '“${source.quote}”',
                          style: type(14, color: const Color(0xff424672)),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          Expanded(
            child: ColoredBox(
              color: const Color(0xffe8ebf5),
              child: FutureBuilder(
                future: image,
                builder: (_, result) {
                  if (result.hasError) {
                    return Center(
                      child: ActionButton(
                        'Retry page',
                        () => setState(() => image = load()),
                        compact: true,
                      ),
                    );
                  }
                  if (result.connectionState != ConnectionState.done) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  return LayoutBuilder(
                    builder: (_, bounds) => Scrollbar(
                      controller: horizontal,
                      thumbVisibility: scale > 1,
                      notificationPredicate: (n) =>
                          n.metrics.axis == Axis.horizontal,
                      child: SingleChildScrollView(
                        controller: vertical,
                        child: SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          controller: horizontal,
                          child: Container(
                            alignment: Alignment.topCenter,
                            constraints: BoxConstraints(
                              minWidth: bounds.maxWidth,
                            ),
                            padding: const EdgeInsets.all(10),
                            child: Image.memory(
                              result.data!,
                              filterQuality: FilterQuality.medium,
                              width: (bounds.maxWidth - 20) * scale,
                              semanticLabel: '${source.name}, page $page',
                            ),
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }
}
