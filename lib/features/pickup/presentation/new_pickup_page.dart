import 'package:flutter/foundation.dart' show debugPrint;
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:siloak_mobile/app/theme/app_spacing.dart';
import 'package:siloak_mobile/core/session/session_scope.dart';
import 'package:siloak_mobile/core/widgets/app_card.dart';
import 'package:siloak_mobile/core/widgets/feature_placeholder.dart';
import 'package:siloak_mobile/core/widgets/page_body.dart';
import 'package:siloak_mobile/features/pickup/data/pickup_api_client.dart';
import 'package:siloak_mobile/features/pickup/domain/pickup_detail.dart';
import 'package:siloak_mobile/features/location/domain/service_category.dart';
import 'package:siloak_mobile/features/location/presentation/address_picker.dart';
import 'package:siloak_mobile/features/pickup/presentation/pickup_ui.dart';

final RegExp _phonePattern = RegExp(r'^\+?\d{9,15}$');
final RegExp _phoneSeparators = RegExp(r'[\s\-().]');

class NewPickupPage extends StatefulWidget {
  const NewPickupPage({
    super.key,
    this.initialPhone = '',
    this.api,
    this.onUnauthorized,
  });

  final String initialPhone;
  final PickupApiClient? api;
  final VoidCallback? onUnauthorized;

  @override
  State<NewPickupPage> createState() => _NewPickupPageState();
}

