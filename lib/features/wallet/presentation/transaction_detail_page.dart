import 'package:flutter/material.dart';
import 'package:siloak_mobile/app/theme/app_colors.dart';
import 'package:siloak_mobile/features/wallet/data/wallet_api_client.dart';
import 'package:siloak_mobile/features/wallet/domain/wallet_formatters.dart';
import 'package:siloak_mobile/features/wallet/domain/wallet_models.dart';

class TransactionDetailPage extends StatefulWidget {
  const TransactionDetailPage({super.key, required this.transactionId});

  final String transactionId;

  @override
  State<TransactionDetailPage> createState() => _TransactionDetailPageState();
}

class _TransactionDetailPageState extends State<TransactionDetailPage> {
  final _api = WalletApiClient();

  WalletTransactionItem? _tx;
  bool _isLoading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadTransaction();
  }

  @override
  void dispose() {
    _api.close();
    super.dispose();
  }

  Future<void> _loadTransaction() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final summary = await _api.fetchSummary();
      final targetId = int.tryParse(widget.transactionId);
      WalletTransactionItem? match;
      for (final item in summary.transactions) {
        if (item.id == targetId) {
          match = item;
          break;
        }
      }

      if (!mounted) return;
      setState(() {
        _tx = match;
        _error = match == null ? 'Transaksi tidak ditemukan.' : null;
        _isLoading = false;
      });
    } on WalletApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.message;
        _isLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = 'Gagal memuat detail transaksi.';
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_error != null || _tx == null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                _error ?? 'Transaksi tidak ditemukan.',
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 12),
              FilledButton(
                onPressed: _loadTransaction,
                child: const Text('Muat ulang'),
              ),
            ],
          ),
        ),
      );
    }

    final tx = _tx!;
    final isCredit = tx.isCredit;
    final (statusBg, statusFg) = switch (tx.status) {
      'success' => (AppColors.successBackground, AppColors.success),
      'pending' => (AppColors.warningBackground, AppColors.warning),
      'failed' => (AppColors.dangerBackground, AppColors.danger),
      _ => (AppColors.surfaceSoft, AppColors.textMuted),
    };

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: AppColors.border),
            ),
            child: Column(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: statusBg,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    tx.statusLabel,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: statusFg,
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  WalletFormatters.rupiah(
                    tx.amount,
                    withSign: true,
                    isCredit: isCredit,
                  ),
                  style: TextStyle(
                    fontSize: 28,
                    fontWeight: FontWeight.w700,
                    color: isCredit ? AppColors.success : AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  tx.typeLabel,
                  style: const TextStyle(
                    fontSize: 14,
                    color: AppColors.textMuted,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: AppColors.border),
            ),
            child: Column(
              children: [
                _DetailRow(label: 'ID Transaksi', value: '#${tx.id}'),
                const Divider(height: 20),
                _DetailRow(
                  label: 'Waktu',
                  value: WalletFormatters.dateTime(tx.createdAt),
                ),
                const Divider(height: 20),
                _DetailRow(
                  label: 'Deskripsi',
                  value: tx.description.isNotEmpty ? tx.description : '-',
                ),
                if (tx.destination.isNotEmpty) ...[
                  const Divider(height: 20),
                  _DetailRow(label: 'Tujuan', value: tx.destination),
                ],
                if (tx.reference.isNotEmpty) ...[
                  const Divider(height: 20),
                  _DetailRow(label: 'Referensi', value: tx.reference),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 110,
          child: Text(
            label,
            style: const TextStyle(fontSize: 13, color: AppColors.textMuted),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            value,
            textAlign: TextAlign.right,
            style: const TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w600,
              color: AppColors.textPrimary,
            ),
          ),
        ),
      ],
    );
  }
}
