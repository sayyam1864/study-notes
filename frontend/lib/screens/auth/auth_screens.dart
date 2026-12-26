import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/api_client.dart';
import '../../state/auth_provider.dart';
import '../../theme/app_theme.dart';
import '../../ui.dart';
import '../../widgets/buttons.dart';
import '../../widgets/glass.dart';

final _emailRe = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

String? _validateEmail(String? v) {
  if (v == null || v.trim().isEmpty) return 'Enter your email address.';
  if (!_emailRe.hasMatch(v.trim())) return "That doesn't look like a valid email.";
  return null;
}

/// Split layout: brand story on the left (wide screens), form card on the right.
class _AuthLayout extends StatelessWidget {
  const _AuthLayout({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= 960;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 32),
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: wide ? 1080 : 460),
              child: wide
                  ? Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        const Expanded(child: _Hero()),
                        const SizedBox(width: 56),
                        SizedBox(width: 440, child: child),
                      ],
                    )
                  : Column(children: [const _Logo(center: true), const SizedBox(height: 28), child]),
            ),
          ),
        ),
      ),
    );
  }
}

class _Logo extends StatelessWidget {
  const _Logo({this.center = false});

  final bool center;

  @override
  Widget build(BuildContext context) {
    final a = context.aurora;
    return Row(
      mainAxisAlignment: center ? MainAxisAlignment.center : MainAxisAlignment.start,
      children: [
        Container(
          width: 48,
          height: 48,
          decoration: BoxDecoration(
            gradient: a.accentGradient,
            borderRadius: BorderRadius.circular(14),
            boxShadow:
                a.highContrast ? null : [BoxShadow(color: a.accent.withValues(alpha: 0.5), blurRadius: 24, offset: const Offset(0, 8))],
          ),
          child: Icon(Icons.auto_stories_rounded, color: a.onAccent, size: 26),
        ),
        const SizedBox(width: 14),
        Text('Study Notes', style: Theme.of(context).textTheme.headlineSmall),
      ],
    );
  }
}

class _Hero extends StatelessWidget {
  const _Hero();

  @override
  Widget build(BuildContext context) {
    final a = context.aurora;
    final text = Theme.of(context).textTheme;
    Widget feature(IconData icon, String title, String body) => Padding(
          padding: const EdgeInsets.only(bottom: 18),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: a.glass,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: a.glassBorder),
                ),
                child: Icon(icon, color: a.accent2, size: 22),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: text.titleMedium),
                    const SizedBox(height: 2),
                    Text(body, style: text.bodyMedium),
                  ],
                ),
              ),
            ],
          ),
        );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const _Logo(),
        const SizedBox(height: 40),
        ShaderMask(
          shaderCallback: (r) => LinearGradient(colors: [a.textPrimary, a.accent2]).createShader(r),
          child: Text('Your semester,\nbeautifully organised.',
              style: text.displaySmall?.copyWith(color: Colors.white, fontSize: 44, height: 1.1)),
        ),
        const SizedBox(height: 18),
        Text('Write rich notes, file them by subject, attach slides and diagrams, and share them with classmates.',
            style: text.bodyLarge?.copyWith(color: a.textSecondary)),
        const SizedBox(height: 36),
        feature(Icons.format_paint_rounded, 'A real writing tool', 'Headings, fonts, colours, lists, checklists and code blocks.'),
        feature(Icons.folder_special_rounded, 'Subjects', 'Colour-coded notebooks for every course you take.'),
        feature(Icons.accessibility_new_rounded, 'Built for everyone', 'Text sizing, high contrast and colour-blind friendly palettes.'),
      ],
    );
  }
}

class _Card extends StatelessWidget {
  const _Card({required this.title, required this.subtitle, required this.child});

  final String title;
  final String subtitle;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return GlassPanel(
      blur: true,
      strong: true,
      radius: 28,
      padding: const EdgeInsets.fromLTRB(28, 30, 28, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(header: true, child: Text(title, style: text.headlineMedium)),
          const SizedBox(height: 6),
          Text(subtitle, style: text.bodyMedium),
          const SizedBox(height: 26),
          child,
        ],
      ),
    );
  }
}

