import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'api.dart';
import 'ui.dart';

class Landing extends StatefulWidget {
  const Landing({super.key, required this.session});
  final Session session;
  @override
  State<Landing> createState() => _LandingState();
}

class _LandingState extends State<Landing> {
  final sections = [GlobalKey(), GlobalKey(), GlobalKey()];
  final scroll = ScrollController();
  static const labels = ['How it works', 'Features', 'FAQ'];
  bool picking = false;
  Session get session => widget.session;
  @override
  void dispose() {
    scroll.dispose();
    super.dispose();
  }

  void jump(int i) => Scrollable.ensureVisible(
    sections[i].currentContext!,
    duration: const Duration(milliseconds: 500),
    curve: Curves.easeOutCubic,
  );
  void enter() => context.go(session.user == null ? '/signup' : '/app');

  Future<void> begin({bool sample = false}) async {
    if (picking) return;
    setState(() => picking = true);
    try {
      final List<Upload> files = sample
          ? [await example()]
          : await choosePdfs();
      if (!mounted || files.isEmpty) return;
      session.pending = files;
      session.draft = sample ? 'When does the Cedar expedition depart?' : '';
      enter();
    } catch (e) {
      if (mounted) {
        notice(
          context,
          e is RequestError ? e.message : 'Could not open the PDF. Try again.',
        );
      }
    } finally {
      if (mounted) setState(() => picking = false);
    }
  }

