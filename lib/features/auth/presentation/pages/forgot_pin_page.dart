import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../app/di/injection_container.dart';
import '../../../../app/theme/app_tokens.dart';
import '../../../../core/errors/auth_error_humanizer.dart';
import '../../../../core/errors/exception_mapper.dart';
import '../../../../core/errors/failures.dart';
import '../../../../core/responsive/responsive_builder.dart';
import '../../../../core/utils/phone_util.dart';
import '../../../../shared/components/ui_primitives.dart';
import '../../domain/entities/auth_entities.dart';
import '../../domain/usecases/auth_usecases.dart';
import '../bloc/auth_bloc.dart';
import '../widgets/auth_split_layout.dart';
import '../widgets/pin_pad.dart';

/// Récupération PIN : WhatsApp OTP puis définition d'un nouveau code.
class ForgotPinPage extends StatefulWidget {
  const ForgotPinPage({
    super.key,
    required this.shopId,
    this.userId,
    this.serverShopId,
    this.serverUserId,
  });

  final int shopId;
  final int? userId;
  final int? serverShopId;
  final int? serverUserId;

  @override
  State<ForgotPinPage> createState() => _ForgotPinPageState();
}

class _ForgotPinPageState extends State<ForgotPinPage> {
  static const _minPinLength = 4;
  static const _maxPinLength = 6;

  final _phoneController = TextEditingController();
  final _codeController = TextEditingController();
  final _pinFocusNode = FocusNode();

  _ForgotPinStep _step = _ForgotPinStep.phone;
  bool _submitting = false;
  String? _error;
  String? _maskedPhone;
  String? _devCode;
  String? _verificationToken;
  int? _resolvedServerShopId;
  int? _resolvedServerUserId;

  String _pin = '';
  String _confirmPin = '';
  bool _confirmingPin = false;

  @override
  void dispose() {
    _phoneController.dispose();
    _codeController.dispose();
    _pinFocusNode.dispose();
    super.dispose();
  }

  Future<void> _requestOtp() async {
    final phone = normalizeBeninPhone(_phoneController.text.trim());
    if (phone.isEmpty) return;

    setState(() {
      _submitting = true;
      _error = null;
    });

    try {
      final result = await sl<RequestWhatsappOtp>()(phone: phone);
      if (!mounted) return;
      setState(() {
        _step = _ForgotPinStep.code;
        _maskedPhone = result.maskedPhone;
        _devCode = result.devCode;
        _submitting = false;
      });
    } on Failure catch (failure) {
      if (!mounted) return;
      setState(() {
        _error = humanizeAuthErrorMessage(failure.message);
        _submitting = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = friendlyErrorMessage(error);
        _submitting = false;
      });
    }
  }

  Future<void> _verifyOtp() async {
    final phone = normalizeBeninPhone(_phoneController.text.trim());
    final code = _codeController.text.trim();
    if (phone.isEmpty || code.isEmpty) return;

    setState(() {
      _submitting = true;
      _error = null;
    });

    try {
      final result = await sl<VerifyWhatsappOtp>()(phone: phone, code: code);
      AuthMembership? membership;
      final targetServerShop = widget.serverShopId ?? widget.shopId;
      for (final candidate in result.memberships) {
        if (!candidate.coversServerShop(targetServerShop)) continue;
        if (widget.serverUserId != null &&
            candidate.userId != widget.serverUserId) {
          continue;
        }
        membership = candidate;
        break;
      }
      membership ??= result.memberships.length == 1
          ? result.memberships.first
          : null;
      if (membership == null) {
        throw const UnauthorizedFailure(
          'Ce numéro n\'a pas accès à cette boutique.',
        );
      }

      if (!mounted) return;
      setState(() {
        _verificationToken = result.verificationToken;
        _resolvedServerShopId = targetServerShop;
        _resolvedServerUserId = membership!.userId;
        _step = _ForgotPinStep.newPin;
        _submitting = false;
        _pin = '';
        _confirmPin = '';
        _confirmingPin = false;
      });
    } on Failure catch (failure) {
      if (!mounted) return;
      setState(() {
        _error = humanizeAuthErrorMessage(failure.message);
        _submitting = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = friendlyErrorMessage(error);
        _submitting = false;
      });
    }
  }

  Future<void> _submitNewPin() async {
    if (_pin.length < _minPinLength || _pin != _confirmPin) return;
    final token = _verificationToken;
    final serverShopId = _resolvedServerShopId;
    final serverUserId = _resolvedServerUserId;
    if (token == null || serverShopId == null || serverUserId == null) return;

    setState(() {
      _submitting = true;
      _error = null;
    });

    try {
      final session = await sl<ResetPinWithWhatsappOtp>()(
        verificationToken: token,
        serverShopId: serverShopId,
        serverUserId: serverUserId,
        newPin: _pin,
      );
      if (!mounted) return;
      context.read<AuthBloc>().add(AuthSessionRestored(session));
      Navigator.of(context).popUntil((route) => route.isFirst);
    } on Failure catch (failure) {
      if (!mounted) return;
      setState(() {
        _error = humanizeAuthErrorMessage(failure.message);
        _submitting = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = friendlyErrorMessage(error);
        _submitting = false;
      });
    }
  }

