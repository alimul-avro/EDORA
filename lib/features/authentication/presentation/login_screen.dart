import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/localization/app_localizations.dart';
import '../../../core/theme/edora_colors.dart';
import '../../../shared/widgets/edora_logo.dart';
import '../../../shared/widgets/primitives.dart';
import 'auth_providers.dart';

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _username = TextEditingController();
  final _password = TextEditingController();
  bool _busy = false;
  bool _obscure = true;
  String? _error;

  @override
  void dispose() {
    _username.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref.read(authControllerProvider.notifier).signIn(
            username: _username.text,
            password: _password.text,
          );
    } on Object catch (error) {
      if (!mounted) return;
      setState(() {
        _error = describeError(context, error);
        _busy = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= 940;
    final tokens = context.tokens;

    final form = ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 400),
      child: EdoraCard(
        padding: const EdgeInsets.all(26),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              if (!wide) ...<Widget>[
                const Center(child: EdoraLogo(size: 40)),
                const SizedBox(height: 22),
              ],
              Text(context.tr('auth.loginTitle'), style: Theme.of(context).textTheme.headlineSmall),
              const SizedBox(height: 4),
              Text(
                context.tr('auth.loginSubtitle'),
                style: Theme.of(context).textTheme.bodySmall?.copyWith(color: tokens.mutedText),
              ),
              const SizedBox(height: 22),
              TextFormField(
                controller: _username,
                autofocus: true,
                textInputAction: TextInputAction.next,
                decoration: InputDecoration(
                  labelText: context.tr('auth.username'),
                  prefixIcon: const Icon(Icons.person_outline, size: 18),
                ),
                validator: (value) =>
                    value == null || value.trim().isEmpty ? context.tr('validation.required') : null,
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _password,
                obscureText: _obscure,
                onFieldSubmitted: (_) => _submit(),
                decoration: InputDecoration(
                  labelText: context.tr('auth.password'),
                  prefixIcon: const Icon(Icons.lock_outline, size: 18),
                  suffixIcon: IconButton(
                    onPressed: () => setState(() => _obscure = !_obscure),
                    icon: Icon(_obscure ? Icons.visibility_outlined : Icons.visibility_off_outlined, size: 18),
                  ),
                ),
                validator: (value) =>
                    value == null || value.isEmpty ? context.tr('validation.required') : null,
              ),
              if (_error != null) ...<Widget>[
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: EdoraColors.error.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Row(
                    children: <Widget>[
                      const Icon(Icons.error_outline, size: 16, color: EdoraColors.error),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          _error!,
                          style: Theme.of(context).textTheme.bodySmall?.copyWith(color: EdoraColors.error),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 20),
              EdoraPrimaryButton(
                label: _busy ? context.tr('auth.signingIn') : context.tr('auth.login'),
                busy: _busy,
                onPressed: _submit,
                icon: Icons.login,
                expand: true,
              ),
              const SizedBox(height: 14),
              Text(
                context.tr('misc.offline'),
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.labelSmall?.copyWith(color: tokens.mutedText),
              ),
            ],
          ),
        ),
      ),
    );

    return Scaffold(
      backgroundColor: tokens.surface,
      body: wide
          ? Row(
              children: <Widget>[
                Expanded(
                  flex: 5,
                  child: Container(
                    color: EdoraColors.sidebar,
                    padding: const EdgeInsets.all(48),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: <Widget>[
                        const EdoraLogo(size: 44, onDark: true),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              'One workspace for\nevery school record.',
                              style: Theme.of(context).textTheme.displaySmall?.copyWith(
                                    color: Colors.white,
                                    height: 1.18,
                                  ),
                            ),
                            const SizedBox(height: 14),
                            Text(
                              'Students, attendance, examinations, fees and payroll — '
                              'offline-first on your Windows PC and Android device.',
                              style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                                    color: const Color(0xFFB9C6DA),
                                  ),
                            ),
                          ],
                        ),
                        Row(
                          children: <Widget>[
                            const Icon(Icons.lock_outline, size: 15, color: Color(0xFF7C8CA6)),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                context.tr('misc.offline'),
                                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                                      color: const Color(0xFF7C8CA6),
                                    ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                Expanded(
                  flex: 6,
                  child: Center(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.all(32),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          form,
                          const SizedBox(height: 18),
                          const Text('EDORA · Unified School Management System',
                              style: TextStyle(fontSize: 11, color: EdoraColors.mutedText)),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            )
          : SafeArea(
              child: Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(20),
                  child: form,
                ),
              ),
            ),
    );
  }
}
