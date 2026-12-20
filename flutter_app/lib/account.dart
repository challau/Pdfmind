import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'api.dart';
import 'ui.dart';

class Account extends StatefulWidget {
  const Account({super.key, required this.session, required this.signup});
  final Session session;
  final bool signup;
  @override
  State<Account> createState() => _AccountState();
}

class _AccountState extends State<Account> {
  final name = TextEditingController(),
      email = TextEditingController(),
      password = TextEditingController();
  final form = GlobalKey<FormState>();
  bool busy = false, visible = false;
  String? error;
  bool get signup => widget.signup;
  @override
  void dispose() {
    name.dispose();
    email.dispose();
    password.dispose();
    super.dispose();
  }

  Future<void> submit() async {
    if (busy || !form.currentState!.validate()) return;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final result = await widget.session.api.request(
        signup ? 'auth/signup' : 'auth/login',
        method: 'POST',
        body: {
          if (signup) 'name': name.text.trim(),
          'email': email.text.trim(),
          'password': password.text,
        },
      );
      widget.session.user = result;
      if (mounted) context.go('/app');
    } on RequestError catch (e) {
      if (mounted) setState(() => error = e.message);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Widget field(
    String label,
    TextEditingController control,
    IconData icon,
    String hint,
  ) {
    final secret = control == password;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 7,
      children: [
        Text(label, style: type(14, weight: 600)),
        TextFormField(
          controller: control,
          obscureText: secret && !visible,
          autocorrect: false,
          keyboardType: control == email
              ? TextInputType.emailAddress
              : TextInputType.text,
          autofillHints: [
            secret
                ? (signup ? AutofillHints.newPassword : AutofillHints.password)
                : control == email
                ? AutofillHints.email
                : AutofillHints.name,
          ],
          textInputAction: secret ? TextInputAction.done : TextInputAction.next,
          onFieldSubmitted: secret ? (_) => submit() : null,
          style: type(16),
          validator: (value) {
            final v = value ?? '';
            if (v.trim().isEmpty) return 'Enter your ${label.toLowerCase()}.';
            if (secret && (v.length < 8 || v.length > 128)) {
              return 'Use 8 to 128 characters.';
            }
            if (control == name && v.trim().length > 60) {
              return 'Use up to 60 characters.';
            }
            if (control == email &&
                (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(v.trim()) ||
                    v.length > 254)) {
              return 'Enter a valid email.';
            }
            return null;
          },
          decoration: InputDecoration(
            hintText: hint,
            hintStyle: type(15, color: muted, weight: 400),
            prefixIcon: Icon(icon, size: 19, color: muted),
            suffixIcon: secret
                ? IconButton(
                    tooltip: visible ? 'Hide password' : 'Show password',
                    onPressed: () => setState(() => visible = !visible),
                    icon: Icon(
                      visible
                          ? Icons.visibility_off_outlined
                          : Icons.visibility_outlined,
                      size: 19,
                    ),
                  )
                : null,
            enabledBorder: OutlineInputBorder(
              borderSide: const BorderSide(color: line),
              borderRadius: BorderRadius.circular(15),
            ),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(15)),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context), mobile = size.width < 850;
    final files = widget.session.pending;
    final formCard = Container(
      constraints: const BoxConstraints(maxWidth: 452),
      padding: EdgeInsets.all(size.width < 500 ? 22 : 36),
      decoration: box(radius: 30, shadow: true),
      child: Form(
        key: form,
        child: AutofillGroup(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 19,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                signup ? 'Create account' : 'Welcome back',
                style: type(32, weight: 700),
              ),
              if (files.isNotEmpty)
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: box(color: paper, radius: 12),
                  child: Row(
                    spacing: 10,
                    children: [
                      const Icon(Icons.picture_as_pdf_outlined, color: accent),
                      Expanded(
                        child: Text(
                          '${files.length == 1 ? files.first.name : "${files.length} PDFs"} will upload after you sign in.',
                          style: type(14),
                        ),
                      ),
                      IconButton(
                        tooltip: 'Remove selection',
                        onPressed: () => setState(() {
                          files.clear();
                          widget.session.draft = '';
                        }),
                        icon: const Icon(Icons.close, size: 16),
                      ),
                    ],
                  ),
                ),
              if (signup)
                field(
                  'Full name',
                  name,
                  Icons.person_outline_rounded,
                  'Your name',
                ),
              field(
                'Email',
                email,
                Icons.mail_outline_rounded,
                'you@example.com',
              ),
              field(
                'Password',
                password,
                Icons.lock_outline_rounded,
                'At least 8 characters',
              ),
              if (error != null)
                Text(error!, style: type(14, color: Colors.red.shade800)),
              ActionButton(
                busy
                    ? 'Please wait…'
                    : signup
                    ? 'Create account'
                    : 'Log in',
                busy ? null : submit,
                icon: Icons.arrow_forward_rounded,
                trailing: true,
              ),
              Wrap(
                alignment: WrapAlignment.center,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    signup ? 'Already have an account?' : 'New to PDFMind?',
                    style: type(14, color: muted),
                  ),
                  TextButton(
                    onPressed: busy
                        ? null
                        : () => context.go(signup ? '/login' : '/signup'),
                    child: Text(signup ? 'Log in' : 'Sign up'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
    return Scaffold(
      body: Sky(
        child: SingleChildScrollView(
          child: Container(
            constraints: BoxConstraints(minHeight: size.height),
            alignment: Alignment.center,
            padding: EdgeInsets.symmetric(
              horizontal: mobile ? 16 : 52,
              vertical: 24,
            ),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1180),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Brand(small: mobile),
                      TextButton.icon(
                        onPressed: () => context.go('/'),
                        icon: const Icon(Icons.arrow_back, size: 18),
                        label: const Text('Back home'),
                      ),
                    ],
                  ),
                  ConstrainedBox(
                    constraints: BoxConstraints(
                      minHeight: (size.height - 120).clamp(0, double.infinity),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 28),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                        children: [
                          if (!mobile) ...[
                            Expanded(
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                spacing: 20,
                                children: [
                                  const Bot(218),
                                  Text(
                                    signup
                                        ? 'Meet your PDF\nassistant.'
                                        : 'Pick up where\nyou left off.',
                                    textAlign: TextAlign.center,
                                    style: type(52, weight: 700, height: 1.05),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 40),
                          ],
                          Flexible(flex: 1, child: formCard),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
