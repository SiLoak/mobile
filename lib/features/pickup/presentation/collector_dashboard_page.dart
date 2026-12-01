import 'package:flutter/foundation.dart' show debugPrint, kDebugMode;
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:siloak_mobile/app/router/app_routes.dart';
import 'package:siloak_mobile/app/theme/app_colors.dart';
import 'package:siloak_mobile/app/theme/app_spacing.dart';
import 'package:siloak_mobile/core/widgets/app_card.dart';
import 'package:siloak_mobile/core/widgets/empty_state.dart';
import 'package:siloak_mobile/core/widgets/feature_placeholder.dart';
import 'package:siloak_mobile/core/session/session_scope.dart';
import 'package:siloak_mobile/core/widgets/page_body.dart';
import 'package:siloak_mobile/features/pickup/data/pickup_api_client.dart';
import 'package:siloak_mobile/features/pickup/domain/pickup_request.dart';
import 'package:siloak_mobile/features/pickup/presentation/pickup_ui.dart'
  show signOutAfterUnauthorized;

class _Status {
  _Status._();
  static const assigned = 'ASSIGNED';
  static const onTheWay = 'ON_THE_WAY';
  static const arrived = 'ARRIVED';
  static const weighing = 'WEIGHING';
  static const completed = 'COMPLETED';
  static const cancelled = 'CANCELLED';
  static const failed = 'FAILED';
}

const Set<String> _activeStatuses = {
  _Status.assigned,
  _Status.onTheWay,
  _Status.arrived,
  _Status.weighing,
};

const Set<String> _todayActiveStatuses = {
  _Status.weighing,
  _Status.arrived,
  _Status.onTheWay,
};

const Set<String> _finalStatuses = {
  _Status.completed,
  _Status.cancelled,
  _Status.failed,
};

const List<String> _monthsShort = [
  'Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun',
  'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des',
];

const List<String> _monthsLong = [
  'Januari', 'Februari', 'Maret', 'April', 'Mei', 'Juni',
  'Juli', 'Agustus', 'September', 'Oktober', 'November', 'Desember',
];

String _formatDateShort(DateTime d) => '${d.day} ${_monthsShort[d.month - 1]} ${d.year}';

String _formatMonthYear(DateTime d) => '${_monthsLong[d.month - 1]} ${d.year}';

String _formatNumber(double v) {
  var s = v.toStringAsFixed(2);
  s = s.replaceFirst(RegExp(r'0+$'), '');
  s = s.replaceFirst(RegExp(r'\.$'), '');
  return s;
}

DateTime _nowWib() => DateTime.now().toUtc().add(const Duration(hours: 7));

bool _isSameDay(DateTime a, DateTime b) =>
  a.year == b.year && a.month == b.month && a.day == b.day;

int _compareSchedule(PickupRequest a, PickupRequest b) {
  final byDate = a.scheduledDate.compareTo(b.scheduledDate);
  if (byDate != 0) return byDate;
  return a.timeSlot.compareTo(b.timeSlot);
}

class _DashboardStats {
  const _DashboardStats({
    required this.todayTotal,
    required this.todayCompleted,
    required this.todayActive,
    required this.todayWaiting,
    required this.todayWeight,
    required this.active,
    required this.completedThisMonth,
  });

  final int todayTotal;
  final int todayCompleted;
  final int todayActive;
  final int todayWaiting;
  final double todayWeight;
  final int active;
  final int completedThisMonth;

  factory _DashboardStats.from(
    List<PickupRequest> mine, {
    required DateTime nowLocal,
    required DateTime nowWib,
  }) {
    var todayTotal = 0;
    var todayCompleted = 0;
    var todayActive = 0;
    var todayWaiting = 0;
    var todayWeight = 0.0;
    var active = 0;
    var completedThisMonth = 0;

    for (final p in mine) {
      if (_activeStatuses.contains(p.status)) active++;

      final isCompleted = p.status == _Status.completed;

      final doneAt = p.completedAt?.toLocal();
      if (isCompleted &&
          doneAt != null &&
          doneAt.year == nowLocal.year &&
          doneAt.month == nowLocal.month) {
        completedThisMonth++;
      }

      if (_isSameDay(p.scheduledDate, nowWib)) {
        todayTotal++;
        if (isCompleted) {
          todayCompleted++;
          todayWeight += p.actualWeight ?? 0;
        } else if (_todayActiveStatuses.contains(p.status)) {
          todayActive++;
        } else if (p.status == _Status.assigned) {
          todayWaiting++;
        }
      }
    }

    return _DashboardStats(
      todayTotal: todayTotal,
      todayCompleted: todayCompleted,
      todayActive: todayActive,
      todayWaiting: todayWaiting,
      todayWeight: todayWeight,
      active: active,
      completedThisMonth: completedThisMonth,
    );
  }
}

