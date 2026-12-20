import 'package:flutter_web_plugins/url_strategy.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'api.dart';
import 'ui.dart';
import 'landing.dart';
import 'account.dart';
import 'workspace.dart';

void main() {
  usePathUrlStrategy();
  runApp(const PdfMind());
}

class PdfMind extends StatefulWidget {
  const PdfMind({super.key});
  @override
  State<PdfMind> createState() => _PdfMindState();
}

class _PdfMindState extends State<PdfMind> {
  final initialPath = Uri.base.path;
  final session = Session();
  late Future<void> restore = session.restore();
  late final router = GoRouter(
    initialLocation: initialPath,
    overridePlatformDefaultLocation: true,
    routes: [
      GoRoute(
        path: '/',
        builder: (_, _) => Landing(session: session),
      ),
      for (final page in ['signup', 'login'])
        GoRoute(
          path: '/$page',
          redirect: (_, _) => session.user == null ? null : '/app',
          builder: (_, _) => Account(
            session: session,
            signup: page == 'signup',
            key: ValueKey(page),
          ),
        ),
      GoRoute(
        path: '/app',
        redirect: (_, _) => session.user == null ? '/login' : null,
        builder: (_, _) => Workspace(session: session),
      ),
    ],
    onException: (_, _, router) => router.go('/'),
  );
  @override
  Widget build(BuildContext context) {
    final theme = ThemeData(
      fontFamily: 'DM Sans',
      colorScheme: ColorScheme.fromSeed(seedColor: accent),
      scaffoldBackgroundColor: Colors.white,
      splashFactory: NoSplash.splashFactory,
      iconTheme: const IconThemeData(color: ink),
      tooltipTheme: const TooltipThemeData(
        waitDuration: Duration(milliseconds: 450),
      ),
    );
    return FutureBuilder(
      future: restore,
      builder: (_, snapshot) {
        if (snapshot.connectionState != ConnectionState.done ||
            snapshot.hasError) {
          return MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: theme,
            home: Scaffold(
              body: Center(
                child: snapshot.hasError
                    ? Column(
                        mainAxisSize: MainAxisSize.min,
                        spacing: 18,
                        children: [
                          const Mark(),
                          const Text('The PDFMind API is unavailable.'),
                          ActionButton(
                            'Try again',
                            () => setState(() => restore = session.restore()),
                          ),
                        ],
                      )
                    : const CircularProgressIndicator(),
              ),
            ),
          );
        }
        return MaterialApp.router(
          title: 'PDFMind · Chat with your PDFs',
          theme: theme,
          debugShowCheckedModeBanner: false,
          routerConfig: router,
        );
      },
    );
  }
}
