import 'package:flutter/material.dart';

import '../api.dart';
import '../devices.dart';
import '../discovery.dart';
import '../storage.dart';
import '../theme.dart';
import '../widgets/device_sheets.dart';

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
  String? _connectingHost;
  List<GuardDevice> _devices = List<GuardDevice>.of(kDefaultDevices);

  @override
  void initState() {
    super.initState();
    _prefill();
  }

  Future<void> _prefill() async {
    String? saved;
    List<GuardDevice> devices = List<GuardDevice>.of(kDefaultDevices);
    try {
      saved = await loadSavedHost();
      devices = await loadDevices();
    } catch (_) {
      // Keep the built-in devices when storage is unavailable.
    }
    if (!mounted) return;
    setState(() => _devices = devices);
    if (saved != null && _ipController.text.isEmpty) {
      _ipController.text = saved;
    }
  }

  Future<void> _scan() async {
    if (_connecting) return;
    FocusScope.of(context).unfocus();
    final DiscoveredDevice? found = await showDeviceScanSheet(
      context,
      devices: _devices,
    );
    if (found == null || !mounted) return;
    await _connect(hostOverride: found.host);
  }

  @override
  void dispose() {
    _ipController.dispose();
    super.dispose();
  }

  Future<void> _connect({String? hostOverride}) async {
    if (_connecting) return;
    FocusScope.of(context).unfocus();

    if (hostOverride != null) {
      _ipController.text = hostOverride;
    }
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
      _connectingHost = host;
      _error = '';
      _failed = false;
      _lastTriedHost = host;
    });

    final GuardApi api = GuardApi(host);
    try {
      final GuardStatus status = await api.status();
      try {
        await saveHost(host);
        await ensureDeviceSaved(host);
      } catch (_) {
        // Proceed even if persisting the address fails.
      }
      if (!mounted) return;
      widget.onConnected(host, status);
    } on GuardApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _connecting = false;
        _connectingHost = null;
        _failed = true;
        _error = e.message;
      });
    } catch (_) {
      // Never leave the button stuck on "connecting" because of an
      // unexpected error.
      if (!mounted) return;
      setState(() {
        _connecting = false;
        _connectingHost = null;
        _failed = true;
        _error = GuardApiException.network().message;
      });
    } finally {
      api.dispose();
    }
  }

  Future<void> _continueOffline() async {
    final String host = _lastTriedHost ?? GuardApi.normalizeHost(_ipController.text);
    if (!GuardApi.isValidHost(host)) return;
    try {
      await saveHost(host);
      await ensureDeviceSaved(host);
    } catch (_) {
      // Ignore storage errors; the home screen can still retry the host.
    }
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
                      'اختر جهازاً محفوظاً أو أدخل عنوان IP',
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
          const SizedBox(height: 18),
          const Text(
            'أجهزة محفوظة — اضغط للاتصال مباشرة',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: AppColors.cocoa,
            ),
          ),
          const SizedBox(height: 10),
          _buildSavedDevices(),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: _connecting ? null : _scan,
            icon: const Icon(Icons.wifi_tethering_rounded),
            label: const Text('بحث عن أجهزة على الشبكة'),
          ),
          const SizedBox(height: 18),
          const Row(
            children: [
              Expanded(child: Divider(color: AppColors.border)),
              Padding(
                padding: EdgeInsets.symmetric(horizontal: 10),
                child: Text(
                  'أو أدخل عنواناً يدوياً',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: AppColors.latte,
                  ),
                ),
              ),
              Expanded(child: Divider(color: AppColors.border)),
            ],
          ),
          const SizedBox(height: 14),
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
            onPressed: _connecting ? null : () => _connect(),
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

  Widget _buildSavedDevices() {
    final List<GuardDevice> devices =
        _devices.isEmpty ? kDefaultDevices : _devices;
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final int columns = devices.length == 1 ? 1 : 2;
        final double width =
            (constraints.maxWidth - 10 * (columns - 1)) / columns;
        return Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            for (final GuardDevice device in devices)
              SizedBox(width: width, child: _buildPresetTile(device)),
          ],
        );
      },
    );
  }

  Widget _buildPresetTile(GuardDevice device) {
    final bool busy = _connecting && _connectingHost == device.host;
    final bool disabled = _connecting;
    return Opacity(
      opacity: disabled && !busy ? 0.55 : 1,
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(18),
        clipBehavior: Clip.antiAlias,
        child: Ink(
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xFFFFF7EE), Color(0xFFFFE7CF)],
            ),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: AppColors.peach, width: 1.2),
          ),
          child: InkWell(
            onTap: disabled ? null : () => _connect(hostOverride: device.host),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Container(
                        width: 28,
                        height: 28,
                        alignment: Alignment.center,
                        decoration: const BoxDecoration(
                          gradient: LinearGradient(
                            colors: [AppColors.terracotta, AppColors.ember],
                          ),
                          shape: BoxShape.circle,
                        ),
                        child: busy
                            ? const SizedBox(
                                width: 14,
                                height: 14,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : const Icon(
                                Icons.videogame_asset_rounded,
                                size: 15,
                                color: Colors.white,
                              ),
                      ),
                      const SizedBox(width: 7),
                      Text(
                        device.label,
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                          color: AppColors.espresso,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    device.host,
                    textDirection: TextDirection.ltr,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: AppColors.terracottaDark,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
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