class _Badge {
  const _Badge(this.label, this.bg, this.fg);
  final String label;
  final Color bg;
  final Color fg;
}

const Color _warningBg = Color(0xFFFEF3C7);
const Color _warningFg = Color(0xFFB45309);
const Color _successBg = Color(0xFFDCFCE7);
const Color _successFg = Color(0xFF15803D);
const Color _neutralBg = Color(0xFFF3F4F6);
const Color _neutralFg = Color(0xFF374151);

_Badge _badgeFor(String status) {
  switch (status) {
    case _Status.assigned:
      return const _Badge('Kurir Ditugaskan', _warningBg, _warningFg);
    case _Status.onTheWay:
      return const _Badge('Kurir Dalam Perjalanan', _warningBg, _warningFg);
    case _Status.arrived:
      return const _Badge('Kurir Tiba', _warningBg, _warningFg);
    case _Status.weighing:
      return const _Badge('Penimbangan dan Verifikasi', _warningBg, _warningFg);
    case _Status.completed:
      return const _Badge('Selesai', _successBg, _successFg);
    default:
      return const _Badge('Menunggu Penugasan', _neutralBg, _neutralFg);
  }
}

String? _describeError(Object e) {
  if (e is PickupApiException) {
    final code = e.statusCode;
    return code == null ? e.message : '${e.message} (HTTP $code)';
  }
  return kDebugMode ? '${e.runtimeType}: $e' : null;
}

// ========== PAGE ==========

class CollectorDashboardPage extends StatefulWidget {
  const CollectorDashboardPage({
    super.key,
    this.api,
    this.collectorName,
    this.onOpenDetail,
    this.onUnauthorized,
  });

  final PickupApiClient? api;
  final String? collectorName;
  final void Function(String pickupId)? onOpenDetail;
  final VoidCallback? onUnauthorized;

  @override
  State<CollectorDashboardPage> createState() => _CollectorDashboardPageState();
}

class _CollectorDashboardPageState extends State<CollectorDashboardPage> {
  List<PickupRequest> _mine = const [];
  List<PickupRequest> _available = const [];

  bool _loadingMine = true;
  bool _errorMine = false;
  bool _loadingNew = true;
  bool _errorNew = false;

  String? _mineErrorDetail;
  String? _newErrorDetail;

  final Set<String> _acceptingIds = {};

