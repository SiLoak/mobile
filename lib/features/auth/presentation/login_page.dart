import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:siloak_mobile/app/router/app_routes.dart';
import 'package:siloak_mobile/app/theme/app_colors.dart';
import 'package:siloak_mobile/app/theme/app_spacing.dart';
import 'package:siloak_mobile/core/config.dart';
import 'package:siloak_mobile/core/session/session_scope.dart';
import 'package:siloak_mobile/features/auth/data/auth_api_client.dart';
import 'package:siloak_mobile/features/auth/domain/session_user.dart';
import 'package:siloak_mobile/features/auth/presentation/complete_profile_page.dart';

class LoginPage extends StatefulWidget {
  const LoginPage({super.key, this.onLoginOverride});

  final Future<bool> Function()? onLoginOverride;

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  static Future<void>? _googleInit;
  bool _loading = false;

  Future<void> _ensureGoogleInitialized() {
    final existing = _googleInit;
    if (existing != null) {
      return existing;
    }
    final future = GoogleSignIn.instance.initialize(
      serverClientId: kGoogleServerClientId,
    );
    _googleInit = future.catchError((Object error, StackTrace stackTrace) {
      _googleInit = null;
      Error.throwWithStackTrace(error, stackTrace);
    });
    return _googleInit!;
  }

  Future<void> _handleLogin() async {
    if (_loading) {
      return;
    }

    final session = SessionScope.of(context);
    final authClient = SessionScope.authOf(context);
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);

    setState(() {
      _loading = true;
    });

    try {
      final override = widget.onLoginOverride;
      if (override != null) {
        await override();
        return;
      }

      await _ensureGoogleInitialized();
      final account = await GoogleSignIn.instance.authenticate();
      final idToken = account.authentication.idToken;
      if (idToken == null || idToken.isEmpty) {
        throw const AuthApiException('Token Google tidak tersedia.');
      }

      var user = await authClient.loginWithIdToken(idToken);
      if (user.needsPhone) {
        if (!mounted) {
          return;
        }
        final completedUser = await navigator.push<SessionUser>(
          MaterialPageRoute<SessionUser>(
            builder: (_) => const CompleteProfilePage(),
          ),
        );
        if (completedUser == null) {
          return;
        }
        user = completedUser;
      }

      session.signIn(user);
    } on GoogleSignInException catch (e) {
      if (e.code == GoogleSignInExceptionCode.canceled) {
        return;
      }
      if (mounted) {
        messenger.showSnackBar(
          const SnackBar(content: Text('Gagal masuk, coba lagi.')),
        );
      }
    } catch (_) {
      if (mounted) {
        messenger.showSnackBar(
          const SnackBar(content: Text('Gagal masuk, coba lagi.')),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _loading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(AppSpacing.page),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 460),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(
                    decoration: BoxDecoration(
                      gradient: AppColors.brandGradient,
                      borderRadius: BorderRadius.circular(AppSpacing.radius),
                    ),
                    padding: const EdgeInsets.all(AppSpacing.lg),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            ClipRRect(
                              borderRadius: BorderRadius.circular(10),
                              child: Image.asset(
                                'assets/images/mascot.png',
                                height: 44,
                                width: 44,
                              ),
                            ),
                            const SizedBox(width: AppSpacing.md),
                            Text(
                              'SiLoak',
                              style: theme.textTheme.headlineSmall?.copyWith(
                                color: Colors.white,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: AppSpacing.lg),
                        Text(
                          'Barang bekas jadi bermanfaat',
                          style: theme.textTheme.headlineLarge?.copyWith(
                            color: Colors.white,
                          ),
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        Text(
                          'Setor di titik pengumpulan atau minta petugas menjemput, lalu pantau insentifmu.',
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: Colors.white.withValues(alpha: 0.82),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  Text(
                    'Selamat datang di SiLoak',
                    style: theme.textTheme.headlineSmall,
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    'Masuk dengan akun Google untuk mulai menggunakan SiLoak.',
                    style: theme.textTheme.bodyMedium,
                  ),
                  const SizedBox(height: AppSpacing.md),
                  FilledButton.icon(
                    onPressed: _loading ? null : _handleLogin,
                    icon: _loading
                        ? const SizedBox(
                            height: 20,
                            width: 20,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.login_rounded),
                    label: const Text('Masuk dengan Google'),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  Wrap(
                    alignment: WrapAlignment.center,
                    children: [
                      TextButton(
                        onPressed: () => context.push(AppRoutes.terms),
                        child: const Text('Syarat & Ketentuan'),
                      ),
                      TextButton(
                        onPressed: () => context.push(AppRoutes.privacy),
                        child: const Text('Kebijakan Privasi'),
                      ),
                    ],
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