  Widget nav(bool tight, bool mobile) => SizedBox(
    height: mobile ? 74 : 92,
    child: Row(
      children: [
        Brand(small: mobile),
        const Spacer(),
        if (!tight) ...[
          for (int i = 0; i < labels.length; i++)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 11),
              child: TextButton(
                onPressed: () => jump(i),
                child: Text(
                  labels[i],
                  style: type(15, weight: 600, color: const Color(0xff383c59)),
                ),
              ),
            ),
          const Spacer(),
        ],
        if (session.user == null &&
            MediaQuery.sizeOf(context).width >= 360) ...[
          TextButton(
            onPressed: () => context.go('/login'),
            child: Text('Log in', style: type(mobile ? 14 : 15, weight: 600)),
          ),
          SizedBox(width: mobile ? 3 : 18),
        ],
        ActionButton(
          session.user != null
              ? 'Workspace'
              : mobile
              ? 'Sign up'
              : 'Create account',
          enter,
          compact: true,
          icon: mobile ? null : Icons.north_east_rounded,
          trailing: true,
        ),
        if (tight)
          PopupMenuButton<int>(
            tooltip: 'Menu',
            icon: const Icon(Icons.menu_rounded),
            onSelected: (i) {
              if (i < 0) {
                context.go("/login");
              } else {
                jump(i);
              }
            },
            itemBuilder: (_) => [
              if (session.user == null &&
                  MediaQuery.sizeOf(context).width < 360)
                const PopupMenuItem(value: -1, child: Text("Log in")),
              for (int i = 0; i < labels.length; i++)
                PopupMenuItem(value: i, child: Text(labels[i])),
            ],
          ),
      ],
    ),
  );
  Widget intro(bool mobile, double textSize) {
    final style = type(
      textSize,
      height: 1.02,
      weight: 700,
      spacing: -textSize * .063,
    );
    return Column(
      crossAxisAlignment: mobile
          ? CrossAxisAlignment.center
          : CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 14),
          decoration: box(
            color: const Color(0xffeeedff),
            border: const Color(0xffdedcff),
            radius: 30,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            spacing: 7,
            children: [
              const Icon(Icons.auto_awesome_rounded, color: accent, size: 16),
              Text(
                'AI-powered PDF assistant',
                style: type(13, weight: 600, color: accent),
              ),
            ],
          ),
        ),
        SizedBox(height: mobile ? 20 : 24),
        Text('Your PDFs,', style: style),
        ShaderMask(
          blendMode: BlendMode.srcIn,
          shaderCallback: (bounds) => const LinearGradient(
            colors: [Color(0xff7553eb), Color(0xff5266eb), Color(0xff327de4)],
          ).createShader(bounds),
          child: Padding(
            padding: const EdgeInsets.only(bottom: 7),
            child: Text('ready to chat.', style: style),
          ),
        ),
        const SizedBox(height: 15),
        ConstrainedBox(
          constraints: BoxConstraints(maxWidth: mobile ? 420 : 500),
          child: Text(
            'Ask questions across your documents and get clear answers linked to the exact pages.',
            textAlign: mobile ? TextAlign.center : TextAlign.left,
            style: type(
              mobile ? 16 : 19,
              height: 1.55,
              color: muted,
              weight: 400,
            ),
          ),
        ),
        SizedBox(height: mobile ? 26 : 32),
        Wrap(
          runSpacing: 10,
          spacing: 12,
          alignment: WrapAlignment.center,
          children: [
            ActionButton(
              'Upload a PDF',
              picking ? null : begin,
              icon: Icons.file_upload_outlined,
              compact: mobile,
            ),
            ActionButton(
              'Try sample PDF',
              picking ? null : () => begin(sample: true),
              light: true,
              icon: Icons.play_circle_outline_rounded,
              compact: mobile,
            ),
          ],
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final mobile = width < 820;
    final edge = width < 600
        ? 16.0
        : width < 1000
        ? 36.0
        : 64.0;
    Widget wrap(Widget child) => Padding(
      padding: EdgeInsets.symmetric(horizontal: edge),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1180),
          child: child,
        ),
      ),
    );
    const preview = _Showcase();
    return Scaffold(
      body: SelectionArea(
        child: SingleChildScrollView(
          controller: scroll,
          child: Column(
            children: [
              Sky(
                child: wrap(
                  Column(
                    children: [
                      nav(width < 940, width < 600),
                      if (mobile) ...[
                        const SizedBox(height: 36),
                        intro(true, (width * .132).clamp(37.0, 68.0)),
                        const SizedBox(height: 16),
                        ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 490),
                          child: preview,
                        ),
                      ] else
                        Padding(
                          padding: const EdgeInsets.only(top: 28, bottom: 48),
                          child: Row(
                            children: [
                              Expanded(
                                child: intro(
                                  false,
                                  ((width - 2 * edge) * .071).clamp(52.0, 84.0),
                                ),
                              ),
                              Expanded(child: preview),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              wrap(
                Column(
                  children: [
                    _Steps(key: sections[0], narrow: mobile),
                    _Features(
                      key: sections[1],
                      narrow: mobile,
                      start: (q) {
                        session.draft = q;
                        session.pending = [];
                        enter();
                      },
                    ),
                    _Faq(key: sections[2]),
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 36),
                      child: Row(
                        children: [
                          const Brand(small: true),
                          const Spacer(),
                          TextButton.icon(
                            onPressed: () => scroll.animateTo(
                              0,
                              duration: const Duration(milliseconds: 550),
                              curve: Curves.easeOutCubic,
                            ),
                            icon: const Icon(Icons.arrow_upward, size: 17),
                            label: Text(
                              'Back to top',
                              style: type(14, color: accent),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Showcase extends StatelessWidget {
  const _Showcase();

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: AspectRatio(
      aspectRatio: 590 / 526,
      child: FittedBox(
        child: SizedBox(
          width: 590,
          height: 526,
          child: Stack(
            children: [
              for (final size in [376.0, 482.0])
                Positioned(
                  left: 295 - size / 2,
                  top: 253 - size / 2,
                  child: Container(
                    width: size,
                    height: size,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: Colors.white.withValues(alpha: .72),
                        width: 1.5,
                      ),
                    ),
                  ),
                ),
              Positioned(
                left: 190,
                top: 452,
                child: Container(
                  width: 211,
                  height: 26,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(100),
                    boxShadow: const [
                      BoxShadow(
                        color: Color(0x304347aa),
                        blurRadius: 30,
                        spreadRadius: 3,
                      ),
                    ],
                  ),
                ),
              ),
              const Positioned(left: 105, top: 60, child: Bot(385)),
              const Positioned(
                left: 58,
                top: 108,
                child: TileIcon(
                  Icons.description_outlined,
                  Color(0xfffa5a54),
                  size: 66,
                ),
              ),
              const Positioned(
                right: 46,
                top: 308,
                child: TileIcon(
                  Icons.chat_bubble_outline_rounded,
                  Color(0xff446dfa),
                  size: 58,
                ),
              ),
              const Positioned(
                left: 99,
                top: 367,
                child: TileIcon(
                  Icons.bookmark_border_rounded,
                  Color(0xff9754ec),
                  size: 51,
                ),
              ),
              const Positioned(
                left: 40,
                top: 262,
                child: Icon(
                  Icons.auto_awesome_rounded,
                  color: Colors.white,
                  size: 35,
                ),
              ),
              const Positioned(
                right: 140,
                top: 35,
                child: Icon(Icons.star_rounded, color: Colors.white, size: 30),
              ),
              const Positioned(
                right: 47,
                top: 196,
                child: Icon(
                  Icons.auto_awesome_rounded,
                  color: Color(0xff8085ec),
                  size: 27,
                ),
              ),
              Positioned(
                right: 8,
                top: 84,
                child: Transform.rotate(
                  angle: .065,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 19,
                      vertical: 14,
                    ),
                    decoration: const BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.only(
                        topLeft: Radius.circular(23),
                        topRight: Radius.circular(23),
                        bottomRight: Radius.circular(23),
                        bottomLeft: Radius.circular(4),
                      ),
                      boxShadow: lift,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text('Hi, I’m Mind! ', style: type(18, weight: 700)),
                        const Icon(
                          Icons.waving_hand_rounded,
                          color: Color(0xffffae40),
                          size: 21,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

class _Steps extends StatelessWidget {
  const _Steps({super.key, required this.narrow});
  final bool narrow;
  @override
  Widget build(BuildContext context) {
    const steps = [
      (
        'Upload your PDFs',
        'Add a textbook, report or several papers to your library.',
        Icons.description_outlined,
        Color(0xfffc5549),
      ),
      (
        'Ask a question',
        'Use your own words. Follow up when you need more detail.',
        Icons.forum_outlined,
        Color(0xff4375fa),
      ),
      (
        'Check the source',
        'Open a citation to read the original passage on the page.',
        Icons.bookmark_border_rounded,
        Color(0xff9952ee),
      ),
    ];
    Widget item(int i) {
      final s = steps[i];
      return Container(
        padding: const EdgeInsets.all(26),
        decoration: box(border: line, shadow: true, radius: 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                TileIcon(s.$3, s.$4),
                const Spacer(),
                Text(
                  '0${i + 1}',
                  style: type(32, color: const Color(0xffdcdff0), weight: 700),
                ),
              ],
            ),
            const SizedBox(height: 24),
            Text(s.$1, style: type(22, spacing: -.8, weight: 700)),
            const SizedBox(height: 7),
            Text(
              s.$2,
              style: type(16, height: 1.55, color: muted, weight: 400),
            ),
          ],
        ),
      );
    }

    return Padding(
      padding: EdgeInsets.only(top: narrow ? 42 : 36, bottom: narrow ? 56 : 90),
      child: Column(
        spacing: 32,
        children: [
          Text('How it works', style: type(narrow ? 33 : 42, weight: 700)),
          if (narrow)
            Column(spacing: 15, children: List.generate(3, item))
          else
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 20,
                children: [
                  for (int i = 0; i < 3; i++) Expanded(child: item(i)),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _Features extends StatefulWidget {
  const _Features({super.key, required this.narrow, required this.start});
  final bool narrow;
  final ValueChanged<String> start;
  @override
  State<_Features> createState() => _FeaturesState();
}

class _FeaturesState extends State<_Features> {
  int active = 0;
  static const features = [
    (
      'Summarize a document',
      'Find the main ideas in a long report. Open the cited pages to check what matters to you.',
      'Summarize the main points of this document.',
      Icons.auto_awesome_rounded,
    ),
    (
      'Compare PDFs',
      'Select up to ten PDFs and ask a question across them in one conversation.',
      'How do the selected documents differ in their conclusions?',
      Icons.copy_all_rounded,
    ),
    (
      'Study a topic',
      'Ask for an explanation, then follow up with a more specific question. Return to the chat from your history.',
      'Explain the main concept in simple terms.',
      Icons.school_outlined,
    ),
  ];
  @override
  Widget build(BuildContext context) {
    final f = features[active];
    final copy = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 10,
      children: [
        Text(
          'What can I ask?',
          style: type(widget.narrow ? 29 : 38, weight: 700),
        ),
        const SizedBox(height: 6),
        for (int i = 0; i < features.length; i++)
          TextButton.icon(
            style: TextButton.styleFrom(
              padding: const EdgeInsets.all(16),
              foregroundColor: active == i ? accent : muted,
              backgroundColor: active == i ? Colors.white : null,
            ),
            onPressed: () => setState(() => active = i),
            icon: Icon(features[i].$4, size: 20),
            label: Text(
              features[i].$1,
              style: type(16, weight: 600, color: active == i ? accent : muted),
            ),
          ),
      ],
    );
    final question = Container(
      width: double.infinity,
      padding: EdgeInsets.all(widget.narrow ? 22 : 34),
      decoration: box(shadow: true, radius: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 19,
        children: [
          Text(
            '“${f.$3}”',
            style: type(widget.narrow ? 22 : 26, weight: 600, spacing: -.8),
          ),
          Text(f.$2, style: type(16, height: 1.55, color: muted)),
          ActionButton(
            'Try this question',
            () => widget.start(f.$3),
            compact: true,
            icon: Icons.arrow_forward,
            trailing: true,
          ),
        ],
      ),
    );
    return Container(
      decoration: box(color: paper, border: line, radius: 32),
      padding: EdgeInsets.all(widget.narrow ? 20 : 46),
      child: widget.narrow
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 20,
              children: [copy, question],
            )
          : Row(
              spacing: 22,
              children: [
                Expanded(flex: 4, child: copy),
                Expanded(flex: 6, child: question),
              ],
            ),
    );
  }
}

class _Faq extends StatelessWidget {
  const _Faq({super.key});
  static const answers = {
    'Which PDFs can I upload?': 'Upload text-based PDFs up to 20 MB and 500 pages each. For scans, run OCR first. Unlock password-protected files before uploading.',
    'How does PDFMind find answers?': 'It searches small passages of your selected PDFs by meaning and gives the most relevant ones to an AI model. Click a citation to check the passage yourself.',
    'Where are my files and chats stored?': 'PDFMind stores your PDFs and chat history in MongoDB and searchable passages in Qdrant. The default model runs locally. If OpenAI is configured, excerpts, recent history and questions are sent to OpenAI.',
    'Can I delete my documents?': 'Yes. In your library, open the file menu and choose Delete. This also removes indexed passages and all chats that reference that PDF.',
  };
  @override
  Widget build(BuildContext context) => Container(
    constraints: const BoxConstraints(maxWidth: 810),
    padding: const EdgeInsets.symmetric(vertical: 72),
    child: Column(
      children: [
        Text(
          'Frequently asked questions',
          textAlign: TextAlign.center,
          style: type(
            MediaQuery.sizeOf(context).width < 650 ? 30 : 40,
            weight: 700,
          ),
        ),
        const SizedBox(height: 24),
        for (final pair in answers.entries) ...[
          const Divider(color: line),
          ExpansionTile(
            tilePadding: const EdgeInsets.symmetric(horizontal: 6),
            shape: const Border(),
            title: Text(pair.key, style: type(17, weight: 600)),
            childrenPadding: const EdgeInsets.fromLTRB(6, 0, 12, 16),
            children: [
              Text(
                pair.value,
                style: type(16, color: muted, height: 1.6, weight: 400),
              ),
            ],
          ),
        ],
        const Divider(color: line),
      ],
    ),
  );
}
