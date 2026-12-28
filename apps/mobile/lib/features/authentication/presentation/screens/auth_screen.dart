import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/theme/app_tokens.dart';
import '../../../../core/api/api_client.dart';
import '../../../../core/auth/auth_providers.dart';
import '../../../../core/widgets/app_widgets.dart';

/// Sign-in / registration gate. Guests can browse public content, but
/// Library, Profile, uploads and submissions require an account (plan §1.2).
/// On success the user returns to [from] (the guarded route) or Home.
class AuthScreen extends ConsumerStatefulWidget {
  const AuthScreen({super.key, this.from});

  /// Guarded destination to return to after authenticating.
  final String? from;

  @override
  ConsumerState<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends ConsumerState<AuthScreen> {
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _isRegister = false;
  bool _busy = false;
  String _error = '';

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  String? _validate() {
    if (_isRegister && _name.text.trim().length < 2) {
      return 'Please enter your name.';
    }
    final email = _email.text.trim();
    if (!email.contains('@') || !email.contains('.')) {
      return 'Please enter a valid email address.';
    }
    if (_password.text.length < 8) {
      return 'Password must be at least 8 characters.';
    }
    return null;
  }

  void _goNext() {
    final target = (widget.from != null && widget.from!.isNotEmpty)
        ? widget.from!
        : '/home';
    context.go(target);
  }

  Future<void> _submit() async {
    final validationError = _validate();
    if (validationError != null) {
      setState(() => _error = validationError);
      return;
    }
    setState(() {
      _busy = true;
      _error = '';
    });
    final session = ref.read(authSessionProvider);
    try {
      if (_isRegister) {
        await session.register(_name.text, _email.text, _password.text);
      } else {
        await session.login(_email.text, _password.text);
      }
      if (mounted) _goNext();
    } catch (error) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = '$error';
        });
      }
    }
  }

  Future<void> _demoLogin() async {
    setState(() {
      _busy = true;
      _error = '';
    });
    try {
      await ref.read(authSessionProvider).login(devDemoEmail, devDemoPassword);
      if (mounted) _goNext();
    } catch (error) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = '$error';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = tokens(context);
    return CupertinoPageScaffold(
      child: SafeArea(
        child: ListView(
          padding: EdgeInsets.all(t.spacingLg),
          children: [
            SizedBox(height: t.spacingLg),
            Text(
              'Prayvotion',
              textAlign: TextAlign.center,
              style: AppTextStyles.display(context),
            ),
            SizedBox(height: t.spacingSm),
            Text(
              _isRegister
                  ? 'Create an account to upload, save playlists and download.'
                  : 'Welcome back. Sign in to listen and contribute.',
              textAlign: TextAlign.center,
              style: AppTextStyles.metadata(context),
            ),
            SizedBox(height: t.spacingLg),
            Center(
              child: AppSegmentedControl<bool>(
                values: const [false, true],
                labels: const ['Sign in', 'Register'],
                selected: _isRegister,
                onChanged: (value) => setState(() {
                  _isRegister = value;
                  _error = '';
                }),
              ),
            ),
            SizedBox(height: t.spacingMd),
            if (_isRegister) ...[
              CupertinoTextField(
                controller: _name,
                placeholder: 'Full name',
                prefix: const Icon(CupertinoIcons.person),
                textInputAction: TextInputAction.next,
              ),
              SizedBox(height: t.spacingSm),
            ],
            CupertinoTextField(
              controller: _email,
              placeholder: 'Email',
              prefix: const Icon(CupertinoIcons.mail),
              keyboardType: TextInputType.emailAddress,
              autocorrect: false,
              textInputAction: TextInputAction.next,
            ),
            SizedBox(height: t.spacingSm),
            CupertinoTextField(
              controller: _password,
              placeholder: 'Password',
              prefix: const Icon(CupertinoIcons.lock),
              obscureText: true,
              textInputAction: TextInputAction.done,
              onSubmitted: (_) => _submit(),
            ),
            if (_error.isNotEmpty) ...[
              SizedBox(height: t.spacingSm),
              Text(
                _error,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: CupertinoColors.destructiveRed.resolveFrom(context),
                ),
              ),
            ],
            SizedBox(height: t.spacingMd),
            AppPrimaryButton(
              label: _isRegister ? 'Create account' : 'Sign in',
              icon: CupertinoIcons.arrow_right_circle_fill,
              onPressed: _busy ? null : _submit,
            ),
            if (_busy) ...[
              SizedBox(height: t.spacingSm),
              const Center(child: CupertinoActivityIndicator()),
            ],
            SizedBox(height: t.spacingMd),
            CupertinoButton(
              onPressed: _busy
                  ? null
                  : () {
                      ref.read(authSessionProvider).continueAsGuest();
                      context.go('/home');
                    },
              child: const Text('Continue as guest'),
            ),
            if (kDebugMode)
              CupertinoButton(
                onPressed: _busy ? null : _demoLogin,
                child: const Text('Use seeded demo account (dev)'),
              ),
            const SizedBox(height: 8),
            Text(
              'Guests can browse public songs, posts and ministers. '
              'Uploads, playlists, likes and downloads need an account; '
              'unapproved uploads always stay private.',
              textAlign: TextAlign.center,
              style: AppTextStyles.metadata(context),
            ),
          ],
        ),
      ),
    );
  }
}