class _ErrorBanner extends StatelessWidget {
  const _ErrorBanner(this.message);

  final String message;

  @override
  Widget build(BuildContext context) {
    final a = context.aurora;
    return Semantics(
      liveRegion: true,
      child: Container(
        margin: const EdgeInsets.only(bottom: 18),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: a.danger.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: a.danger.withValues(alpha: 0.45)),
        ),
        child: Row(
          children: [
            Icon(Icons.error_outline_rounded, color: a.danger, size: 20),
            const SizedBox(width: 10),
            Expanded(child: Text(message, style: TextStyle(color: a.textPrimary))),
          ],
        ),
      ),
    );
  }
}

class _PasswordField extends StatefulWidget {
  const _PasswordField({
    required this.controller,
    required this.label,
    required this.validator,
    this.onSubmitted,
    this.action = TextInputAction.done,
    this.autofill = AutofillHints.password,
    this.onChanged,
  });

  final TextEditingController controller;
  final String label;
  final FormFieldValidator<String> validator;
  final VoidCallback? onSubmitted;
  final TextInputAction action;
  final String autofill;
  final ValueChanged<String>? onChanged;

  @override
  State<_PasswordField> createState() => _PasswordFieldState();
}

class _PasswordFieldState extends State<_PasswordField> {
  bool _obscure = true;

  @override
  Widget build(BuildContext context) => TextFormField(
        controller: widget.controller,
        obscureText: _obscure,
        textInputAction: widget.action,
        autofillHints: [widget.autofill],
        validator: widget.validator,
        onChanged: widget.onChanged,
        onFieldSubmitted: (_) => widget.onSubmitted?.call(),
        decoration: InputDecoration(
          labelText: widget.label,
          prefixIcon: const Icon(Icons.lock_outline_rounded),
          suffixIcon: IconButton(
            tooltip: _obscure ? 'Show password' : 'Hide password',
            icon: Icon(_obscure ? Icons.visibility_outlined : Icons.visibility_off_outlined),
            onPressed: () => setState(() => _obscure = !_obscure),
          ),
        ),
      );
}