  late final PickupApiClient _api = widget.api ?? PickupApiClient();

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  bool? _wasActive;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final active = TickerMode.of(context);
    if (_wasActive == false && active) _refresh(showSpinner: false);
    _wasActive = active;
  }

  @override
  void dispose() {
    if (widget.api == null) _api.close();
    super.dispose();
  }

  Future<void> _loadMine({bool showSpinner = true}) async {
    if (showSpinner) {
      setState(() {
        _loadingMine = true;
        _errorMine = false;
        _mineErrorDetail = null;
      });
    }
    try {
      final data = await _api.getMyPickups();
      if (!mounted) return;
      setState(() {
        _mine = data;
        _loadingMine = false;
        _errorMine = false;
        _mineErrorDetail = null;
      });
    } catch (e, st) {
      debugPrint('CollectorDashboard: gagal memuat pickup milikku: $e\n$st');
      if (!mounted) return;
      if (e is PickupApiException && e.isUnauthorized) {
        signOutAfterUnauthorized(context);
      }
      setState(() {
        _loadingMine = false;
        _errorMine = true;
        _mineErrorDetail = _describeError(e);
      });
    }
  }

  Future<void> _loadNew({bool showSpinner = true}) async {
    if (showSpinner) {
      setState(() {
        _loadingNew = true;
        _errorNew = false;
        _newErrorDetail = null;
      });
    }
    try {
      final data = await _api.getAvailablePickups();
      if (!mounted) return;
      setState(() {
        _available = data;
        _loadingNew = false;
        _errorNew = false;
        _newErrorDetail = null;
      });
    } catch (e, st) {
      debugPrint('CollectorDashboard: gagal memuat permintaan baru: $e\n$st');
      if (!mounted) return;
      if (e is PickupApiException && e.isUnauthorized) {
        signOutAfterUnauthorized(context);
      }
      setState(() {
        _loadingNew = false;
        _errorNew = true;
        _newErrorDetail = _describeError(e);
      });
    }
  }

  Future<void> _refresh({bool showSpinner = true}) => Future.wait([
      _loadMine(showSpinner: showSpinner),
      _loadNew(showSpinner: showSpinner),
    ]);

  void _showSnack(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _openDetail(String pickupId) async {
    await context.push<void>(AppRoutes.collectorPickupDetail(pickupId));
    if (mounted) _refresh(showSpinner: false);
  }

  Future<void> _accept(PickupRequest pickup) async {
    if (_acceptingIds.contains(pickup.id)) return;
    setState(() => _acceptingIds.add(pickup.id));

    var unauthorized = false;
    String message;
    try {
      await _api.acceptPickup(pickup.id);
      message = 'Pickup berhasil diterima dan masuk ke antreanmu.';
    } on PickupApiException catch (e) {
      message = e.message;
      unauthorized = e.isUnauthorized;
    } catch (_) {
      message = 'Gagal menerima pickup. Coba lagi.';
    }

    if (!mounted) return;
    setState(() => _acceptingIds.remove(pickup.id));
    _showSnack(message);
    if (unauthorized) {
      signOutAfterUnauthorized(context);
      return;
    }

    await _refresh(showSpinner: false);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final wib = _nowWib();
    final stats = _DashboardStats.from(
      _mine,
      nowLocal: DateTime.now(),
      nowWib: wib,
    );

    final queue = _mine.where((p) => !_finalStatuses.contains(p.status)).toList()
      ..sort(_compareSchedule);

    final mineReady = !_loadingMine && !_errorMine;
    final rawName = (widget.collectorName ?? SessionScope.of(context).user?.firstName ?? '').trim();
    final name = rawName.isEmpty ? 'Petugas' : rawName;

    String metric(String loaded) => mineReady ? loaded : '-';
    String caption(String loaded) {
      if (_loadingMine) return 'Memuat…';
      if (_errorMine) return 'Gagal memuat';
      return loaded;
    }

    return RefreshIndicator(
      onRefresh: () => _refresh(showSpinner: false),
      child: PageBody(
        children: [
          PageHeader(
            eyebrow: 'Ruang petugas',
            title: 'Halo, $name!',
            description: mineReady
              ? 'Ada ${stats.todayTotal - stats.todayCompleted} tugas jemput '
                  'yang belum selesai hari ini.'
              : 'Kelola permintaan pickup dan tugas penjemputanmu.',
          ),
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: _MetricCard(
                    icon: Icons.assignment_outlined,
                    label: 'Tugas hari ini',
                    value: metric('${stats.todayTotal}'),
                    caption: caption(
                      '${stats.todayCompleted} selesai • '
                      '${stats.todayActive} aktif • '
                      '${stats.todayWaiting} menunggu',
                    ),
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: _MetricCard(
                    icon: Icons.local_shipping_outlined,
                    label: 'Pickup aktif',
                    value: metric('${stats.active}'),
                    caption: caption('Sedang dalam perjalanan'),
                  ),
                ),
              ],
            ),
          ),
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: _MetricCard(
                    icon: Icons.scale_outlined,
                    label: 'Berat terkumpul',
                    value: metric('${_formatNumber(stats.todayWeight)} kg'),
                    caption: caption(
                      'Hari ini · dari ${stats.todayCompleted} pickup selesai',
                    ),
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: _MetricCard(
                    icon: Icons.inventory_2_outlined,
                    label: 'Pickup selesai',
                    value: metric('${stats.completedThisMonth}'),
                    caption: _formatMonthYear(wib),
                  ),
                ),
              ],
            ),
          ),
          const SectionTitle(title: 'Antrean pickup'),
          _buildQueueCard(queue, stats, mineReady),
          const SectionTitle(title: 'Permintaan pickup baru'),
          _buildNewRequestsCard(),
          AppCard(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(
                  Icons.history_rounded,
                  color: AppColors.blue,
                  size: 20,
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Riwayat tugas', style: theme.textTheme.titleMedium),
                      const SizedBox(height: 2),
                      Text(
                        'Lihat pickup yang sudah kamu selesaikan.',
                        style: theme.textTheme.bodySmall,
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      TextButton(
                        onPressed: () => context.go(AppRoutes.collectorHistory),
                        child: const Text('Buka riwayat'),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildQueueCard(
    List<PickupRequest> queue,
    _DashboardStats stats,
    bool mineReady,
  ) {
    if (mineReady && queue.isEmpty) {
      return AppCard(
        child: EmptyState(
          icon: Icons.pending_actions_outlined,
          title: 'Belum ada tugas',
          message: 'Tugas yang ditugaskan kepadamu akan tampil di antrean ini.',
          action: OutlinedButton(
            onPressed: () => context.go(AppRoutes.collectorTasks),
            child: const Text('Lihat tugas saya'),
          ),
        ),
      );
    }

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _ListHeader(
            subtitle: 'Tugas yang sudah ditugaskan kepadamu',
            count: mineReady ? '${stats.active} tugas' : '',
          ),
          const SizedBox(height: AppSpacing.sm),
          if (_loadingMine)
            const _LoadingRow(text: 'Memuat tugas...')
          else if (_errorMine)
            _ErrorRow(
              text: 'Gagal memuat data tugas. Coba lagi.',
              onRetry: _loadMine,
            )
          else ...[
            for (var i = 0; i < queue.length; i++) ...[
              if (i > 0) const Divider(height: 1),
              _PickupTile(
                pickup: queue[i],
                isNew: false,
                onDetail: widget.onOpenDetail == null
                  ? null
                  : () => widget.onOpenDetail!(queue[i].id),
              ),
            ],
            const SizedBox(height: AppSpacing.sm),
            _ListFooter(
              note: 'Urut berdasarkan jadwal terdekat',
              linkLabel: 'Lihat semua tugas',
              onLink: () => context.go(AppRoutes.collectorTasks),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildNewRequestsCard() {
    final ready = !_loadingNew && !_errorNew;
    if (ready && _available.isEmpty) {
      return AppCard(
        child: EmptyState(
          icon: Icons.add_task_outlined,
          title: 'Belum ada permintaan',
          message: 'Permintaan dari penyetor di wilayah tugasmu akan muncul di sini.',
        ),
      );
    }

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _ListHeader(
            subtitle: 'Belum ada collector — terima untuk menambahkannya ke antreanmu',
            count: ready ? '${_available.length} permintaan' : '',
          ),
          const SizedBox(height: AppSpacing.sm),
          if (_loadingNew)
            const _LoadingRow(text: 'Memuat permintaan...')
          else if (_errorNew)
            _ErrorRow(
              text: 'Gagal memuat data permintaan. Coba lagi.',
              onRetry: _loadNew,
            )
          else ...[
            for (var i = 0; i < _available.length; i++) ...[
              if (i > 0) const Divider(height: 1),
              _PickupTile(
                pickup: _available[i],
                isNew: true,
                accepting: _acceptingIds.contains(_available[i].id),
                onAccept: () => _accept(_available[i]),
                onDetail: widget.onOpenDetail == null
                    ? null
                    : () => widget.onOpenDetail!(_available[i].id),
              ),
            ],
            const SizedBox(height: AppSpacing.sm),
            _ListFooter(
              note: 'Menampilkan permintaan di wilayah tugasmu',
              linkLabel: 'Lihat semua permintaan',
              onLink: () => context.go(AppRoutes.collectorTasks),
            ),
          ],
        ],
      ),
    );
  }
}

// ========== WIDGETS ==========

class _MetricCard extends StatelessWidget {
  const _MetricCard({
    required this.icon,
    required this.label,
    required this.value,
    required this.caption,
  });

  final IconData icon;
  final String label;
  final String value;
  final String caption;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: AppColors.blue, size: 22),
          const SizedBox(height: AppSpacing.sm),
          Text(label, style: theme.textTheme.bodySmall),
          const SizedBox(height: 2),
          Text(
            value,
            style: theme.textTheme.titleLarge
              ?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 2),
          Text(caption, style: theme.textTheme.bodySmall),
        ],
      ),
    );
  }
}

