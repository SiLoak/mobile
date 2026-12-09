// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:siloak_mobile/app/theme/app_spacing.dart';
import 'package:siloak_mobile/core/widgets/app_card.dart';
import 'package:siloak_mobile/core/widgets/empty_state.dart';
import 'package:siloak_mobile/core/widgets/page_body.dart';
import 'package:siloak_mobile/features/waste/data/waste_api_client.dart';
import 'package:siloak_mobile/features/waste/domain/submission.dart';
import 'package:siloak_mobile/features/waste/domain/submission_status.dart';
import 'package:siloak_mobile/features/waste/presentation/submission_card.dart';

class WasteHistoryPage extends StatefulWidget {
  const WasteHistoryPage({super.key, this.apiClient});

  final WasteApiClient? apiClient;

  @override
  State<WasteHistoryPage> createState() => _WasteHistoryPageState();
}

class _WasteHistoryPageState extends State<WasteHistoryPage> {
  late final WasteApiClient _apiClient;
  late final bool _ownsApiClient;
  List<Submission>? _submissions;
  SubmissionStatus? _statusFilter;
  String? _errorMessage;
  String? _loadMoreError;
  int? _nextPage;
  int _loadGeneration = 0;
  bool _loading = true;
  bool _refreshing = false;
  bool _loadingMore = false;

  @override
  void initState() {
    super.initState();
    _ownsApiClient = widget.apiClient == null;
    _apiClient = widget.apiClient ?? WasteApiClient();
    _loadHistory();
  }

  @override
  void dispose() {
    if (_ownsApiClient) _apiClient.close();
    super.dispose();
  }

