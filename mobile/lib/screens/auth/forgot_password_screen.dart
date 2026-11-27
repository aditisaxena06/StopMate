import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/utils/validators.dart';
import '../../providers/auth_provider.dart';
import '../../widgets/status_banner.dart';

/// Honest password-reset flow: explains local-mode email limitation clearly
/// and provides a real token-based password reset endpoint when a token is available.
class ForgotPasswordScreen extends StatefulWidget {
  const ForgotPasswordScreen({super.key});

  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  final _emailFormKey = GlobalKey<FormState>();
  final _resetFormKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _tokenController = TextEditingController();
  final _newPasswordController = TextEditingController();

  String? _serverLimitationMessage;
  bool _showTokenReset = false;
  bool _resetSuccess = false;

  @override
  void dispose() {
    _emailController.dispose();
    _tokenController.dispose();
    _newPasswordController.dispose();
    super.dispose();
  }

  Future<void> _checkReset() async {
    FocusScope.of(context).unfocus();
    if (!_emailFormKey.currentState!.validate()) return;

    final auth = context.read<AuthProvider>();
    final info = await auth.requestPasswordResetInfo(_emailController.text);
    if (!mounted || info == null) return;

    setState(() {
      _serverLimitationMessage = (info['message'] as String?) ??
          'Email delivery is not configured in this local ₹0 server.';
      _resetSuccess = false;
    });
  }

  Future<void> _submitTokenReset() async {
    FocusScope.of(context).unfocus();
    if (!_resetFormKey.currentState!.validate()) return;

    final auth = context.read<AuthProvider>();
    final ok = await auth.resetPasswordWithToken(
      token: _tokenController.text,
      newPassword: _newPasswordController.text,
    );
    if (ok && mounted) {
      setState(() {
        _resetSuccess = true;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(title: const Text('Reset password')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const StatusBanner(
                    tone: BannerTone.warning,
                    message:
                        'Local development mode: outbound email delivery is not configured (₹0 zero-paid-services budget). Automated reset emails cannot be sent without an SMTP provider.',
                  ),
                  const SizedBox(height: 18),
                  if (auth.error != null) ...[
                    StatusBanner(
                      tone: BannerTone.error,
                      message: auth.error!,
                    ),
                    const SizedBox(height: 14),
                  ],
                  if (_serverLimitationMessage != null) ...[
                    StatusBanner(
                      tone: BannerTone.info,
                      message: _serverLimitationMessage!,
                    ),
                    const SizedBox(height: 14),
                  ],
                  if (_resetSuccess) ...[
                    const StatusBanner(
                      tone: BannerTone.success,
                      message: 'Password updated. You can now sign in with your new password.',
                    ),
                    const SizedBox(height: 14),
                  ],
                  Form(
                    key: _emailFormKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        TextFormField(
                          controller: _emailController,
                          keyboardType: TextInputType.emailAddress,
                          decoration: const InputDecoration(
                            labelText: 'Account email',
                            hintText: 'you@example.com',
                          ),
                          validator: Validators.validateEmail,
                        ),
                        const SizedBox(height: 12),
                        OutlinedButton(
                          onPressed: auth.busy ? null : _checkReset,
                          child: const Text('Check password reset status'),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),
                  Divider(color: scheme.outline),
                  const SizedBox(height: 12),
                  TextButton.icon(
                    onPressed: () {
                      setState(() => _showTokenReset = !_showTokenReset);
                    },
                    icon: Icon(
                      _showTokenReset
                          ? Icons.expand_less_rounded
                          : Icons.key_outlined,
                    ),
                    label: Text(
                      _showTokenReset
                          ? 'Hide reset token form'
                          : 'I have a server-issued reset token',
                    ),
                  ),
                  if (_showTokenReset) ...[
                    const SizedBox(height: 12),
                    Form(
                      key: _resetFormKey,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          TextFormField(
                            controller: _tokenController,
                            decoration: const InputDecoration(
                              labelText: 'Reset token',
                              hintText: 'Paste reset token',
                            ),
                            validator: (v) => (v == null || v.trim().length < 16)
                                ? 'Enter a valid reset token.'
                                : null,
                          ),
                          const SizedBox(height: 12),
                          TextFormField(
                            controller: _newPasswordController,
                            obscureText: true,
                            decoration: const InputDecoration(
                              labelText: 'New password',
                              helperText:
                                  'Minimum 8 characters with letters and numbers.',
                            ),
                            validator: Validators.validatePassword,
                          ),
                          const SizedBox(height: 16),
                          FilledButton(
                            onPressed: auth.busy ? null : _submitTokenReset,
                            child: const Text('Update password'),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