// ── Login ──────────────────────────────────────────────────────────────────

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _form = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _loading = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    if (context.read<AuthProvider>().sessionExpired) {
      _error = 'Your session expired. Please sign in again.';
    }
  }

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      await context.read<AuthProvider>().signIn(_email.text, _password.text);
      TextInput.finishAutofillContext();
      // The router redirects automatically once signed in.
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final from = GoRouterState.of(context).uri.queryParameters['from'];
    return _AuthLayout(
      child: _Card(
        title: 'Welcome back',
        subtitle: 'Sign in to pick up where you left off.',
        child: Form(
          key: _form,
          child: AutofillGroup(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (_error != null) _ErrorBanner(_error!),
                TextFormField(
                  controller: _email,
                  keyboardType: TextInputType.emailAddress,
                  textInputAction: TextInputAction.next,
                  autofillHints: const [AutofillHints.email],
                  validator: _validateEmail,
                  decoration: const InputDecoration(labelText: 'Email', prefixIcon: Icon(Icons.mail_outline_rounded)),
                ),
                const SizedBox(height: 14),
                _PasswordField(
                  controller: _password,
                  label: 'Password',
                  validator: (v) => (v == null || v.isEmpty) ? 'Enter your password.' : null,
                  onSubmitted: _submit,
                ),
                const SizedBox(height: 24),
                PrimaryButton(label: 'Sign in', icon: Icons.arrow_forward_rounded, loading: _loading, onPressed: _submit, expand: true),
                const SizedBox(height: 18),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text("New here?", style: Theme.of(context).textTheme.bodyMedium),
                    TextButton(
                      onPressed: _loading ? null : () => context.go(from == null ? '/signup' : '/signup?from=${Uri.encodeComponent(from)}'),
                      child: const Text('Create an account'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ── Sign up ────────────────────────────────────────────────────────────────

class SignupScreen extends StatefulWidget {
  const SignupScreen({super.key});

  @override
  State<SignupScreen> createState() => _SignupScreenState();
}

class _SignupScreenState extends State<SignupScreen> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  bool _loading = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      await context.read<AuthProvider>().signUp(_email.text, _password.text, displayName: _name.text);
      TextInput.finishAutofillContext();
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return _AuthLayout(
      child: _Card(
        title: 'Create your account',
        subtitle: 'It takes less than a minute.',
        child: Form(
          key: _form,
          child: AutofillGroup(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (_error != null) _ErrorBanner(_error!),
                TextFormField(
                  controller: _name,
                  textCapitalization: TextCapitalization.words,
                  textInputAction: TextInputAction.next,
                  autofillHints: const [AutofillHints.name],
                  decoration: const InputDecoration(
                    labelText: 'Your name (optional)',
                    prefixIcon: Icon(Icons.person_outline_rounded),
                  ),
                ),
                const SizedBox(height: 14),
                TextFormField(
                  controller: _email,
                  keyboardType: TextInputType.emailAddress,
                  textInputAction: TextInputAction.next,
                  autofillHints: const [AutofillHints.email],
                  validator: _validateEmail,
                  decoration: const InputDecoration(labelText: 'Email', prefixIcon: Icon(Icons.mail_outline_rounded)),
                ),
                const SizedBox(height: 14),
                _PasswordField(
                  controller: _password,
                  label: 'Password',
                  action: TextInputAction.next,
                  autofill: AutofillHints.newPassword,
                  onChanged: (_) => setState(() {}),
                  validator: (v) => (v == null || v.length < 6) ? 'Use at least 6 characters.' : null,
                ),
                const SizedBox(height: 10),
                _StrengthMeter(password: _password.text),
                const SizedBox(height: 14),
                _PasswordField(
                  controller: _confirm,
                  label: 'Confirm password',
                  autofill: AutofillHints.newPassword,
                  onSubmitted: _submit,
                  validator: (v) => v != _password.text ? "Passwords don't match." : null,
                ),
                const SizedBox(height: 24),
                PrimaryButton(
                    label: 'Create account', icon: Icons.arrow_forward_rounded, loading: _loading, onPressed: _submit, expand: true),
                const SizedBox(height: 18),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text('Already have an account?', style: Theme.of(context).textTheme.bodyMedium),
                    TextButton(onPressed: _loading ? null : () => context.go('/login'), child: const Text('Sign in')),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _StrengthMeter extends StatelessWidget {
  const _StrengthMeter({required this.password});

  final String password;

  @override
  Widget build(BuildContext context) {
    final a = context.aurora;
    var score = 0;
    if (password.length >= 6) score++;
    if (password.length >= 10) score++;
    if (RegExp(r'[A-Z]').hasMatch(password) && RegExp(r'[a-z]').hasMatch(password)) score++;
    if (RegExp(r'[0-9]').hasMatch(password) && RegExp(r'[^A-Za-z0-9]').hasMatch(password)) score++;
    final (label, color) = switch (score) {
      0 => ('Too short', a.textMuted),
      1 => ('Weak', a.danger),
      2 => ('Okay', a.warning),
      3 => ('Good', a.accent2),
      _ => ('Strong', a.success),
    };
    return Semantics(
      label: 'Password strength: $label',
      excludeSemantics: true,
      child: Row(
        children: [
          for (var i = 0; i < 4; i++) ...[
            Expanded(
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                height: 5,
                decoration: BoxDecoration(
                  color: i < score ? color : a.glassBorder,
                  borderRadius: BorderRadius.circular(99),
                ),
              ),
            ),
            if (i < 3) const SizedBox(width: 6),
          ],
          const SizedBox(width: 12),
          SizedBox(
            width: 64,
            child: Text(password.isEmpty ? '' : label, style: TextStyle(color: color, fontSize: 12.5, fontWeight: FontWeight.w600)),
          ),
        ],
      ),
    );
  }
}
