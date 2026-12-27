import 'package:flutter/material.dart';

import '../api.dart';
import '../storage.dart';
import '../theme.dart';

/// First-run screen: lets the user enter and verify the PS4 address.
class SetupPage extends StatefulWidget {
  const SetupPage({super.key, required this.onConnected});

  /// Called with the verified (or offline-saved) host and optional status.
  final void Function(String host, GuardStatus? status) onConnected;

  @override
  State<SetupPage> createState() => _SetupPageState();
}

class _SetupPageState extends State<SetupPage> {
  final TextEditingController _ipController = TextEditingController();
  bool _connecting = false;
  bool _failed = false;
  String _error = '';
  String? _lastTriedHost;

  @override
  void initState() {
    super.initState();
    _prefill();
  }

  Future<void> _prefill() async {
    final String? saved = await loadSavedHost();
    if (!mounted || saved == null) return;
    if (_ipController.text.isEmpty) {
      _ipController.text = saved;
    }
  }

  @override
  void dispose() {
    _ipController.dispose();
    super.dispose();
  }

  Future<void> _connect() async {
    if (_connecting) return;
    FocusScope.of(context).unfocus();

    final String host = GuardApi.normalizeHost(_ipController.text);
    if (!GuardApi.isValidHost(host)) {
      setState(() {
        _error = 'اكتب عنوان IP صحيحاً، مثل 192.168.1.15';
        _failed = false;
      });
      return;
    }

    setState(() {
      _connecting = true;
      _error = '';
      _failed = false;
      _lastTriedHost = host;
    });

    final GuardApi api = GuardApi(host);
    try {
      final GuardStatus status = await api.status();
      await saveHost(host);
      if (!mounted) return;
      widget.onConnected(host, status);
    } on GuardApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _connecting = false;
        _failed = true;
        _error = e.message;
      });
    } finally {
      api.dispose();
    }
  }

  Future<void> _continueOffline() async {
    final String host = _lastTriedHost ?? GuardApi.normalizeHost(_ipController.text);
    if (!GuardApi.isValidHost(host)) return;
    await saveHost(host);
    if (!mounted) return;
    widget.onConnected(host, null);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: WarmBackground(
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(22, 28, 22, 28),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 470),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _buildHero(),
                    const SizedBox(height: 28),
                    _buildConnectionCard(),
                    const SizedBox(height: 18),
                    _buildHelpCard(),
                    const SizedBox(height: 20),
                    const Text(
                      'Playtime Guard Mobile • المنفذ 34288',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: AppColors.latte,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHero() {
    return Column(
      children: [
        Container(
          width: 112,
          height: 112,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(30),
            boxShadow: [
              BoxShadow(
                color: AppColors.terracotta.withValues(alpha: 0.28),
                blurRadius: 30,
                offset: const Offset(0, 14),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(30),
            child: Image.asset(
              'assets/icon/ic_launcher-1024.png',
              fit: BoxFit.cover,
              filterQuality: FilterQuality.medium,
            ),
          ),
        ),
        const SizedBox(height: 22),
        ShaderMask(
          shaderCallback: (Rect bounds) => const LinearGradient(
            colors: [
              AppColors.terracottaDark,
              AppColors.terracotta,
              AppColors.ember,
              AppColors.amber,
            ],
          ).createShader(bounds),
          child: const Text(
            'Playtime Guard',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 38,
              height: 1.1,
              fontWeight: FontWeight.w800,
              color: Colors.white,
              letterSpacing: -0.5,
            ),
          ),
        ),
        const SizedBox(height: 10),
        const Text(
          'تحكّم في وقت اللعب على البلايستيشن من هاتفك',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w500,
            color: AppColors.cocoa,
          ),
        ),
      ],
    );
  }

  Widget _buildConnectionCard() {
    return WarmCard(
      padding: const EdgeInsets.all(22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: AppColors.honeySoft.withValues(alpha: 0.65),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Icon(Icons.wifi_tethering_rounded,
                    color: AppColors.terracottaDark),
              ),
              const SizedBox(width: 12),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'الاتصال بالبلايستيشن',
                      style: TextStyle(
                        fontSize: 19,
                        fontWeight: FontWeight.w800,
                        color: AppColors.espresso,
                      ),
                    ),
                    SizedBox(height: 2),
                    Text(
                      'أدخل عنوان IP الخاص بجهاز PS4',
                      style: TextStyle(
                        fontSize: 13.5,
                        color: AppColors.cocoa,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          TextField(
            controller: _ipController,
            enabled: !_connecting,
            keyboardType: TextInputType.url,
            textInputAction: TextInputAction.done,
            textDirection: TextDirection.ltr,
            textAlign: TextAlign.center,
            autocorrect: false,
            enableSuggestions: false,
            onSubmitted: (_) => _connect(),
            style: const TextStyle(
              fontFamily: 'Tajawal',
              fontSize: 22,
              fontWeight: FontWeight.w700,
              color: AppColors.espresso,
              letterSpacing: 0.6,
            ),
            decoration: const InputDecoration(
              hintText: '192.168.1.15',
              prefixIcon: Icon(Icons.lan_rounded, color: AppColors.terracotta),
            ),
          ),
          if (_error.isNotEmpty) ...[
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppColors.dangerSoft,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AppColors.danger.withValues(alpha: 0.25)),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(Icons.error_outline_rounded,
                      color: AppColors.danger, size: 22),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      _error,
                      style: const TextStyle(
                        color: AppColors.danger,
                        fontSize: 13.5,
                        height: 1.45,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 18),
          FilledButton(
            onPressed: _connecting ? null : _connect,
            child: _connecting
                ? const Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.4,
                          color: Colors.white,
                        ),
                      ),
                      SizedBox(width: 12),
                      Text('جارٍ الاتصال بالبلايستيشن...'),
                    ],
                  )
                : const Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.link_rounded),
                      SizedBox(width: 8),
                      Text('اتصال'),
                    ],
                  ),
          ),
          if (_failed) ...[
            const SizedBox(height: 8),
            TextButton.icon(
              onPressed: _connecting ? null : _continueOffline,
              icon: const Icon(Icons.cloud_off_rounded, size: 19),
              label: const Text('حفظ العنوان والمتابعة بدون اتصال'),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildHelpCard() {
    return WarmCard(
      color: const Color(0xFFFFF3E2),
      borderColor: AppColors.peach,
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.lightbulb_outline_rounded,
                  color: AppColors.amber, size: 24),
              SizedBox(width: 8),
              Text(
                'كيف أعرف عنوان IP البلايستيشن؟',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: AppColors.espresso,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          _helpStep('1', 'من الشاشة الرئيسية على PS4 افتح «الإعدادات».'),
          _helpStep('2', 'ادخل على «الشبكة» ثم «عرض حالة الاتصال».'),
          _helpStep('3', 'انسخ عنوان IP الظاهر (مثل 192.168.1.15) واكتبه بالأعلى.'),
          const SizedBox(height: 6),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.7),
              borderRadius: BorderRadius.circular(14),
            ),
            child: const Row(
              children: [
                Icon(Icons.info_outline_rounded,
                    size: 19, color: AppColors.terracottaDark),
                SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'تأكد أن الهاتف والـ PS4 متصلان بنفس شبكة الواي فاي.',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: AppColors.cocoa,
                      height: 1.4,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _helpStep(String number, String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 26,
            height: 26,
            alignment: Alignment.center,
            decoration: const BoxDecoration(
              color: AppColors.terracotta,
              shape: BoxShape.circle,
            ),
            child: Text(
              number,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 13,
                fontWeight: FontWeight.w800,
                height: 1.2,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Text(
                text,
                style: const TextStyle(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w600,
                  color: AppColors.cocoa,
                  height: 1.45,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
