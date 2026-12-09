// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:siloak_mobile/core/widgets/app_card.dart';
import 'package:siloak_mobile/features/waste/domain/waste_type.dart';

class SubmissionItemEditor extends StatelessWidget {
  const SubmissionItemEditor({
    super.key,
    required this.wasteType,
    required this.weightController,
    required this.onWeightChanged,
    required this.onRemove,
    this.errorText,
  });

  final WasteType wasteType;
  final TextEditingController weightController;
  final ValueChanged<String> onWeightChanged;
  final VoidCallback onRemove;
  final String? errorText;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(wasteType.name, style: theme.textTheme.titleMedium),
              ),
              IconButton(
                key: ValueKey('remove-waste-${wasteType.id}'),
                tooltip: 'Hapus ${wasteType.name}',
                onPressed: onRemove,
                icon: const Icon(Icons.close),
              ),
            ],
          ),
          TextField(
            key: ValueKey('weight-${wasteType.id}'),
            controller: weightController,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            inputFormatters: [
              FilteringTextInputFormatter.allow(RegExp(r'[0-9,.]')),
            ],
            onChanged: onWeightChanged,
            decoration: InputDecoration(
              labelText: 'Perkiraan berat',
              hintText: 'Contoh: 2,5',
              suffixText: 'kg',
              errorText: errorText,
            ),
          ),
        ],
      ),
    );
  }
}
