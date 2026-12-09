// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:siloak_mobile/app/router/app_routes.dart';
import 'package:siloak_mobile/app/theme/app_colors.dart';
import 'package:siloak_mobile/app/theme/app_spacing.dart';
import 'package:siloak_mobile/core/widgets/app_card.dart';
import 'package:siloak_mobile/core/widgets/empty_state.dart';
import 'package:siloak_mobile/core/widgets/feature_placeholder.dart';
import 'package:siloak_mobile/core/widgets/page_body.dart';
import 'package:siloak_mobile/features/waste/data/waste_api_client.dart';
import 'package:siloak_mobile/features/waste/domain/submission.dart';
import 'package:siloak_mobile/features/waste/presentation/submission_card.dart';

class WastePage extends StatefulWidget {
  const WastePage({super.key, this.apiClient});

  final WasteApiClient? apiClient;

  @override
  State<WastePage> createState() => _WastePageState();
}

class _WastePageState extends State<WastePage> {
  late final WasteApiClient _apiClient;
  late final bool _ownsApiClient;
  List<Submission>? _submissions;
  String? _errorMessage;
  int _loadGeneration = 0;
  bool _loading = true;
  bool _refreshing = false;

  @override
  void initState() {
    super.initState();
    _ownsApiClient = widget.apiClient == null;
    _apiClient = widget.apiClient ?? WasteApiClient();
    _loadSubmissions();
  }

  @override
  void dispose() {
    if (_ownsApiClient) _apiClient.close();
    super.dispose();
  }

  Future<void> _loadSubmissions() async {
    final generation = ++_loadGeneration;
    final hasData = _submissions != null;
    setState(() {
      _loading = !hasData;
      _refreshing = hasData;
      _errorMessage = null;
    });

    try {
      final page = await _apiClient.getSubmissions();
      if (!mounted || generation != _loadGeneration) return;
      final sorted = [...page.results]
        ..sort((first, second) {
          final firstDate = first.createdAt;
          final secondDate = second.createdAt;
          if (firstDate == null) return secondDate == null ? 0 : 1;
          if (secondDate == null) return -1;
          return secondDate.compareTo(firstDate);
        });
      setState(() {
        _submissions = sorted;
        _loading = false;
        _refreshing = false;
      });
    } on WasteApiException catch (error) {
      if (!mounted || generation != _loadGeneration) return;
      setState(() {
        _errorMessage = error.message;
        _loading = false;
        _refreshing = false;
      });
    } catch (error) {
      if (!mounted || generation != _loadGeneration) return;
      setState(() {
        _errorMessage = 'Gagal memuat setoran: $error';
        _loading = false;
        _refreshing = false;
      });
    }
  }

