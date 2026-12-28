import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '/backend/api_requests/api_calls.dart';
import '/flutter_flow/flutter_flow_util.dart';
import 'app_components.dart';
import 'app_fx.dart';
import 'app_toast.dart';
import 'app_tokens.dart';
import 'motion.dart';

/// Phone number rules. Tanzanian numbers follow the server's TzPhone; other countries need the + prefix.
class PhoneNumber {
  PhoneNumber._();

  static const _networks = {
    '74': 'M-Pesa', '75': 'M-Pesa', '76': 'M-Pesa',
    '65': 'Mixx by Yas', '67': 'Mixx by Yas', '71': 'Mixx by Yas', '77': 'Mixx by Yas',
    '68': 'Airtel Money', '69': 'Airtel Money', '78': 'Airtel Money',
    '61': 'HaloPesa', '62': 'HaloPesa',
  };

  /// 255XXXXXXXXX for a Tanzanian number, +XXXXXXXX for a foreign one, null when it is not a phone number.
  static String? normalize(String raw) {
    var digits = raw.replaceAll(RegExp(r'[\s().\-]'), '');
    final international = digits.startsWith('+') || digits.startsWith('00');
    digits = digits.replaceFirst(RegExp(r'^(\+|00)'), '');
    if (!RegExp(r'^\d+$').hasMatch(digits)) return null;

    if (international && !digits.startsWith('255')) {
      return RegExp(r'^[1-9]\d{7,14}$').hasMatch(digits) ? '+$digits' : null;
    }
    final national = digits.replaceFirst(RegExp(r'^(255|0)'), '');
    return RegExp(r'^[67]\d{8}$').hasMatch(national) ? '255$national' : null;
  }

  /// Likely mobile-money service from the prefix; null when unknown.
  static String? network(String? normalized) =>
      normalized != null && normalized.startsWith('255') ? _networks[normalized.substring(3, 5)] : null;
}

/// Asks for the phone number that Google and Apple sign-in do not provide.
class PhonePrompt {
  PhonePrompt._();

  static bool get _missing => FFAppState().phonenumber.trim().isEmpty;

  /// Optional prompt once the home page has settled. Uses the root navigator because the login page is gone by then.
  static Future<void> afterLogin() async {
    if (!_missing) return;
    await Future<void>.delayed(const Duration(milliseconds: 1100));
    final context = appNavigatorKey.currentContext;
    if (context == null || !context.mounted || !FFAppState().isLogin || !_missing) return;
    await _show(context, forPayment: false);
  }

  /// True when a number is on file, asking for it first if it is not.
  static Future<bool> ensureForPayment(BuildContext context) async {
    if (!_missing) return true;
    return await _show(context, forPayment: true) ?? false;
  }

  static Future<bool?> _show(BuildContext context, {required bool forPayment}) => showModalBottomSheet<bool>(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        showDragHandle: false,
        backgroundColor: Colors.transparent,
        builder: (_) => PhonePromptSheet(forPayment: forPayment),
      );
}

class PhonePromptSheet extends StatefulWidget {
  const PhonePromptSheet({super.key, required this.forPayment});

  final bool forPayment;

  @override
  State<PhonePromptSheet> createState() => _PhonePromptSheetState();
}

class _PhonePromptSheetState extends State<PhonePromptSheet> {
  final _controller = TextEditingController();
  String? _error;
  String? _network;
  bool _saving = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _onChanged(String value) {
    final network = PhoneNumber.network(PhoneNumber.normalize(value));
    if (network == _network && _error == null) return;
    if (network != null && network != _network) AppFx.select();
    setState(() {
      _network = network;
      _error = null;
    });
  }

  void _fail(String message) {
    AppFx.error();
    setState(() {
      _error = message;
      _saving = false;
    });
  }

  Future<void> _save() async {
    if (_saving) return;
    final phone = PhoneNumber.normalize(_controller.text);
    if (phone == null) return _fail(trs('phone_prompt_invalid'));

    setState(() {
      _saving = true;
      _error = null;
    });
    final state = FFAppState();
    final response = await UpdateProfileCall().call(userId: state.userid, fullName: state.fullname, mobileNumber: phone);
    if (!mounted) return;
    final body = response.jsonBody;
    if (!response.succeeded || body is! Map || body['status'] != 200) return _fail(trs('connect_failed'));

    state.phonenumber = phone;
    state.update(() {});
    AppToast.success(context, trs('phone_prompt_saved'));
    Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final accent = dark ? AppTokens.darkAccent : AppTokens.brandPrimary;
    final text = dark ? AppTokens.darkText : AppTokens.textPrimary;
    final muted = dark ? AppTokens.darkTextSecondary : AppTokens.textSecondary;

    return Padding(
      padding: MediaQuery.viewInsetsOf(context),
      child: Container(
        width: double.infinity,
        decoration: BoxDecoration(
          color: dark ? AppTokens.darkSurface : AppTokens.surface,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(30)),
        ),
        child: SafeArea(
          top: false,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(24, 36, 24, 16),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              SoundRings(
                color: accent,
                reach: 26,
                child: Container(
                  width: 76,
                  height: 76,
                  decoration: const BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: AppTokens.coinGradient),
                  ),
                  child: const Icon(Icons.phone_iphone_rounded, color: Colors.white, size: 36),
                ),
              ),
              const SizedBox(height: 30),
              Text(trs('phone_prompt_title'),
                  textAlign: TextAlign.center,
                  style: TextStyle(fontFamily: AppTokens.fontFamily, color: text, fontSize: 24, fontWeight: FontWeight.w800, height: 1.15)),
              const SizedBox(height: 8),
              Text(trs(widget.forPayment ? 'phone_prompt_pay' : 'phone_prompt_login'),
                  textAlign: TextAlign.center,
                  style: TextStyle(fontFamily: AppTokens.fontFamily, color: muted, fontSize: 15, height: 1.45)),
              const SizedBox(height: 22),
              AppTextField(
                controller: _controller,
                hint: '0712 345 678',
                label: trs('phone_number_label'),
                icon: Icons.phone_rounded,
                keyboardType: TextInputType.phone,
                textInputAction: TextInputAction.done,
                autofillHints: const [AutofillHints.telephoneNumber],
                inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[\d+\s().\-]')), LengthLimitingTextInputFormatter(20)],
                errorText: _error,
                enabled: !_saving,
                onChanged: _onChanged,
                onSubmitted: (_) => _save(),
              ),
              AnimatedSize(
                duration: AppTokens.medium,
                curve: Curves.easeOutCubic,
                child: _network == null
                    ? const SizedBox(width: double.infinity)
                    : Padding(
                        padding: const EdgeInsets.only(top: 12),
                        child: Row(children: [
                          const Icon(Icons.check_circle_rounded, color: AppTokens.success, size: 20),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(_network!,
                                style: TextStyle(fontFamily: AppTokens.fontFamily, color: text, fontSize: 14, fontWeight: FontWeight.w700)),
                          ),
                        ]),
                      ),
              ),
              const SizedBox(height: 22),
              AppButton(label: trs('phone_prompt_save'), loading: _saving, onPressed: _save),
              const SizedBox(height: 4),
              AppButton(
                label: trs(widget.forPayment ? 'cancel' : 'phone_prompt_later'),
                kind: AppButtonKind.text,
                onPressed: _saving ? null : () => Navigator.of(context).pop(false),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}
