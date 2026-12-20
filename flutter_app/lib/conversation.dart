import 'package:flutter/services.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:material_ui/material_ui.dart';

import 'api.dart';
import 'ui.dart';
import 'reader.dart';

class Conversation extends StatelessWidget {
  const Conversation({
    super.key,
    required this.turns,
    required this.pending,
    required this.open,
    required this.scroll,
  });
  final List<Json> turns;
  final String pending;
  final ValueChanged<Source> open;
  final ScrollController scroll;
  Widget message(Json turn) {
    final String answer = turn['answer'] ?? '';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Align(
          alignment: Alignment.centerRight,
          child: FractionallySizedBox(
            widthFactor: .88,
            alignment: Alignment.centerRight,
            child: Align(
              alignment: Alignment.centerRight,
              child: Container(
                margin: const EdgeInsets.only(top: 20, bottom: 20),
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 14,
                ),
                decoration: box(color: ink, radius: 21),
                child: SelectableText(
                  turn['question'],
                  style: type(16, color: Colors.white, height: 1.5),
                ),
              ),
            ),
          ),
        ),
        if (answer.isEmpty)
          const Row(
            spacing: 12,
            children: [
              SizedBox.square(
                dimension: 19,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
              Text('Reading your PDFs…'),
            ],
          )
        else
          Container(
            margin: const EdgeInsets.only(bottom: 10),
            decoration: box(border: line, shadow: true, radius: 22),
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Mark(size: 23),
                    const SizedBox(width: 6),
                    Text('PDFMind', style: type(14, weight: 700)),
                    const Spacer(),
                    Builder(
                      builder: (context) => IconButton(
                        tooltip: 'Copy answer',
                        icon: const Icon(
                          Icons.copy_rounded,
                          size: 17,
                          color: muted,
                        ),
                        onPressed: () async {
                          await Clipboard.setData(ClipboardData(text: answer));
                          if (context.mounted) {
                            notice(context, 'Answer copied.');
                          }
                        },
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 5),
                MarkdownBody(
                  data: answer,
                  selectable: true,
                  shrinkWrap: true,
                  imageBuilder: (_, _, _) => const SizedBox.shrink(),
                  styleSheet: MarkdownStyleSheet(
                    p: type(16, weight: 400, height: 1.6),
                    a: type(16),
                    strong: type(16, weight: 700),
                    listBullet: type(16),
                    code: type(14, color: accent),
                  ),
                ),
                if ((turn['citations'] as List).isNotEmpty) ...[
                  const SizedBox(height: 15),
                  Wrap(
                    runSpacing: 7,
                    spacing: 7,
                    children: [
                      for (final source in turn['citations'])
                        TextButton(
                          style: TextButton.styleFrom(
                            backgroundColor: soft,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 10,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          onPressed: () => open((
                            id: source['documentId'],
                            name: source['filename'],
                            page: source['page'],
                            quote: source['quote'],
                          )),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            spacing: 6,
                            children: [
                              const Icon(
                                Icons.description_outlined,
                                size: 16,
                                color: accent,
                              ),
                              Flexible(
                                child: Text(
                                  source['filename'],
                                  overflow: TextOverflow.ellipsis,
                                  style: type(13, color: accent, weight: 600),
                                ),
                              ),
                              Text(
                                '· Page ${source["page"]}',
                                style: type(13, color: accent, weight: 600),
                              ),
                              const Icon(
                                Icons.north_east_rounded,
                                size: 14,
                                color: accent,
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ],
              ],
            ),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) => ListView.builder(
    controller: scroll,
    padding: const EdgeInsets.only(bottom: 24),
    itemCount: turns.length + (pending.isEmpty ? 0 : 1),
    itemBuilder: (_, i) =>
        message(i < turns.length ? turns[i] : {'question': pending}),
  );
}

class Composer extends StatelessWidget {
  const Composer({
    super.key,
    required this.question,
    required this.focus,
    required this.send,
    required this.upload,
    required this.busy,
  });
  final TextEditingController question;
  final FocusNode focus;
  final VoidCallback send, upload;
  final bool busy;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(9),
    decoration: box(radius: 28, border: line, shadow: true),
    child: Row(
      spacing: 7,
      children: [
        IconButton(
          tooltip: 'Attach PDF',
          onPressed: busy ? null : upload,
          icon: const Icon(Icons.attach_file_rounded, size: 21),
        ),
        Expanded(
          child: Focus(
            onKeyEvent: (node, event) {
              if (event.logicalKey == LogicalKeyboardKey.enter &&
                  !HardwareKeyboard.instance.isShiftPressed &&
                  !question.value.composing.isValid) {
                if (event is KeyDownEvent && !busy) send();
                return KeyEventResult.handled;
              }
              return KeyEventResult.ignored;
            },
            child: TextField(
              controller: question,
              focusNode: focus,
              minLines: 1,
              maxLines: 5,
              maxLength: 1500,
              textInputAction: TextInputAction.newline,
              style: type(16),
              decoration: InputDecoration(
                border: InputBorder.none,
                hintText: 'Ask about your PDFs…',
                counterText: '',
                hintStyle: type(15, color: muted, weight: 400),
              ),
            ),
          ),
        ),
        IconButton.filled(
          tooltip: 'Send question',
          style: IconButton.styleFrom(
            backgroundColor: ink,
            foregroundColor: Colors.white,
          ),
          onPressed: busy ? null : send,
          icon: busy
              ? const SizedBox.square(
                  dimension: 19,
                  child: CircularProgressIndicator(
                    color: Colors.white,
                    strokeWidth: 2,
                  ),
                )
              : const Icon(Icons.arrow_upward_rounded, size: 23),
        ),
      ],
    ),
  );
}
