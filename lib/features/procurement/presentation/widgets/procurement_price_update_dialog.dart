import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../app/theme/app_tokens.dart';
import '../../../../core/utils/currency_formatter.dart';
import '../../../inventory/domain/entities/product_pricing_entities.dart';
import '../../../inventory/domain/services/product_pricing_service.dart';

/// Dialogue affiché lorsqu'un coût d'achat diffère du dernier connu.
class ProcurementPriceUpdateDialog extends StatefulWidget {
  const ProcurementPriceUpdateDialog({
    super.key,
    required this.change,
    required this.pricingService,
  });

  final ProcurementCostChange change;
  final ProductPricingService pricingService;

  static Future<ProcurementPriceDecision?> show(
    BuildContext context, {
    required ProcurementCostChange change,
    ProductPricingService? pricingService,
  }) {
    return showDialog<ProcurementPriceDecision>(
      context: context,
      barrierDismissible: false,
      builder: (_) => ProcurementPriceUpdateDialog(
        change: change,
        pricingService: pricingService ?? const ProductPricingService(),
      ),
    );
  }

  @override
  State<ProcurementPriceUpdateDialog> createState() =>
      _ProcurementPriceUpdateDialogState();
}

class _ProcurementPriceUpdateDialogState
    extends State<ProcurementPriceUpdateDialog> {
  late ProcurementPriceDecisionType _selected;
  late final TextEditingController _priceController;
  int? _suggestedPrice;

  @override
  void initState() {
    super.initState();
    _suggestedPrice = widget.pricingService.calculateSuggestedSalePrice(
      unitCost: widget.change.newUnitCost,
      mode: widget.change.pricingMode,
      marginValue: widget.change.marginValue,
    );
    _selected = _suggestedPrice != null
        ? ProcurementPriceDecisionType.applySuggested
        : ProcurementPriceDecisionType.keepCurrent;
    _priceController = TextEditingController(
      text: '${_suggestedPrice ?? widget.change.currentPriceSell}',
    );
  }

  @override
  void dispose() {
    _priceController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final change = widget.change;
    final pct = change.costChangePercent;
    final pctLabel = pct != null
        ? '${pct >= 0 ? '+' : ''}${pct.toStringAsFixed(1)} %'
        : 'nouveau prix d\'achat';

    return AlertDialog(
      title: Text('Prix d\'achat modifié — ${change.productName}'),
      content: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Le prix d\'achat a changé ($pctLabel). '
              'Souhaitez-vous ajuster le prix de vente ?',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: AppSpacing.md),
            _CostRow(
              label: 'Ancien prix d\'achat',
              value: formatFcfa(change.previousUnitCost),
            ),
            _CostRow(
              label: 'Nouveau prix d\'achat',
              value: formatFcfa(change.newUnitCost),
            ),
            _CostRow(
              label: 'Prix de vente actuel',
              value: formatFcfa(change.currentPriceSell),
            ),
            if (_suggestedPrice != null) ...[
              const SizedBox(height: AppSpacing.sm),
              _CostRow(
                label: 'Prix de vente conseillé',
                value: formatFcfa(_suggestedPrice!),
                emphasized: true,
              ),
            ],
            const SizedBox(height: AppSpacing.md),
            RadioListTile<ProcurementPriceDecisionType>(
              dense: true,
              contentPadding: EdgeInsets.zero,
              title: const Text('Conserver le prix de vente actuel'),
              value: ProcurementPriceDecisionType.keepCurrent,
              groupValue: _selected,
              onChanged: (v) => setState(() => _selected = v!),
            ),
            if (_suggestedPrice != null)
              RadioListTile<ProcurementPriceDecisionType>(
                dense: true,
                contentPadding: EdgeInsets.zero,
                title: Text(
                  'Appliquer le prix conseillé (${formatFcfa(_suggestedPrice!)})',
                ),
                value: ProcurementPriceDecisionType.applySuggested,
                groupValue: _selected,
                onChanged: (v) => setState(() => _selected = v!),
              ),
            RadioListTile<ProcurementPriceDecisionType>(
              dense: true,
              contentPadding: EdgeInsets.zero,
              title: const Text('Saisir un nouveau prix de vente'),
              value: ProcurementPriceDecisionType.updateManual,
              groupValue: _selected,
              onChanged: (v) => setState(() => _selected = v!),
            ),
            if (_selected == ProcurementPriceDecisionType.updateManual) ...[
              const SizedBox(height: AppSpacing.xs),
              TextField(
                controller: _priceController,
                decoration: const InputDecoration(
                  labelText: 'Nouveau prix de vente (FCFA)',
                  border: OutlineInputBorder(),
                ),
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              ),
            ],
            RadioListTile<ProcurementPriceDecisionType>(
              dense: true,
              contentPadding: EdgeInsets.zero,
              title: const Text('Décider plus tard'),
              value: ProcurementPriceDecisionType.decideLater,
              groupValue: _selected,
              onChanged: (v) => setState(() => _selected = v!),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Annuler'),
        ),
        FilledButton(
          onPressed: _submit,
          child: const Text('Valider'),
        ),
      ],
    );
  }

  void _submit() {
    int? newPrice;
    switch (_selected) {
      case ProcurementPriceDecisionType.keepCurrent:
      case ProcurementPriceDecisionType.decideLater:
        break;
      case ProcurementPriceDecisionType.applySuggested:
        newPrice = _suggestedPrice;
        break;
      case ProcurementPriceDecisionType.updateManual:
        newPrice = int.tryParse(_priceController.text.trim());
        if (newPrice == null || newPrice <= 0) return;
        break;
    }

    Navigator.pop(
      context,
      ProcurementPriceDecision(
        productId: widget.change.productId,
        type: _selected,
        newPriceSell: newPrice,
      ),
    );
  }
}