  Future<void> _openNewSubmission() async {
    final submissionId = await context.push<String>(
      AppRoutes.wasteNew,
      extra: true,
    );
    if (!mounted) return;
    await _loadSubmissions();
    if (!mounted) return;
    if (submissionId == '') {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Pengajuan setoran berhasil dikirim.')),
      );
    } else if (submissionId != null) {
      await context.push<void>('/waste/${Uri.encodeComponent(submissionId)}');
      if (mounted) await _loadSubmissions();
    }
  }

  Future<void> _openHistory() async {
    await context.push<void>(AppRoutes.wasteHistory);
    if (mounted) await _loadSubmissions();
  }

  Future<void> _openSubmission(Submission submission) async {
    if (submission.id.isEmpty) return;
    await context.push<void>('/waste/${Uri.encodeComponent(submission.id)}');
    if (mounted) await _loadSubmissions();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final submissions = _submissions;
    final recent = submissions == null
        ? const <Submission>[]
        : submissions.take(3).toList(growable: false);

    return RefreshIndicator(
      onRefresh: _loadSubmissions,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.page,
          AppSpacing.lg,
          AppSpacing.page,
          AppSpacing.xl,
        ),
        children: [
          const PageHeader(
            title: 'Setor Loak',
            description:
                'Ajukan setoran, pantau penimbangan, dan lihat riwayatmu.',
          ),
          if (_refreshing) const LinearProgressIndicator(),
          _buildCreateCard(theme),
          _buildPickupCard(theme),
          Row(
            children: [
              const Expanded(child: SectionTitle(title: 'Setoran terbaru')),
              TextButton(
                key: const ValueKey('open-waste-history'),
                onPressed: _openHistory,
                child: const Text('Lihat semua'),
              ),
            ],
          ),
          if (_loading)
            const AppCard(
              key: ValueKey('waste-submissions-loading'),
              child: Center(
                child: Padding(
                  padding: EdgeInsets.all(AppSpacing.md),
                  child: CircularProgressIndicator(),
                ),
              ),
            )
          else if (_errorMessage != null && submissions == null)
            AppCard(
              child: EmptyState(
                icon: Icons.cloud_off_outlined,
                title: 'Setoran gagal dimuat',
                message: _errorMessage!,
                action: TextButton.icon(
                  key: const ValueKey('retry-waste-submissions'),
                  onPressed: _loadSubmissions,
                  icon: const Icon(Icons.refresh),
                  label: const Text('Coba lagi'),
                ),
              ),
            )
          else if (submissions == null || submissions.isEmpty)
            const AppCard(
              key: ValueKey('empty-waste-submissions'),
              child: EmptyState(
                icon: Icons.recycling_outlined,
                title: 'Belum ada setoran',
                message: 'Pengajuan setoran dan hasil penimbangannya akan muncul di sini.',
              ),
            )
          else ...[
            if (_errorMessage != null) _buildRefreshError(theme),
            for (final submission in recent)
              SubmissionCard(
                submission: submission,
                onTap: () => _openSubmission(submission),
              ),
          ],
          if (submissions != null && submissions.length > recent.length)
            Align(
              alignment: Alignment.center,
              child: TextButton(
                onPressed: _openHistory,
                child: const Text('Buka riwayat setoran'),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildCreateCard(ThemeData theme) {
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const _FeatureIcon(icon: Icons.storefront_outlined),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Text(
                  'Setor ke titik pengumpulan',
                  style: theme.textTheme.titleMedium,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            'Bawa barang bekas ke titik pengumpulan. Petugas akan menimbangnya.',
            style: theme.textTheme.bodySmall,
          ),
          const SizedBox(height: AppSpacing.md),
          FilledButton(
            key: const ValueKey('create-waste-submission'),
            onPressed: _openNewSubmission,
            child: const Text('Buat pengajuan setoran'),
          ),
        ],
      ),
    );
  }

  Widget _buildPickupCard(ThemeData theme) {
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const _FeatureIcon(icon: Icons.local_shipping_outlined),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Text(
                  'Minta dijemput',
                  style: theme.textTheme.titleMedium,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            'Petugas dapat mengambil barang bekas dari alamatmu sesuai jadwal.',
            style: theme.textTheme.bodySmall,
          ),
          const SizedBox(height: AppSpacing.md),
          OutlinedButton(
            onPressed: () => context.push(AppRoutes.pickupNew),
            child: const Text('Minta penjemputan'),
          ),
        ],
      ),
    );
  }

  Widget _buildRefreshError(ThemeData theme) {
    return AppCard(
      child: Row(
        children: [
          const Icon(Icons.info_outline, color: AppColors.warning),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Text(
              'Pembaruan gagal: $_errorMessage',
              style: theme.textTheme.bodySmall,
            ),
          ),
          IconButton(
            tooltip: 'Coba muat ulang',
            onPressed: _loadSubmissions,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
    );
  }
}

class _FeatureIcon extends StatelessWidget {
  const _FeatureIcon({required this.icon});

  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 44,
      width: 44,
      decoration: const BoxDecoration(
        color: AppColors.container,
        shape: BoxShape.circle,
      ),
      child: Icon(icon, color: AppColors.blue),
    );
  }
}
