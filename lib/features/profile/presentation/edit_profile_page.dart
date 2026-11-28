import 'package:flutter/material.dart';
import 'package:siloak_mobile/app/theme/app_colors.dart';
import 'package:siloak_mobile/app/theme/app_spacing.dart';
import 'package:siloak_mobile/core/session/session_scope.dart';
import 'package:siloak_mobile/core/widgets/app_card.dart';
import 'package:siloak_mobile/core/widgets/page_body.dart';
import 'package:siloak_mobile/features/auth/data/auth_api_client.dart';

class EditProfilePage extends StatefulWidget {
  const EditProfilePage({super.key});

  @override
  State<EditProfilePage> createState() => _EditProfilePageState();
}

class _EditProfilePageState extends State<EditProfilePage> {
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _firstNameController = TextEditingController();
  final TextEditingController _lastNameController = TextEditingController();
  final TextEditingController _phoneController = TextEditingController();
  bool _initialized = false;
  bool _submitting = false;
  String? _error;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_initialized) {
      final user = SessionScope.of(context).user;
      _emailController.text = user?.email ?? '';
      _firstNameController.text = user?.firstName ?? '';
      _lastNameController.text = user?.lastName ?? '';
      _phoneController.text = user?.phoneNumber ?? '';
      _initialized = true;
    }
  }

  @override
  void dispose() {
    _emailController.dispose();
    _firstNameController.dispose();
    _lastNameController.dispose();
    _phoneController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_submitting) {
      return;
    }

    final session = SessionScope.of(context);
    final authClient = SessionScope.authOf(context);
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);

    setState(() {
      _submitting = true;
      _error = null;
    });

    try {
      final updatedUser = await authClient.updateProfile(
        firstName: _firstNameController.text.trim(),
        lastName: _lastNameController.text.trim(),
        phoneNumber: _phoneController.text.trim(),
      );
      if (!mounted) {
        return;
      }
      session.signIn(updatedUser);
      messenger.showSnackBar(
        const SnackBar(content: Text('Perubahan profil berhasil disimpan.')),
      );
      navigator.pop();
    } on AuthApiException catch (e) {
      if (!mounted) {
        return;
      }
      setState(() {
        _error = e.message;
        _submitting = false;
      });
    } catch (_) {
      if (!mounted) {
        return;
      }
      setState(() {
        _error = 'Gagal memperbarui profil, coba lagi.';
        _submitting = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return PageBody(
      children: [
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextField(
                controller: _emailController,
                enabled: false,
                decoration: const InputDecoration(
                  labelText: 'Email akun Google',
                  helperText: 'Email mengikuti akun Google',
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              TextField(
                controller: _firstNameController,
                enabled: !_submitting,
                textInputAction: TextInputAction.next,
                decoration: const InputDecoration(labelText: 'Nama depan'),
              ),
              const SizedBox(height: AppSpacing.md),
              TextField(
                controller: _lastNameController,
                enabled: !_submitting,
                textInputAction: TextInputAction.next,
                decoration: const InputDecoration(labelText: 'Nama belakang'),
              ),
              const SizedBox(height: AppSpacing.md),
              TextField(
                controller: _phoneController,
                enabled: !_submitting,
                keyboardType: TextInputType.phone,
                textInputAction: TextInputAction.done,
                onSubmitted: (_) => _submit(),
                decoration: const InputDecoration(
                  labelText: 'Nomor HP',
                  hintText: '+62…',
                ),
              ),
              if (_error != null) ...[
                const SizedBox(height: AppSpacing.md),
                Container(
                  padding: const EdgeInsets.all(AppSpacing.sm),
                  decoration: BoxDecoration(
                    color: AppColors.dangerBackground,
                    border: Border.all(color: AppColors.dangerBorder),
                    borderRadius: BorderRadius.circular(
                      AppSpacing.radiusControl,
                    ),
                  ),
                  child: Text(
                    _error!,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: AppColors.danger,
                    ),
                  ),
                ),
              ],
              const SizedBox(height: AppSpacing.lg),
              FilledButton(
                onPressed: _submitting ? null : _submit,
                child: _submitting
                    ? const SizedBox(
                        height: 20,
                        width: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Text('Simpan'),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