class ProcurementBatchPriceUpdateDialog extends StatefulWidget {
  const ProcurementBatchPriceUpdateDialog({
    super.key,
    required this.changes,
    required this.pricingService,
  });

  final List<ProcurementCostChange> changes;
  final ProductPricingService pricingService;

  static Future<List<ProcurementPriceDecision>?> show(
    BuildContext context, {
    required List<ProcurementCostChange> changes,
    ProductPricingService? pricingService,
  }) {
    return showDialog<List<ProcurementPriceDecision>>(
      context: context,
      barrierDismissible: false,
      builder: (_) => ProcurementBatchPriceUpdateDialog(
        changes: changes,
        pricingService: pricingService ?? const ProductPricingService(),
      ),
    );
  }

  @override
  State<ProcurementBatchPriceUpdateDialog> createState() =>
      _ProcurementBatchPriceUpdateDialogState();
}

class _BatchLineState {
  _BatchLineState({
    required this.change,
    required this.suggestedPrice,
    required this.selected,
    required this.controller,
  });

  final ProcurementCostChange change;
  final int? suggestedPrice;
  ProcurementPriceDecisionType selected;
  final TextEditingController controller;
}

class _ProcurementBatchPriceUpdateDialogState
    extends State<ProcurementBatchPriceUpdateDialog> {
  late final List<_BatchLineState> _lines;

  @override
  void initState() {
    super.initState();
    _lines = widget.changes.map((change) {
      final suggested = widget.pricingService.calculateSuggestedSalePrice(
        unitCost: change.newUnitCost,
        mode: change.pricingMode,
        marginValue: change.marginValue,
      );
      return _BatchLineState(
        change: change,
        suggestedPrice: suggested,
        selected: suggested != null
            ? ProcurementPriceDecisionType.applySuggested
            : ProcurementPriceDecisionType.keepCurrent,
        controller: TextEditingController(
          text: '${suggested ?? change.currentPriceSell}',
        ),
      );
    }).toList();
  }

  @override
  void dispose() {
    for (final line in _lines) {
      line.controller.dispose();
    }
    super.dispose();
  }

  void _applyAllMode(ProcurementPriceDecisionType mode) {
    setState(() {
      for (final line in _lines) {
        if (mode == ProcurementPriceDecisionType.applySuggested &&
            line.suggestedPrice == null) {
          line.selected = ProcurementPriceDecisionType.keepCurrent;
        } else {
          line.selected = mode;
        }
      }
    });
  }

  void _submit() {
    final decisions = <ProcurementPriceDecision>[];
    for (final line in _lines) {
      int? newPrice;
      switch (line.selected) {
        case ProcurementPriceDecisionType.keepCurrent:
        case ProcurementPriceDecisionType.decideLater:
          break;
        case ProcurementPriceDecisionType.applySuggested:
          newPrice = line.suggestedPrice;
          break;
        case ProcurementPriceDecisionType.updateManual:
          newPrice = int.tryParse(line.controller.text.trim());
          if (newPrice == null || newPrice <= 0) return;
          break;
      }
      decisions.add(
        ProcurementPriceDecision(
          productId: line.change.productId,
          type: line.selected,
          newPriceSell: newPrice,
        ),
      );
    }
    Navigator.pop(context, decisions);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final hasAnySuggested = _lines.any((l) => l.suggestedPrice != null);

    return AlertDialog(
      title: Text(
        'Révision des prix (${_lines.length} produit${_lines.length > 1 ? 's' : ''})',
      ),
      content: SizedBox(
        width: 560,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Le coût d\'achat a évolué sur les articles ci-dessous. '
                'Choisissez la mise à jour à appliquer en une seule validation :',
                style: Theme.of(context).textTheme.bodySmall,
              ),
              if (_lines.length > 1) ...[
                const SizedBox(height: AppSpacing.sm),
                Wrap(
                  spacing: AppSpacing.xs,
                  runSpacing: AppSpacing.xs,
                  children: [
                    if (hasAnySuggested)
                      OutlinedButton.icon(
                        onPressed: () => _applyAllMode(
                          ProcurementPriceDecisionType.applySuggested,
                        ),
                        icon: const Icon(Icons.auto_fix_high, size: 16),
                        label: const Text('Appliquer conseillés'),
                      ),
                    OutlinedButton.icon(
                      onPressed: () => _applyAllMode(
                        ProcurementPriceDecisionType.keepCurrent,
                      ),
                      icon: const Icon(Icons.lock_outline, size: 16),
                      label: const Text('Conserver tous'),
                    ),
                  ],
                ),
              ],
              const SizedBox(height: AppSpacing.sm),
              for (var index = 0; index < _lines.length; index++) ...[
                if (index > 0) const SizedBox(height: AppSpacing.xs),
                _buildLineCard(context, scheme, _lines[index]),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Annuler'),
        ),
        FilledButton.icon(
          onPressed: _submit,
          icon: const Icon(Icons.check_rounded, size: 18),
          label: const Text('Tout valider'),
        ),
      ],
    );
  }

  Widget _buildLineCard(
    BuildContext context,
    ColorScheme scheme,
    _BatchLineState line,
  ) {
    final c = line.change;
    final pct = c.costChangePercent;
    final pctLabel = pct != null
        ? '${pct >= 0 ? '+' : ''}${pct.toStringAsFixed(1)} %'
        : 'nouveau coût';

    return Container(
      padding: const EdgeInsets.all(AppSpacing.sm),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(
          color: scheme.outlineVariant.withValues(alpha: 0.6),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  c.productName,
                  style: Theme.of(context)
                      .textTheme
                      .titleSmall
                      ?.copyWith(fontWeight: FontWeight.w700),
                ),
              ),
              Text(
                pctLabel,
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      color: scheme.primary,
                      fontWeight: FontWeight.w700,
                    ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            'Achat : ${formatFcfa(c.previousUnitCost)} → ${formatFcfa(c.newUnitCost)} · '
            'Vente actuelle : ${formatFcfa(c.currentPriceSell)}',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: AppSpacing.xs),
          DropdownButtonFormField<ProcurementPriceDecisionType>(
            initialValue: line.selected,
            isExpanded: true,
            decoration: const InputDecoration(
              labelText: 'Décision prix de vente',
              isDense: true,
              border: OutlineInputBorder(),
            ),
            items: [
              const DropdownMenuItem(
                value: ProcurementPriceDecisionType.keepCurrent,
                child: Text('Conserver le prix actuel'),
              ),
              if (line.suggestedPrice != null)
                DropdownMenuItem(
                  value: ProcurementPriceDecisionType.applySuggested,
                  child: Text(
                    'Appliquer conseillé (${formatFcfa(line.suggestedPrice!)})',
                  ),
                ),
              const DropdownMenuItem(
                value: ProcurementPriceDecisionType.updateManual,
                child: Text('Saisir un nouveau prix'),
              ),
              const DropdownMenuItem(
                value: ProcurementPriceDecisionType.decideLater,
                child: Text('Décider plus tard'),
              ),
            ],
            onChanged: (v) {
              if (v != null) {
                setState(() => line.selected = v);
              }
            },
          ),
          if (line.selected == ProcurementPriceDecisionType.updateManual) ...[
            const SizedBox(height: AppSpacing.xs),
            TextField(
              controller: line.controller,
              decoration: const InputDecoration(
                labelText: 'Nouveau prix de vente (FCFA)',
                isDense: true,
                border: OutlineInputBorder(),
              ),
              keyboardType: TextInputType.number,
              inputFormatters: [
                FilteringTextInputFormatter.digitsOnly,
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _CostRow extends StatelessWidget {
  const _CostRow({
    required this.label,
    required this.value,
    this.emphasized = false,
  });

  final String label;
  final String value;
  final bool emphasized;

  @override
  Widget build(BuildContext context) {
    final style = emphasized
        ? Theme.of(context).textTheme.bodyMedium?.copyWith(
              fontWeight: FontWeight.w700,
              color: Theme.of(context).colorScheme.primary,
            )
        : Theme.of(context).textTheme.bodyMedium;

    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.xs),
      child: Row(
        children: [
          Expanded(child: Text(label, style: Theme.of(context).textTheme.bodySmall)),
          Text(value, style: style),
        ],
      ),
    );
  }
}