  Future<void> _loadHistory() async {
    final generation = ++_loadGeneration;
    final hasData = _submissions != null;
    setState(() {
      _loading = !hasData;
      _refreshing = hasData;
      _errorMessage = null;
      _loadMoreError = null;
      _loadingMore = false;
    });

    try {
      final page = await _apiClient.getSubmissionHistory();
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
        _nextPage = _pageNumberFromNext(page.next);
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
        _errorMessage = 'Gagal memuat riwayat setoran: $error';
        _loading = false;
        _refreshing = false;
      });
    }
  }

  Future<void> _openSubmission(Submission submission) async {
    if (submission.id.isEmpty) return;
    await context.push<void>('/waste/${Uri.encodeComponent(submission.id)}');
    if (mounted) await _loadHistory();
  }

  Future<void> _loadMoreHistory() async {
    final page = _nextPage;
    if (page == null || _loadingMore) return;
    final generation = _loadGeneration;
    setState(() {
      _loadingMore = true;
      _loadMoreError = null;
    });

    try {
      final result = await _apiClient.getSubmissionHistory(page: page);
      if (!mounted || generation != _loadGeneration) return;
      final combined = [...?_submissions, ...result.results]
        ..sort((first, second) {
          final firstDate = first.createdAt;
          final secondDate = second.createdAt;
          if (firstDate == null) return secondDate == null ? 0 : 1;
          if (secondDate == null) return -1;
          return secondDate.compareTo(firstDate);
        });
      setState(() {
        _submissions = combined;
        _nextPage = _pageNumberFromNext(result.next);
        _loadingMore = false;
      });
    } on WasteApiException catch (error) {
      if (!mounted || generation != _loadGeneration) return;
      setState(() {
        _loadMoreError = error.message;
        _loadingMore = false;
      });
    } catch (error) {
      if (!mounted || generation != _loadGeneration) return;
      setState(() {
        _loadMoreError = 'Gagal memuat halaman berikutnya: $error';
        _loadingMore = false;
      });
    }
  }

  int? _pageNumberFromNext(String? next) {
    if (next == null) return null;
    return int.tryParse(Uri.tryParse(next)?.queryParameters['page'] ?? '');
  }

  @override
  Widget build(BuildContext context) {
    final submissions = _submissions;
    final filtered = submissions == null
        ? const <Submission>[]
        : _statusFilter == null
        ? submissions
        : submissions
              .where((submission) => submission.status == _statusFilter)
              .toList(growable: false);

    return RefreshIndicator(
      onRefresh: _loadHistory,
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
            title: 'Riwayat setoran',
            description: 'Pantau status dan hasil penimbangan pengajuanmu.',
          ),
          if (_refreshing) const LinearProgressIndicator(),
          _buildFilters(),
          if (_loading)
            const AppCard(
              key: ValueKey('waste-history-loading'),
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
                title: 'Riwayat gagal dimuat',
                message: _errorMessage!,
                action: TextButton.icon(
                  key: const ValueKey('retry-waste-history'),
                  onPressed: _loadHistory,
                  icon: const Icon(Icons.refresh),
                  label: const Text('Coba lagi'),
                ),
              ),
            )
          else if (submissions == null || submissions.isEmpty)
            const AppCard(
              key: ValueKey('empty-waste-history'),
              child: EmptyState(
                icon: Icons.history_outlined,
                title: 'Belum ada riwayat setoran',
                message: 'Setoranmu akan muncul di halaman ini.',
              ),
            )
          else ...[
            if (_errorMessage != null) _buildRefreshError(),
            if (filtered.isEmpty)
              AppCard(
                key: const ValueKey('empty-filtered-waste-history'),
                child: EmptyState(
                  icon: Icons.filter_alt_off_outlined,
                  title: 'Tidak ada setoran dengan status ini',
                  message: 'Pilih filter status lain untuk melihat pengajuan setoran.',
                ),
              )
            else
              for (final submission in filtered)
                SubmissionCard(
                  submission: submission,
                  onTap: () => _openSubmission(submission),
                ),
          ],
          if (_nextPage != null) _buildLoadMore(),
        ],
      ),
    );
  }

  Widget _buildFilters() {
    return Wrap(
      spacing: AppSpacing.sm,
      runSpacing: AppSpacing.xs,
      children: [
        FilterChip(
          key: const ValueKey('history-filter-all'),
          label: const Text('Semua'),
          selected: _statusFilter == null,
          onSelected: (_) => setState(() => _statusFilter = null),
        ),
        for (final status in SubmissionStatus.values)
          FilterChip(
            key: ValueKey('history-filter-${status.name}'),
            label: Text(_filterLabel(status)),
            selected: _statusFilter == status,
            onSelected: (_) => setState(() => _statusFilter = status),
          ),
      ],
    );
  }

  Widget _buildRefreshError() {
    return AppCard(
      child: Row(
        children: [
          const Icon(Icons.info_outline),
          const SizedBox(width: AppSpacing.sm),
          Expanded(child: Text(_errorMessage!)),
          IconButton(
            tooltip: 'Coba muat ulang',
            onPressed: _loadHistory,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
    );
  }

  Widget _buildLoadMore() {
    return Column(
      children: [
        if (_loadMoreError != null)
          AppCard(
            child: Row(
              children: [
                Expanded(child: Text(_loadMoreError!)),
                IconButton(
                  key: const ValueKey('retry-waste-history-more'),
                  tooltip: 'Coba muat halaman berikutnya',
                  onPressed: _loadMoreHistory,
                  icon: const Icon(Icons.refresh),
                ),
              ],
            ),
          ),
        if (_loadingMore)
          const Padding(
            padding: EdgeInsets.all(AppSpacing.md),
            child: CircularProgressIndicator(),
          )
        else if (_loadMoreError == null)
          TextButton(
            key: const ValueKey('load-more-waste-history'),
            onPressed: _loadMoreHistory,
            child: const Text('Muat lebih banyak'),
          ),
      ],
    );
  }

  String _filterLabel(SubmissionStatus status) {
    switch (status) {
      case SubmissionStatus.pending:
        return 'Menunggu';
      case SubmissionStatus.verified:
        return 'Terverifikasi';
      case SubmissionStatus.canceled:
        return 'Dibatalkan';
      case SubmissionStatus.unknown:
        return 'Lainnya';
    }
  }
}
