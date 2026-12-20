import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../../../../app/theme/app_tokens.dart';
import '../../../../core/errors/exception_mapper.dart';
import '../../../../core/errors/failures.dart';
import '../../../../shared/components/app_page_container.dart';
import '../../data/utils/stock_transfer_qr_payload.dart';
import '../../domain/entities/stock_transfer.dart';
import '../../domain/repositories/stock_transfer_repository.dart';

class StockTransferQrScanPage extends StatefulWidget {
  const StockTransferQrScanPage({
    super.key,
    required this.repository,
    required this.shopId,
    this.receivableTransfers = const [],
  });

  final StockTransferRepository repository;
  final int shopId;
  final List<StockTransfer> receivableTransfers;

  @override
  State<StockTransferQrScanPage> createState() =>
      _StockTransferQrScanPageState();
}

class _StockTransferQrScanPageState extends State<StockTransferQrScanPage> {
  final MobileScannerController _controller = MobileScannerController();
  final TextEditingController _manualController = TextEditingController();
  bool _processing = false;
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    _manualController.dispose();
    super.dispose();
  }

  Future<void> _onDetect(BarcodeCapture capture) async {
    if (_processing) return;
    final raw = capture.barcodes.firstOrNull?.rawValue;
    if (raw == null || raw.isEmpty) return;
    await _resolvePayload(raw);
  }

  Future<void> _resolvePayload(String raw) async {
    if (_processing) return;
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return;

    setState(() {
      _processing = true;
      _error = null;
    });

    try {
      final intent = await widget.repository.resolveQrReceiveIntent(
        rawPayload: trimmed,
        destinationShopId: widget.shopId,
      );
      if (!mounted) return;
      Navigator.pop(context, intent);
    } on Failure catch (e) {
      if (!mounted) return;
      setState(() {
        _processing = false;
        _error = friendlyErrorMessage(e);
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _processing = false;
        _error = 'QR illisible.';
      });
    }
  }

  Future<void> _submitManualCode() async {
    final trimmed = _manualController.text.trim();
    if (trimmed.isEmpty) {
      setState(() => _error = 'Saisissez un code QR ou une référence transfert.');
      return;
    }

    if (trimmed.startsWith(StockTransferQrPayload.prefix)) {
      await _resolvePayload(trimmed);
      return;
    }

    final needle = trimmed.toLowerCase();
    final exactMatches = widget.receivableTransfers
        .where((t) => t.reference.trim().toLowerCase() == needle)
        .toList();
    final partialMatches = exactMatches.isNotEmpty
        ? exactMatches
        : widget.receivableTransfers
            .where((t) => t.reference.toLowerCase().contains(needle))
            .toList();

    if (partialMatches.isEmpty) {
      setState(() {
        _error = 'Aucun transfert réceptionnable trouvé pour « $trimmed ».';
      });
      return;
    }
    if (partialMatches.length > 1) {
      setState(() {
        _error = 'Plusieurs transferts correspondent à « $trimmed ». '
            'Précisez la référence exacte ou cliquez un badge ci-dessous.';
      });
      return;
    }

    _selectTransfer(partialMatches.first);
  }

  void _selectTransfer(StockTransfer transfer) {
    final quantities = <int, int>{};
    for (final item in transfer.items ?? const <StockTransferItem>[]) {
      final remaining = item.quantityPendingReceive > 0
          ? item.quantityPendingReceive
          : item.quantityRequested;
      if (remaining > 0) {
        quantities[item.id] = remaining;
      }
    }
    Navigator.pop(
      context,
      StockTransferQrReceiveIntent(
        transferId: transfer.id,
        reference: transfer.reference,
        shipmentLabel: 'Saisie manuelle',
        quantitiesByItemId: quantities,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final transfers = widget.receivableTransfers;

    return Scaffold(
      appBar: AppBar(title: const Text('Réception par QR ou référence')),
      body: AppPageContainer(
        maxWidth: 760,
        padding: EdgeInsets.zero,
        child: Column(
          children: [
            Expanded(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  MobileScanner(
                    controller: _controller,
                    onDetect: _onDetect,
                    errorBuilder: (context, error, _) {
                      return Container(
                        color: scheme.surfaceContainerHighest,
                        alignment: Alignment.center,
                        padding: const EdgeInsets.all(AppSpacing.lg),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.no_photography_outlined,
                              size: 48,
                              color: scheme.onSurfaceVariant,
                            ),
                            const SizedBox(height: AppSpacing.sm),
                            Text(
                              'Caméra indisponible sur cet appareil',
                              style: Theme.of(context).textTheme.titleMedium,
                              textAlign: TextAlign.center,
                            ),
                            const SizedBox(height: AppSpacing.xs),
                            Text(
                              'Collez le code QR reçu ou saisissez la référence du transfert ci-dessous.',
                              textAlign: TextAlign.center,
                              style: Theme.of(context)
                                  .textTheme
                                  .bodySmall
                                  ?.copyWith(color: scheme.onSurfaceVariant),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                  if (_processing)
                    const ColoredBox(
                      color: Colors.black45,
                      child: Center(child: CircularProgressIndicator()),
                    ),
                ],
              ),
            ),
            if (_error != null)
              Container(
                width: double.infinity,
                color: Colors.red.shade50,
                padding: const EdgeInsets.all(AppSpacing.md),
                child: Text(
                  _error!,
                  style: TextStyle(color: Colors.red.shade900),
                ),
              ),
            SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.md),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'Scannez le QR ou collez le code / référence manuellement :',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _manualController,
                            textInputAction: TextInputAction.done,
                            onSubmitted: (_) => _submitManualCode(),
                            decoration: const InputDecoration(
                              hintText: 'Ex: arike:trf:... ou TRF-2026-0001',
                              border: OutlineInputBorder(),
                              isDense: true,
                              prefixIcon: Icon(Icons.qr_code_2),
                            ),
                          ),
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        FilledButton.icon(
                          onPressed: _processing ? null : _submitManualCode,
                          icon: const Icon(Icons.check_rounded, size: 18),
                          label: const Text('Valider'),
                        ),
                      ],
                    ),
                    if (transfers.isNotEmpty) ...[
                      const SizedBox(height: AppSpacing.sm),
                      SizedBox(
                        height: 36,
                        child: ListView.separated(
                          scrollDirection: Axis.horizontal,
                          itemCount: transfers.length,
                          separatorBuilder: (_, _) =>
                              const SizedBox(width: AppSpacing.xs),
                          itemBuilder: (context, index) {
                            final t = transfers[index];
                            return ActionChip(
                              avatar: const Icon(
                                Icons.local_shipping_outlined,
                                size: 16,
                              ),
                              label: Text('${t.reference} (${t.sourceShopLabel})'),
                              onPressed: _processing
                                  ? null
                                  : () => _selectTransfer(t),
                            );
                          },
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

typedef StockTransferQrScanResult = StockTransferQrReceiveIntent;