class _ListHeader extends StatelessWidget {
  const _ListHeader({
    required this.subtitle,
    required this.count,
  });

  final String subtitle;
  final String count;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(child: Text(subtitle, style: theme.textTheme.bodySmall)),
        if (count.isNotEmpty) ...[
          const SizedBox(width: AppSpacing.sm),
          Text(
            count,
            style: theme.textTheme.bodySmall
                ?.copyWith(fontWeight: FontWeight.w600),
          ),
        ],
      ],
    );
  }
}

class _ListFooter extends StatelessWidget {
  const _ListFooter({
    required this.note,
    required this.linkLabel,
    required this.onLink,
  });

  final String note;
  final String linkLabel;
  final VoidCallback onLink;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: AppSpacing.sm,
      children: [
        Text(note, style: theme.textTheme.bodySmall),
        TextButton(onPressed: onLink, child: Text(linkLabel)),
      ],
    );
  }
}

class _LoadingRow extends StatelessWidget {
  const _LoadingRow({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          const SizedBox(
            width: 16,
            height: 16,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
          const SizedBox(width: AppSpacing.sm),
          Text(text, style: Theme.of(context).textTheme.bodySmall),
        ],
      ),
    );
  }
}

class _ErrorRow extends StatelessWidget {
  const _ErrorRow({
    required this.text,
    required this.onRetry
  });