class _NewPickupPageState extends State<NewPickupPage> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _addressController = TextEditingController();
  late final TextEditingController _detailController = TextEditingController();
  late final TextEditingController _phoneController = TextEditingController();
  bool _phonePrefilled = false;
  final Map<int, TextEditingController> _weightControllers = {};

  PickupOptions? _options;
  bool _loadingOptions = true;
  bool _optionsError = false;
  String? _optionsErrorDetail;

  DateTime? _date;
  String? _timeSlot;
  String? _allocation;

  String? _dateError;
  String? _slotError;
  String? _itemsError;

  bool _submitting = false;
  String? _submitError;

  /// Set when the address comes from the location module's picker; cleared
  /// once the user edits the address by hand.
  PickedLocation? _pickedLocation;

  Future<void> _pickAddress() async {
    final picked = await pickLocation(context, initial: _pickedLocation);
    if (picked == null || !mounted) return;
    setState(() {
      _pickedLocation = picked;
      _addressController.text = picked.label;
    });
  }

  late final PickupApiClient _api = widget.api ?? PickupApiClient();

  @override
  void initState() {
    super.initState();
    _loadOptions();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_phonePrefilled) return;
    _phonePrefilled = true;
    _phoneController.text = widget.initialPhone.isNotEmpty
      ? widget.initialPhone
      : (SessionScope.of(context).user?.phoneNumber ?? '');
  }

  @override
  void dispose() {
    _addressController.dispose();
    _detailController.dispose();
    _phoneController.dispose();
    for (final c in _weightControllers.values) {
      c.dispose();
    }
    if (widget.api == null) _api.close();
    super.dispose();
  }

  Future<void> _loadOptions() async {
    setState(() {
      _loadingOptions = true;
      _optionsError = false;
      _optionsErrorDetail = null;
    });
    try {
      final options = await _api.getPickupOptions();
      if (!mounted) return;
      for (final type in options.wasteTypes) {
        _weightControllers.putIfAbsent(type.id, () => TextEditingController());
      }
      setState(() {
        _options = options;
        _allocation ??= options.incentiveAllocations.isEmpty
            ? null
            : options.incentiveAllocations.first.value;
        _loadingOptions = false;
      });
    } catch (e, st) {
      debugPrint('NewPickup: gagal memuat pilihan: $e\n$st');
      if (!mounted) return;
      if (e is PickupApiException && e.isUnauthorized) {
        signOutAfterUnauthorized(context);
      }
      setState(() {
        _loadingOptions = false;
        _optionsError = true;
        _optionsErrorDetail = describePickupError(e);
      });
    }
  }

  DateTime _todayWib() {
    final now = toWib(DateTime.now());
    return DateTime(now.year, now.month, now.day);
  }

  Future<void> _pickDate(PickupOptions options) async {
    final today = _todayWib();
    final picked = await showDatePicker(
      context: context,
      initialDate: _date ?? today,
      firstDate: today,
      lastDate: today.add(Duration(days: options.maxDaysAhead)),
    );
    if (picked != null && mounted) {
      setState(() {
        _date = picked;
        _dateError = null;
      });
    }
  }

  double? _parseWeight(String text) =>
      double.tryParse(text.trim().replaceAll(',', '.'));

  Future<void> _submit(PickupOptions options) async {
    final fieldsOk = _formKey.currentState?.validate() ?? false;

    final items = <int, double>{};
    for (final type in options.wasteTypes) {
      final text = _weightControllers[type.id]?.text ?? '';
      if (text.trim().isEmpty) continue;
      final weight = _parseWeight(text);
      if (weight != null && weight > 0) items[type.id] = weight;
    }

    setState(() {
      _dateError = _date == null ? 'Pilih tanggal pickup.' : null;
      _slotError = _timeSlot == null ? 'Pilih rentang waktu.' : null;
      _itemsError = items.isEmpty ? 'Isi berat minimal satu jenis barang.' : null;
      _submitError = null;
    });

    if (!fieldsOk ||
        _date == null ||
        _timeSlot == null ||
        _allocation == null ||
        items.isEmpty) {
      return;
    }

    setState(() => _submitting = true);
    try {
      await _api.createPickup(
        pickupAddress: _addressController.text.trim(),
        addressDetail: _detailController.text.trim(),
        contactPhone: _phoneController.text.trim(),
        scheduledDate: _date!,
        timeSlot: _timeSlot!,
        incentiveAllocation: _allocation!,
        items: items,
        latitude: _pickedLocation?.latitude,
        longitude: _pickedLocation?.longitude,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(content: Text('Permintaan pickup berhasil dibuat.')),
        );
      if (context.canPop()) context.pop(true);
    } catch (e, st) {
      debugPrint('NewPickup: gagal membuat pickup: $e\n$st');
      if (!mounted) return;
      if (e is PickupApiException && e.isUnauthorized) {
        signOutAfterUnauthorized(context);
      }
      setState(() {
        _submitError = describePickupError(e) ?? 'Terjadi kesalahan. Coba lagi.';
      });
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return PageBody(children: _buildChildren(context));
  }

  List<Widget> _buildChildren(BuildContext context) {
    const header = PageHeader(
      title: 'Permintaan penjemputan',
      description: 'Isi alamat, jadwal, dan barang yang ingin dijemput petugas.',
    );

    if (_loadingOptions) {
      return const [
        header,
        AppCard(child: PickupLoadingRow(text: 'Memuat pilihan…')),
      ];
    }
    final options = _options;
    if (_optionsError || options == null) {
      return [
        header,
        AppCard(
          child: PickupErrorRow(
            text: 'Gagal memuat pilihan pickup.',
            detail: _optionsErrorDetail,
            onRetry: _loadOptions,
          ),
        ),
      ];
    }

    final textTheme = Theme.of(context).textTheme;

    return [
      header,
      Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SectionTitle(title: 'Alamat dan kontak'),
            AppCard(
              child: Column(
                children: [
                  TextFormField(
                    controller: _addressController,
                    enabled: !_submitting,
                    maxLines: 3,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: const InputDecoration(
                      labelText: 'Alamat lengkap',
                      border: OutlineInputBorder(),
                    ),
                    validator: (value) => (value ?? '').trim().length < 5
                      ? 'Alamat minimal 5 karakter.'
                      : null,
                    onChanged: (value) {
                      if (_pickedLocation != null &&
                          value != _pickedLocation!.label) {
                        setState(() => _pickedLocation = null);
                      }
                    },
                  ),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton.icon(
                      key: const Key('pickup-pick-location'),
                      onPressed: _submitting ? null : _pickAddress,
                      icon: const Icon(Icons.my_location),
                      label: const Text('Pilih dari peta atau GPS'),
                    ),
                  ),
                  if (_pickedLocation != null)
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        'Titik: ${formatCoordinates(_pickedLocation!.latitude, _pickedLocation!.longitude)}',
                        key: const Key('pickup-picked-coordinates'),
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ),
                  const SizedBox(height: AppSpacing.sm),
                  TextFormField(
                    controller: _detailController,
                    enabled: !_submitting,
                    maxLength: 255,
                    decoration: const InputDecoration(
                      labelText: 'Detail alamat (opsional)',
                      helperText: 'Nomor rumah atau patokan.',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  TextFormField(
                    controller: _phoneController,
                    enabled: !_submitting,
                    keyboardType: TextInputType.phone,
                    decoration: const InputDecoration(
                      labelText: 'Nomor HP (opsional)',
                      border: OutlineInputBorder(),
                    ),
                    validator: (value) {
                      final cleaned = (value ?? '').replaceAll(_phoneSeparators, '');
                      if (cleaned.isEmpty || _phonePattern.hasMatch(cleaned)) {
                        return null;
                      }
                      return 'Nomor telepon tidak valid.';
                    },
                  ),
                ],
              ),
            ),
            const SectionTitle(title: 'Jadwal'),
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  OutlinedButton.icon(
                    onPressed: _submitting ? null : () => _pickDate(options),
                    icon: const Icon(Icons.event_outlined),
                    label: Text(
                      _date == null
                        ? 'Pilih tanggal'
                        : formatDateLong(_date!),
                    ),
                  ),
                  if (_dateError != null) _FieldError(message: _dateError!),
                  const SizedBox(height: AppSpacing.sm),
                  Text('Rentang waktu', style: textTheme.bodySmall),
                  const SizedBox(height: 4),
                  Wrap(
                    spacing: AppSpacing.sm,
                    runSpacing: AppSpacing.sm,
                    children: [
                      for (final slot in options.timeSlots)
                        ChoiceChip(
                          label: Text(slot.label),
                          selected: _timeSlot == slot.value,
                          onSelected: _submitting
                            ? null
                            : (_) => setState(() {
                                  _timeSlot = slot.value;
                                  _slotError = null;
                                }),
                        ),
                    ],
                  ),
                  if (_slotError != null) _FieldError(message: _slotError!),
                ],
              ),
            ),
            const SectionTitle(title: 'Barang yang dijemput'),
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Isi perkiraan berat (kg) untuk jenis yang ada. '
                    'Biarkan kosong untuk jenis yang tidak ikut.',
                    style: textTheme.bodySmall,
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  for (final type in options.wasteTypes) ...[
                    _buildWeightField(type),
                    const SizedBox(height: AppSpacing.sm),
                  ],
                  if (_itemsError != null) _FieldError(message: _itemsError!),
                ],
              ),
            ),
            const SectionTitle(title: 'Insentif'),
            AppCard(
              child: Wrap(
                spacing: AppSpacing.sm,
                runSpacing: AppSpacing.sm,
                children: [
                  for (final choice in options.incentiveAllocations)
                    ChoiceChip(
                      label: Text(choice.label),
                      selected: _allocation == choice.value,
                      onSelected: _submitting
                        ? null
                        : (_) => setState(() => _allocation = choice.value),
                    ),
                ],
              ),
            ),
            if (_submitError != null) ...[
              const SizedBox(height: AppSpacing.sm),
              PickupErrorBanner(message: _submitError!),
            ],
            const SizedBox(height: AppSpacing.sm),
            FilledButton(
              onPressed: _submitting ? null : () => _submit(options),
              child: Text(_submitting ? 'Mengirim…' : 'Kirim permintaan'),
            ),
          ],
        ),
      ),
    ];
  }

  Widget _buildWeightField(WasteTypeOption type) {
    final title =
        type.category.isEmpty ? type.name : '${type.category} · ${type.name}';
    final rate = type.ratePerKg;

    return TextFormField(
      controller: _weightControllers[type.id],
      enabled: !_submitting,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      decoration: InputDecoration(
        labelText: title,
        suffixText: 'kg',
        helperText: rate == null ? null : 'Tarif ${formatRupiah(rate)} / kg',
        border: const OutlineInputBorder(),
      ),
      validator: (value) {
        final text = (value ?? '').trim();
        if (text.isEmpty) return null;
        final weight = _parseWeight(text);
        if (weight == null) return 'Isi berat dengan angka.';
        if (weight < 0.01) return 'Berat minimal 0.01 kg.';
        if (weight > 999999.99) return 'Berat terlalu besar.';
        return null;
      },
    );
  }
}

class _FieldError extends StatelessWidget {
  const _FieldError({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Text(
        message,
        style: Theme.of(context).textTheme.bodySmall?.copyWith(
          color: kPickupDangerColor,
        ),
      ),
    );
  }
}