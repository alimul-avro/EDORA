import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/localization/app_localizations.dart';
import '../../../core/providers.dart';
import '../../../core/services/bootstrap_scope.dart';
import '../../../core/theme/edora_colors.dart';
import '../../../core/utils/validators.dart';
import '../../../shared/widgets/edora_logo.dart';
import '../../../shared/widgets/primitives.dart';
import 'auth_providers.dart';

/// First-run wizard: creates the administrator account and the school identity.
class SetupScreen extends ConsumerStatefulWidget {
  const SetupScreen({super.key});

  @override
  ConsumerState<SetupScreen> createState() => _SetupScreenState();
}

class _SetupScreenState extends ConsumerState<SetupScreen> {
  final _formKey = GlobalKey<FormState>();
  final _schoolName = TextEditingController();
  final _schoolNameBn = TextEditingController();
  final _address = TextEditingController();
  final _phone = TextEditingController();
  final _email = TextEditingController();
  final _principal = TextEditingController();
  final _fullName = TextEditingController();
  final _username = TextEditingController(text: 'admin');
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    for (final c in <TextEditingController>[
      _schoolName,
      _schoolNameBn,
      _address,
      _phone,
      _email,
      _principal,
      _fullName,
      _username,
      _password,
      _confirm,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final repository = ref.read(authRepositoryProvider);
      final context = await repository.completeFirstRun(
        username: _username.text,
        password: _password.text,
        fullName: _fullName.text,
        schoolName: _schoolName.text,
        schoolNameBn: _schoolNameBn.text,
        schoolAddress: _address.text,
        schoolPhone: _phone.text,
        schoolEmail: _email.text,
        principalName: _principal.text,
      );
      if (!mounted) return;
      ref.read(needsSetupProvider.notifier).state = false;
      ref.read(authControllerProvider.notifier).adopt(context);
      await ref.read(settingsProvider.notifier).reload();
      bumpDataFrom(ref);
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
    final tokens = context.tokens;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: EdoraCard(
              padding: const EdgeInsets.all(26),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    const Center(child: EdoraLogo(size: 40)),
                    const SizedBox(height: 18),
                    Text(context.tr('auth.firstRunTitle'), style: Theme.of(context).textTheme.headlineSmall),
                    const SizedBox(height: 4),
                    Text(
                      context.tr('auth.firstRunSubtitle'),
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(color: tokens.mutedText),
                    ),
                    const SizedBox(height: 20),
                    LayoutBuilder(
                      builder: (context, constraints) {
                        final twoColumns = constraints.maxWidth > 560;
                        final fields = <Widget>[
                          _field(_schoolName, context.tr('settings.schoolName'), required: true),
                          _field(_schoolNameBn, context.tr('settings.schoolNameBn')),
                          _field(_address, context.tr('settings.schoolAddress')),
                          _field(_phone, context.tr('settings.schoolPhone'), keyboard: TextInputType.phone),
                          _field(_email, context.tr('settings.schoolEmail'), keyboard: TextInputType.emailAddress),
                          _field(_principal, context.tr('settings.principalName')),
                          _field(_fullName, context.tr('auth.adminFullName'), required: true),
                          _field(_username, context.tr('label.username'), required: true),
                          _passwordField(_password, context.tr('label.password'), validator: (value) {
                            final key = Validators.password(value);
                            return key == null ? null : context.tr(key);
                          }),
                          _passwordField(_confirm, context.tr('label.confirmPassword'), validator: (value) {
                            final key = Validators.passwordConfirmation(value, _password.text);
                            return key == null ? null : context.tr(key);
                          }),
                        ];
                        return Wrap(
                          spacing: 14,
                          runSpacing: 12,
                          children: <Widget>[
                            for (final field in fields)
                              SizedBox(width: twoColumns ? (constraints.maxWidth - 14) / 2 : constraints.maxWidth, child: field),
                          ],
                        );
                      },
                    ),
                    if (_error != null) ...<Widget>[
                      const SizedBox(height: 14),
                      Text(_error!, style: TextStyle(color: EdoraColors.error)),
                    ],
                    const SizedBox(height: 18),
                    LayoutBuilder(
                      builder: (context, constraints) {
                        final hint = Text(
                          context.tr('auth.defaultCredentialsHint'),
                          style: Theme.of(context).textTheme.labelSmall?.copyWith(color: tokens.mutedText),
                        );
                        final button = EdoraPrimaryButton(
                          label: context.tr('auth.finishSetup'),
                          busy: _busy,
                          onPressed: _submit,
                          icon: Icons.arrow_forward,
                          expand: constraints.maxWidth < 480,
                        );
                        if (constraints.maxWidth < 480) {
                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: <Widget>[
                              hint,
                              const SizedBox(height: 12),
                              button,
                            ],
                          );
                        }
                        return Row(
                          children: <Widget>[
                            Expanded(child: hint),
                            const SizedBox(width: 16),
                            button,
                          ],
                        );
                      },
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        ),
      ),
    );
  }

  Widget _field(
    TextEditingController controller,
    String label, {
    bool required = false,
    TextInputType? keyboard,
  }) {
    return TextFormField(
      controller: controller,
      keyboardType: keyboard,
      decoration: InputDecoration(labelText: label),
      validator: (value) => required && (value == null || value.trim().isEmpty)
          ? context.tr('validation.required')
          : null,
    );
  }

  Widget _passwordField(
    TextEditingController controller,
    String label, {
    String? Function(String?)? validator,
  }) {
    return TextFormField(
      controller: controller,
      obscureText: true,
      decoration: InputDecoration(labelText: label),
      validator: validator,
    );
  }
}