  void _onPinDigit(String digit) {
    if (_submitting) return;
    if (_confirmingPin) {
      if (_confirmPin.length >= _pin.length) return;
      setState(() {
        _error = null;
        _confirmPin += digit;
      });
      if (_confirmPin.length == _pin.length) _validateAndSubmitConfirmPin();
      return;
    }
    if (_pin.length >= _maxPinLength) return;
    setState(() {
      _error = null;
      _pin += digit;
    });
    if (_pin.length == _maxPinLength) {
      setState(() => _confirmingPin = true);
    }
  }

  void _advanceFromInitialPin() {
    if (_pin.length < _minPinLength) {
      setState(() => _error = 'Minimum $_minPinLength chiffres requis.');
      return;
    }
    setState(() {
      _error = null;
      _confirmingPin = true;
    });
  }

  void _validateAndSubmitConfirmPin() {
    if (_confirmPin.length < _minPinLength) {
      setState(() => _error = 'Confirmez votre code PIN.');
      return;
    }
    if (_confirmPin != _pin) {
      setState(() {
        _error = 'Les deux codes PIN ne correspondent pas.';
        _confirmPin = '';
      });
      return;
    }
    _submitNewPin();
  }

  KeyEventResult _handlePinKeyEvent(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent || _submitting) return KeyEventResult.ignored;
    final key = event.logicalKey;
    final digit = switch (key) {
      LogicalKeyboardKey.digit0 || LogicalKeyboardKey.numpad0 => '0',
      LogicalKeyboardKey.digit1 || LogicalKeyboardKey.numpad1 => '1',
      LogicalKeyboardKey.digit2 || LogicalKeyboardKey.numpad2 => '2',
      LogicalKeyboardKey.digit3 || LogicalKeyboardKey.numpad3 => '3',
      LogicalKeyboardKey.digit4 || LogicalKeyboardKey.numpad4 => '4',
      LogicalKeyboardKey.digit5 || LogicalKeyboardKey.numpad5 => '5',
      LogicalKeyboardKey.digit6 || LogicalKeyboardKey.numpad6 => '6',
      LogicalKeyboardKey.digit7 || LogicalKeyboardKey.numpad7 => '7',
      LogicalKeyboardKey.digit8 || LogicalKeyboardKey.numpad8 => '8',
      LogicalKeyboardKey.digit9 || LogicalKeyboardKey.numpad9 => '9',
      _ => null,
    };
    if (digit != null) {
      _onPinDigit(digit);
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.backspace) {
      _onPinBackspace();
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.enter || key == LogicalKeyboardKey.numpadEnter) {
      if (_confirmingPin) {
        _validateAndSubmitConfirmPin();
      } else {
        _advanceFromInitialPin();
      }
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  void _onPinBackspace() {
    if (_confirmingPin) {
      if (_confirmPin.isEmpty) {
        setState(() {
          _confirmingPin = false;
          if (_pin.isNotEmpty) {
            _pin = _pin.substring(0, _pin.length - 1);
          }
        });
        return;
      }
      setState(
        () => _confirmPin = _confirmPin.substring(0, _confirmPin.length - 1),
      );
      return;
    }
    if (_pin.isEmpty) return;
    setState(() => _pin = _pin.substring(0, _pin.length - 1));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      resizeToAvoidBottomInset: true,
      appBar: AppBar(title: const Text('PIN oublié')),
      body: GradientBackground(
        child: SafeArea(
          child: AuthSplitLayout(
            heroIcon: Icons.lock_reset_outlined,
            heroTitle: 'Réinitialiser votre PIN',
            heroSubtitle:
                'Vérifiez votre identité via WhatsApp puis choisissez un nouveau code.',
            points: const [
              AuthHeroPoint(
                icon: Icons.phone_android_outlined,
                title: '1. Numéro WhatsApp',
                subtitle: 'Saisissez le numéro lié à votre compte.',
              ),
              AuthHeroPoint(
                icon: Icons.sms_outlined,
                title: '2. Code de vérification',
                subtitle: 'Entrez le code reçu sur WhatsApp.',
              ),
              AuthHeroPoint(
                icon: Icons.pin_outlined,
                title: '3. Nouveau PIN',
                subtitle: 'Définissez et confirmez votre nouveau code.',
              ),
            ],
            child: ResponsivePage(
              maxWidth: 480,
              expandHeight: true,
              child: switch (_step) {
                _ForgotPinStep.phone => _buildPhoneStep(context),
                _ForgotPinStep.code => _buildCodeStep(context),
                _ForgotPinStep.newPin => _buildNewPinStep(context),
              },
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildScrollableFormStep({
    required BuildContext context,
    required List<Widget> children,
    required VoidCallback? onSubmit,
    required String submitLabel,
  }) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final bottomInset = MediaQuery.viewInsetsOf(context).bottom;

        return SingleChildScrollView(
          padding: EdgeInsets.only(bottom: bottomInset + AppSpacing.lg),
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: constraints.maxHeight),
            child: IntrinsicHeight(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  ...children,
                  const Spacer(),
                  FilledButton(
                    onPressed: _submitting ? null : onSubmit,
                    child: _submitting
                        ? const SizedBox(
                            height: 22,
                            width: 22,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : Text(submitLabel),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildPhoneStep(BuildContext context) {
    return _buildScrollableFormStep(
      context: context,
      onSubmit: _requestOtp,
      submitLabel: 'Envoyer le code',
      children: [
        const PageHeader(
          icon: Icons.chat_outlined,
          title: 'Vérification WhatsApp',
          subtitle:
              'Recevez un code sur le numéro enregistré pour définir un nouveau PIN.',
        ),
        const SizedBox(height: AppSpacing.xl),
        TextField(
          controller: _phoneController,
          decoration: const InputDecoration(
            labelText: 'Numéro WhatsApp',
            prefixIcon: Icon(Icons.phone_outlined),
          ),
          keyboardType: TextInputType.phone,
          textInputAction: TextInputAction.done,
          onSubmitted: (_) {
            if (!_submitting) _requestOtp();
          },
        ),
        if (_error != null) ...[
          const SizedBox(height: AppSpacing.sm),
          ErrorBanner(message: _error!),
        ],
      ],
    );
  }

  Widget _buildCodeStep(BuildContext context) {
    return _buildScrollableFormStep(
      context: context,
      onSubmit: _verifyOtp,
      submitLabel: 'Continuer',
      children: [
        const PageHeader(
          icon: Icons.sms_outlined,
          title: 'Code reçu',
          subtitle: 'Saisissez le code envoyé sur WhatsApp.',
        ),
        const SizedBox(height: AppSpacing.md),
        Text(
          'Envoyé au ${_maskedPhone ?? _phoneController.text.trim()}',
          style: Theme.of(context).textTheme.bodyMedium,
        ),
        if (_devCode != null) ...[
          const SizedBox(height: AppSpacing.sm),
          Text(
            'Code dev : $_devCode',
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
        const SizedBox(height: AppSpacing.md),
        TextField(
          controller: _codeController,
          decoration: const InputDecoration(
            labelText: 'Code OTP',
            prefixIcon: Icon(Icons.pin_outlined),
          ),
          keyboardType: TextInputType.number,
          textInputAction: TextInputAction.done,
          onSubmitted: (_) {
            if (!_submitting) _verifyOtp();
          },
        ),
        if (_error != null) ...[
          const SizedBox(height: AppSpacing.sm),
          ErrorBanner(message: _error!),
        ],
      ],
    );
  }

  Widget _buildNewPinStep(BuildContext context) {
    final filled = _confirmingPin ? _confirmPin.length : _pin.length;
    final expectedLen = _confirmingPin ? _pin.length : _maxPinLength;
    return Focus(
      focusNode: _pinFocusNode,
      autofocus: true,
      onKeyEvent: _handlePinKeyEvent,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          PageHeader(
            icon: Icons.lock_reset_outlined,
            title: _confirmingPin ? 'Confirmez le PIN' : 'Nouveau PIN',
            subtitle: _confirmingPin
                ? 'Saisissez à nouveau votre code (${_pin.length} chiffres).'
                : 'Choisissez un code de $_minPinLength à $_maxPinLength chiffres.',
          ),
          const SizedBox(height: AppSpacing.lg),
          PinPad(
            filledCount: filled,
            maxLength: expectedLen,
            compact: true,
            enabled: !_submitting,
            onDigit: _onPinDigit,
            onBackspace: _onPinBackspace,
          ),
          const SizedBox(height: AppSpacing.md),
          if (!_confirmingPin)
            FilledButton(
              onPressed: !_submitting && _pin.length >= _minPinLength
                  ? _advanceFromInitialPin
                  : null,
              child: const Text('Continuer'),
            )
          else
            FilledButton(
              onPressed: !_submitting && _confirmPin.length == _pin.length
                  ? _validateAndSubmitConfirmPin
                  : null,
              child: const Text('Valider le nouveau PIN'),
            ),
          if (_error != null) ...[
            const SizedBox(height: AppSpacing.sm),
            ErrorBanner(message: _error!),
          ],
          if (_submitting)
            const Padding(
              padding: EdgeInsets.only(top: AppSpacing.md),
              child: Center(child: CircularProgressIndicator()),
            ),
        ],
      ),
    );
  }
}

enum _ForgotPinStep { phone, code, newPin }