  final String text;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(text, style: Theme.of(context).textTheme.bodySmall),
        TextButton(onPressed: onRetry, child: const Text('Coba lagi')),
      ],
    );
  }
}

class _PickupTile extends StatelessWidget {
  const _PickupTile({
    required this.pickup,
    required this.isNew,
    this.onDetail,
    this.onAccept,
    this.accepting = false,
  });

  final PickupRequest pickup;
  final bool isNew;
  final VoidCallback? onDetail;
  final VoidCallback? onAccept;
  final bool accepting;

  String get _weightText {
    final w = pickup.status == _Status.completed
      ? pickup.actualWeight
      : pickup.estimatedWeight;
    return w == null ? '0' : w.toStringAsFixed(2);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final p = pickup;
    final badge = isNew
      ? _Badge(_badgeFor(p.status).label, _neutralBg, _neutralFg)
      : _badgeFor(p.status);
    final itemSummary = p.itemNames.isEmpty ? 'Barang belum dicatat' : p.itemNames.join(', ');
    final addressLine = p.addressDetail.isNotEmpty ? p.addressDetail : p.pickupAddress;

    return InkWell(
      onTap: onDetail,
      child: Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: AppColors.blue.withAlpha(26),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  isNew
                    ? Icons.hourglass_top_outlined
                    : Icons.local_shipping_outlined,
                  size: 19,
                  color: AppColors.blue,
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      p.id,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodyMedium
                        ?.copyWith(fontWeight: FontWeight.w600),
                    ),
                    Text(
                      addressLine,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodyMedium,
                    ),
                    Text(
                      '${_formatDateShort(p.scheduledDate)} • ${p.timeSlot} WIB • '
                      '$_weightText kg · $itemSummary',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Padding(
            padding: EdgeInsets.only(left: 36 + AppSpacing.sm),
            child: Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.sm,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: badge.bg,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    badge.label,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: badge.fg,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                if (onDetail != null)
                  TextButton(onPressed: onDetail, child: const Text('Detail')),
                if (isNew)
                  FilledButton.icon(
                    onPressed: accepting ? null : onAccept,
                    icon: accepting
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.check, size: 18),
                    label: const Text('Terima'),
                  ),
              ],
            ),
          ),
        ],
      ),
      ),
    );
  }
}