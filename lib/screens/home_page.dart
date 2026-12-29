import 'dart:async';
import 'dart:ui' show FontFeature;

import 'package:flutter/material.dart';

import '../api.dart';
import '../devices.dart';
import '../discovery.dart';
import '../format.dart';
import '../pricing.dart';
import '../storage.dart';
import '../theme.dart';
import '../version.dart';
import '../widgets/device_sheets.dart';
import '../widgets/sheets.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key, required this.initialHost, this.initialStatus});

  final String initialHost;
  final GuardStatus? initialStatus;

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> with WidgetsBindingObserver {
  late String _host;
  late GuardApi _api;
  String _pin = kDefaultGuardPin;
  List<GuardDevice> _devices = <GuardDevice>[];

  GuardStatus? _status;
  int _shownRemaining = 0;
  String? _connectionError;
  bool _refreshing = false;
  bool _busy = false;
  bool _fetchInFlight = false;
  int _requestSeq = 0;
  int _hostSeq = 0;
  bool _offlineNoticeShown = false;

  Timer? _pollTimer;
  Timer? _tickTimer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _host = GuardApi.normalizeHost(widget.initialHost);
    _api = GuardApi(_host, pin: _pin);
    _loadPin();
    _loadDevices();

    final GuardStatus? initial = widget.initialStatus;
    if (initial != null) {
      _status = initial;
      _shownRemaining = initial.remainingSeconds;
    } else {
      _refreshing = true;
    }

    _pollTimer = Timer.periodic(
      const Duration(seconds: 3),
      (_) => _refresh(silent: true),
    );
    _tickTimer = Timer.periodic(const Duration(seconds: 1), (_) => _tick());

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (initial == null) {
        _refresh();
      } else {
        _refresh(silent: true);
      }
    });
  }

  @override
  void dispose() {
    _requestSeq++;
    _pollTimer?.cancel();
    _tickTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    _api.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _refresh(silent: true);
    }
  }

  // ---------------------------------------------------------------------------
  // Networking & state
  // ---------------------------------------------------------------------------

  Future<void> _loadPin() async {
    String pin;
    try {
      pin = await loadGuardPin();
    } catch (_) {
      pin = kDefaultGuardPin;
    }
    if (!mounted) return;
    _pin = pin;
    _api.pin = pin;
  }

  Future<void> _loadDevices() async {
    List<GuardDevice> devices;
    try {
      devices = await loadDevices();
    } catch (_) {
      devices = List<GuardDevice>.of(kDefaultDevices);
    }
    if (!mounted) return;
    if (!devices.any((GuardDevice d) => d.host == _host)) {
      // Never lose the connected host: keep it as a device of its own.
      devices = <GuardDevice>[
        ...devices,
        GuardDevice(
          id: newDeviceId(devices),
          label: nextDeviceLabel(devices),
          host: _host,
        ),
      ];
      try {
        await saveDevices(devices);
      } catch (_) {
        // The in-memory list still works for this session.
      }
      if (!mounted) return;
    }
    setState(() => _devices = devices);
  }

  Future<void> _onDevicesChanged(
    List<GuardDevice> devices,
    String selectedHost,
  ) async {
    if (devices.isEmpty) return;
    final List<GuardDevice> copy = List<GuardDevice>.of(devices);
    try {
      await saveDevices(copy);
    } catch (_) {
      // The updated list still works for this session.
    }
    if (!mounted) return;
    setState(() => _devices = copy);
    final String host = GuardApi.normalizeHost(selectedHost);
    if (host != _host) {
      await _applyHost(host);
    } else {
      await _refresh();
    }
  }

  Future<void> _openDeviceManager() async {
    List<GuardDevice> devices = List<GuardDevice>.of(_devices);
    if (devices.isEmpty) {
      devices = <GuardDevice>[
        GuardDevice(
          id: newDeviceId(devices),
          label: nextDeviceLabel(devices),
          host: _host,
        ),
      ];
    }
    await showDeviceManagerSheet(
      context,
      devices: devices,
      currentHost: _host,
      onChanged: (List<GuardDevice> updated, String selectedHost) {
        unawaited(_onDevicesChanged(updated, selectedHost));
      },
    );
  }

  Future<void> _openDeviceScan() async {
    final DiscoveredDevice? found = await showDeviceScanSheet(
      context,
      devices: _devices,
    );
    if (found == null || !mounted) return;
    await _addOrSelectDiscovered(found);
  }

  Future<void> _addOrSelectDiscovered(DiscoveredDevice found) async {
    List<GuardDevice> devices = List<GuardDevice>.of(_devices);
    int index = devices.indexWhere((GuardDevice d) => d.host == found.host);
    if (index < 0) {
      final GuardDevice device = GuardDevice(
        id: newDeviceId(devices),
        label: nextDeviceLabel(devices),
        host: found.host,
      );
      devices = <GuardDevice>[...devices, device];
      try {
        await saveDevices(devices);
      } catch (_) {
        // The device still works for this session even if saving fails.
      }
      if (!mounted) return;
      setState(() => _devices = devices);
      index = devices.length - 1;
    }
    final GuardDevice device = devices[index];
    await _applyHost(device.host);
    if (!mounted) return;
    _showSnack('تم اختيار ${device.label}', icon: Icons.check_circle_rounded);
  }

  Future<void> _refresh({bool silent = false}) async {
    if (_fetchInFlight) return;
    _fetchInFlight = true;
    final GuardApi api = _api;
    final int seq = ++_requestSeq;

    if (!silent && mounted) {
      setState(() => _refreshing = true);
    }

    try {
      final GuardStatus status = await api.status();
      if (!mounted || seq != _requestSeq) return;
      setState(() {
        _status = status;
        _shownRemaining = status.remainingSeconds;
        _connectionError = null;
        _refreshing = false;
        _offlineNoticeShown = false;
      });
    } on GuardApiException catch (e) {
      if (!mounted || seq != _requestSeq) return;
      setState(() {
        _connectionError = e.message;
        _refreshing = false;
      });
      if (!_offlineNoticeShown && _status != null) {
        _offlineNoticeShown = true;
        _showSnack(
          'انقطع الاتصال بالبلايستيشن. سيتم إعادة المحاولة تلقائياً.',
          icon: Icons.wifi_off_rounded,
          isError: true,
        );
      }
    } finally {
      if (seq == _requestSeq) _fetchInFlight = false;
    }
  }

  void _tick() {
    final GuardStatus? status = _status;
    if (status == null || !status.isRunning) return;
    if (_shownRemaining > 0) {
      setState(() => _shownRemaining -= 1);
      if (_shownRemaining == 0) {
        _refresh(silent: true);
      }
    }
  }

  /// Drops any status request that is still in flight so its older snapshot
  /// can never overwrite fresher state (e.g. the result of an action).
  void _invalidateInFlightStatus() {
    _requestSeq++;
    _fetchInFlight = false;
    _refreshing = false;
  }

  Future<void> _runAction({
    required Future<GuardStatus> Function() action,
    required String Function(GuardStatus status) successMessage,
  }) async {
    if (_busy) return;
    final int hostSeq = _hostSeq;
    _invalidateInFlightStatus();
    setState(() => _busy = true);
    try {
      final GuardStatus status = await action();
      // The user may have switched to another device while the request was
      // running; ignore its result in that case.
      if (!mounted || hostSeq != _hostSeq) return;
      _invalidateInFlightStatus();
      setState(() {
        _status = status;
        _shownRemaining = status.remainingSeconds;
        _connectionError = null;
        _offlineNoticeShown = false;
      });
      _showSnack(successMessage(status), icon: Icons.check_circle_rounded);
    } on GuardApiException catch (e) {
      if (!mounted || hostSeq != _hostSeq) return;
      _invalidateInFlightStatus();
      _showSnack(e.message, icon: Icons.error_outline_rounded, isError: true);
      if (e.isNetwork) {
        setState(() => _connectionError = e.message);
      } else {
        // The service answered with an error: our local snapshot may be stale
        // (for example the timer ended on the PS4). Resync right away.
        setState(() {});
        unawaited(_refresh(silent: true));
      }
    } finally {
      if (mounted && hostSeq == _hostSeq) {
        setState(() => _busy = false);
      }
    }
  }

  // ---------------------------------------------------------------------------
  // Actions
  // ---------------------------------------------------------------------------

  Future<void> _startTimer(
    int minutes, {
    String mode = 'in_game',
    String scope = 'session',
  }) async {
    if (_busy) return;
    if (_status?.hasActiveTimer == true) {
      final bool ok = await _confirm(
        title: 'استبدال المؤقت الحالي؟',
        message:
            'يوجد مؤقت نشط بالفعل. بدء مؤقت جديد لمدة ${formatArabicMinutes(minutes)} سيستبدل المؤقت القديم.',
        confirmLabel: 'ابدأ من جديد',
      );
      if (!ok || !mounted) return;
    }
    await _runAction(
      action: () => _api.start(minutes: minutes, mode: mode, scope: scope),
      successMessage: (_) => 'تم بدء المؤقت: ${formatArabicMinutes(minutes)}',
    );
  }

  Future<void> _extend(int minutes) async {
    await _runAction(
      action: () => _api.extend(minutes),
      successMessage: (_) =>
          'تمت إضافة ${formatArabicMinutes(minutes)} إلى الوقت المتبقي',
    );
  }

  Future<void> _togglePause() async {
    await _runAction(
      action: () => _api.togglePause(),
      successMessage: (GuardStatus s) =>
          s.isPaused ? 'تم إيقاف المؤقت مؤقتاً' : 'تم استئناف المؤقت',
    );
  }

  Future<void> _cancelTimer() async {
    final bool ok = await _confirm(
      title: 'إلغاء المؤقت؟',
      message: 'سيتم إيقاف العدّ وإلغاء الوقت المتبقي نهائياً.',
      confirmLabel: 'إلغاء المؤقت',
      destructive: true,
    );
    if (!ok || !mounted) return;
    await _runAction(
      action: () => _api.cancel(),
      successMessage: (_) => 'تم إلغاء المؤقت',
    );
  }

  Future<void> _testNotify() async {
    await _runAction(
      action: () => _api.testNotify(),
      successMessage: (_) => 'تم إرسال إشعار تجريبي إلى البلايستيشن',
    );
  }

  Future<void> _openCustomTimer() async {
    final CustomTimerRequest? request =
        await showModalBottomSheet<CustomTimerRequest>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const CustomTimerSheet(),
    );
    if (request == null || !mounted) return;
    await _startTimer(request.minutes, mode: request.mode, scope: request.scope);
  }

  Future<void> _openSettings() async {
    final SettingsResult? result = await showModalBottomSheet<SettingsResult>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => SettingsSheet(
        devices: _devices,
        currentHost: _host,
        currentPin: _pin,
        connected: _connectionError == null && _status != null,
        serverVersion: _status?.version,
        parentalEnabled: _status?.parentalEnabled ?? false,
      ),
    );
    if (result == null || !mounted) return;
    await _applySettings(result);
  }

  Future<void> _applySettings(SettingsResult result) async {
    final String host = GuardApi.normalizeHost(result.host);
    final String pin = result.pin.trim();
    final List<GuardDevice> devices = List<GuardDevice>.of(result.devices);
    try {
      await saveGuardPin(pin);
    } catch (_) {
      // The PIN still applies for this session even if saving fails.
    }
    if (devices.isNotEmpty) {
      try {
        await saveDevices(devices);
      } catch (_) {
        // The device list still applies for this session.
      }
    }
    if (!mounted) return;
    _pin = pin;
    _api.pin = pin;
    if (devices.isNotEmpty) {
      setState(() => _devices = devices);
    }
    if (host == _host) {
      await _refresh();
      return;
    }
    await _applyHost(host);
  }

  Future<void> _applyHost(String newHost) async {
    final String host = GuardApi.normalizeHost(newHost);
    try {
      await saveHost(host);
    } catch (_) {
      // Switching still works for this session even if saving fails.
    }
    if (!mounted) return;

    if (host == _host) {
      await _refresh();
      return;
    }

    _requestSeq++;
    _hostSeq++;
    _fetchInFlight = false;
    _api.dispose();
    setState(() {
      _host = host;
      _api = GuardApi(host, pin: _pin);
      _status = null;
      _shownRemaining = 0;
      _connectionError = null;
      _refreshing = true;
      _busy = false;
      _offlineNoticeShown = false;
    });
    await _refresh();
  }

  Future<bool> _confirm({
    required String title,
    required String message,
    required String confirmLabel,
    String cancelLabel = 'رجوع',
    bool destructive = false,
  }) async {
    final bool? result = await showDialog<bool>(
      context: context,
      builder: (BuildContext ctx) {
        return AlertDialog(
          backgroundColor: AppColors.surface,
          surfaceTintColor: Colors.transparent,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(26),
          ),
          titlePadding: const EdgeInsets.fromLTRB(24, 22, 24, 8),
          contentPadding: const EdgeInsets.fromLTRB(24, 0, 24, 8),
          actionsPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          title: Text(
            title,
            style: const TextStyle(
              fontSize: 19,
              fontWeight: FontWeight.w800,
              color: AppColors.espresso,
            ),
          ),
          content: Text(
            message,
            style: const TextStyle(
              fontSize: 14.5,
              height: 1.55,
              fontWeight: FontWeight.w500,
              color: AppColors.cocoa,
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: Text(cancelLabel),
            ),
            FilledButton(
              style: destructive
                  ? FilledButton.styleFrom(backgroundColor: AppColors.danger)
                  : null,
              onPressed: () => Navigator.of(ctx).pop(true),
              child: Text(confirmLabel),
            ),
          ],
        );
      },
    );
    return result ?? false;
  }

  void _showSnack(
    String message, {
    IconData icon = Icons.info_outline_rounded,
    bool isError = false,
  }) {
    final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(
      SnackBar(
        duration: Duration(seconds: isError ? 4 : 3),
        backgroundColor: isError
            ? const Color(0xFF7F1D1D)
            : const Color(0xFF3B2318),
        content: Row(
          children: [
            Icon(icon, color: Colors.white, size: 20),
            const SizedBox(width: 10),
            Expanded(child: Text(message)),
          ],
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Build
  // ---------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: WarmBackground(
        child: SafeArea(child: _buildBody()),
      ),
    );
  }

  Widget _buildBody() {
    final GuardStatus? status = _status;
    if (status == null) {
      // Keep showing the error card (with its own inline spinner) while a
      // manual retry is running instead of jumping back to the full-screen
      // loading state.
      if (_connectionError != null) return _buildErrorView();
      return _buildLoadingView();
    }

    return RefreshIndicator(
      onRefresh: () => _refresh(),
      color: AppColors.terracotta,
      backgroundColor: AppColors.surface,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(18, 14, 18, 30),
        children: [
          _buildHeader(),
          const SizedBox(height: 12),
          _buildDeviceSwitcher(),
          if (_connectionError != null) ...[
            const SizedBox(height: 12),
            _buildOfflineBanner(),
          ],
          const SizedBox(height: 16),
          _buildHeroCard(status),
          const SizedBox(height: 16),
          _buildUsageCard(status),
          const SizedBox(height: 22),
          _buildSectionTitle('ابدأ جلسة جديدة', 'اضغط على مدة للبدء'),
          const SizedBox(height: 12),
          _buildPresets(),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: _busy ? null : _openCustomTimer,
            icon: const Icon(Icons.tune_rounded),
            label: const Text('مدة مخصصة وخيارات إضافية'),
          ),
          const SizedBox(height: 22),
          _buildExtendSection(status),
          const SizedBox(height: 22),
          _buildControls(status),
          const SizedBox(height: 22),
          _buildFooter(status),
        ],
      ),
    );
  }

  Widget _buildLoadingView() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(28),
              child: Image.asset(
                'assets/icon/ic_launcher-1024.png',
                width: 96,
                height: 96,
                filterQuality: FilterQuality.medium,
              ),
            ),
            const SizedBox(height: 24),
            const SizedBox(
              width: 32,
              height: 32,
              child: CircularProgressIndicator(
                strokeWidth: 3,
                color: AppColors.terracotta,
              ),
            ),
            const SizedBox(height: 18),
            const Text(
              'جارٍ الاتصال بالبلايستيشن...',
              style: TextStyle(
                fontSize: 16.5,
                fontWeight: FontWeight.w700,
                color: AppColors.cocoa,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'http://$_host:$kGuardPort',
              textDirection: TextDirection.ltr,
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: AppColors.latte,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildErrorView() {
    final List<GuardDevice> alternatives =
        _devices.where((GuardDevice d) => d.host != _host).toList();
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(22),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 440),
          child: WarmCard(
            padding: const EdgeInsets.all(26),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 78,
                  height: 78,
                  decoration: const BoxDecoration(
                    color: AppColors.dangerSoft,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.wifi_off_rounded,
                    color: AppColors.danger,
                    size: 36,
                  ),
                ),
                const SizedBox(height: 18),
                const Text(
                  'تعذر الاتصال بالبلايستيشن',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 21,
                    fontWeight: FontWeight.w800,
                    color: AppColors.espresso,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  _connectionError ?? '',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 14,
                    height: 1.55,
                    fontWeight: FontWeight.w500,
                    color: AppColors.cocoa,
                  ),
                ),
                const SizedBox(height: 14),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFFF1E2),
                    borderRadius: BorderRadius.circular(30),
                  ),
                  child: Text(
                    'http://$_host:$kGuardPort',
                    textDirection: TextDirection.ltr,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: AppColors.terracottaDark,
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFFF6EC),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: const Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'جرّب الخطوات التالية:',
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w800,
                          color: AppColors.espresso,
                        ),
                      ),
                      SizedBox(height: 8),
                      _ErrorTip(
                        'تأكد أن الهاتف متصل بنفس شبكة الواي فاي التي يتصل بها البلايستيشن.',
                      ),
                      _ErrorTip(
                        'إذا كانت الشبكة بدون إنترنت، أوقف بيانات الموبايل مؤقتاً.',
                      ),
                      _ErrorTip(
                        'تأكد أن خدمة Playtime Guard تعمل على البلايستيشن.',
                      ),
                      _ErrorTip(
                        'إذا تغيّر عنوان IP، اضغط «تغيير عنوان IP» أو ابحث عن الأجهزة على الشبكة.',
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: _refreshing ? null : () => _refresh(),
                    icon: _refreshing
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2.2,
                              color: Colors.white,
                            ),
                          )
                        : const Icon(Icons.refresh_rounded),
                    label: Text(_refreshing ? 'جارٍ المحاولة...' : 'إعادة المحاولة'),
                  ),
                ),
                const SizedBox(height: 8),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: _openSettings,
                    icon: const Icon(Icons.tune_rounded),
                    label: const Text('تغيير عنوان IP'),
                  ),
                ),
                const SizedBox(height: 8),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: _openDeviceScan,
                    icon: const Icon(Icons.wifi_tethering_rounded),
                    label: const Text('البحث عن أجهزة على الشبكة'),
                  ),
                ),
                if (alternatives.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      const Expanded(child: Divider(color: AppColors.border)),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        child: Text(
                          'أو بدّل إلى جهاز آخر',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: AppColors.latte,
                          ),
                        ),
                      ),
                      const Expanded(child: Divider(color: AppColors.border)),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    alignment: WrapAlignment.center,
                    spacing: 10,
                    runSpacing: 10,
                    children: [
                      for (final GuardDevice device in alternatives)
                        ConstrainedBox(
                          constraints: const BoxConstraints(
                            minWidth: 132,
                            maxWidth: 180,
                          ),
                          child: _buildDevicePill(device),
                        ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildDeviceSwitcher() {
    final List<GuardDevice> devices = _devices.isNotEmpty
        ? _devices
        : <GuardDevice>[
            GuardDevice(id: 'current', label: 'الجهاز الحالي', host: _host),
          ];
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      clipBehavior: Clip.none,
      child: Row(
        children: [
          for (final GuardDevice device in devices) ...[
            ConstrainedBox(
              constraints: const BoxConstraints(minWidth: 152, maxWidth: 196),
              child: _buildDevicePill(device),
            ),
            const SizedBox(width: 10),
          ],
          _buildAddDevicePill(),
        ],
      ),
    );
  }

  Widget _buildAddDevicePill() {
    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(18),
      clipBehavior: Clip.antiAlias,
      child: Ink(
        decoration: BoxDecoration(
          color: const Color(0xFFFFF3E5),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: AppColors.peach, width: 1.2),
        ),
        child: InkWell(
          onTap: _openDeviceManager,
          child: const Padding(
            padding: EdgeInsets.symmetric(horizontal: 13, vertical: 12),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.add_circle_rounded,
                  size: 22,
                  color: AppColors.terracottaDark,
                ),
                SizedBox(width: 6),
                Text(
                  'إضافة جهاز',
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                    color: AppColors.terracottaDark,
                    height: 1.2,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildDevicePill(GuardDevice device) {
    final bool selected = device.host == _host;
    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(18),
      clipBehavior: Clip.antiAlias,
      child: Ink(
        decoration: BoxDecoration(
          gradient: selected
              ? const LinearGradient(
                  begin: Alignment.topRight,
                  end: Alignment.bottomLeft,
                  colors: [Color(0xFF9A3412), Color(0xFFC2410C)],
                )
              : const LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0xFFFFFDF9), Color(0xFFFFF0DF)],
                ),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: selected ? const Color(0x33FFFFFF) : AppColors.border,
            width: 1.2,
          ),
        ),
        child: InkWell(
          onTap: () => _applyHost(device.host),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: Row(
              children: [
                Container(
                  width: 30,
                  height: 30,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: selected
                        ? Colors.white.withValues(alpha: 0.18)
                        : const Color(0xFFFFE7CF),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Icons.videogame_asset_rounded,
                    size: 17,
                    color: selected ? Colors.white : AppColors.terracottaDark,
                  ),
                ),
                const SizedBox(width: 9),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        device.label,
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                          height: 1.2,
                          color: selected ? Colors.white : AppColors.espresso,
                        ),
                      ),
                      const SizedBox(height: 1),
                      Text(
                        device.host,
                        textDirection: TextDirection.ltr,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          height: 1.3,
                          color: selected
                              ? Colors.white.withValues(alpha: 0.85)
                              : AppColors.latte,
                        ),
                      ),
                    ],
                  ),
                ),
                if (selected)
                  Padding(
                    padding: const EdgeInsets.only(right: 4),
                    child: Icon(
                      Icons.check_circle_rounded,
                      color: Colors.white.withValues(alpha: 0.95),
                      size: 18,
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return Row(
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(15),
          child: Image.asset(
            'assets/icon/ic_launcher-1024.png',
            width: 46,
            height: 46,
            filterQuality: FilterQuality.medium,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'Playtime Guard',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                  color: AppColors.espresso,
                  height: 1.2,
                ),
              ),
              const SizedBox(height: 2),
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: Text(
                  'http://$_host:$kGuardPort',
                  textDirection: TextDirection.ltr,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: AppColors.latte,
                  ),
                ),
              ),
            ],
          ),
        ),
        _buildConnectionPill(),
        const SizedBox(width: 8),
        _CircleIconButton(
          icon: Icons.tune_rounded,
          tooltip: 'الإعدادات',
          onTap: _openSettings,
        ),
      ],
    );
  }

  Widget _buildConnectionPill() {
    final bool connected = _connectionError == null;
    final Color fg = connected ? AppColors.olive : AppColors.danger;
    final Color bg = connected ? AppColors.oliveSoft : AppColors.dangerSoft;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(30),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(color: fg, shape: BoxShape.circle),
          ),
          const SizedBox(width: 6),
          Text(
            connected ? 'متصل' : 'غير متصل',
            style: TextStyle(
              color: fg,
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
              height: 1.2,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildOfflineBanner() {
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 8, 8, 8),
      decoration: BoxDecoration(
        color: AppColors.dangerSoft,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.danger.withValues(alpha: 0.25)),
      ),
      child: Row(
        children: [
          const Icon(Icons.wifi_off_rounded, color: AppColors.danger, size: 19),
          const SizedBox(width: 8),
          const Expanded(
            child: Text(
              'تعذر تحديث البيانات — القيم المعروضة قد تكون قديمة.',
              style: TextStyle(
                color: AppColors.danger,
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                height: 1.4,
              ),
            ),
          ),
          TextButton(
            style: TextButton.styleFrom(
              foregroundColor: AppColors.danger,
              padding: const EdgeInsets.symmetric(horizontal: 10),
              minimumSize: const Size(0, 36),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            onPressed: _refreshing ? null : () => _refresh(),
            child: const Text('تحديث'),
          ),
        ],
      ),
    );
  }

  Widget _buildHeroCard(GuardStatus s) {
    final _HeroPalette p = _HeroPalette.of(s.state);
    final bool active = s.hasActiveTimer;
    final double progress = (s.limitSeconds > 0 && active)
        ? (_shownRemaining / s.limitSeconds).clamp(0.0, 1.0).toDouble()
        : 0.0;

    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
          colors: p.gradient,
        ),
        borderRadius: BorderRadius.circular(32),
        border: Border.all(color: p.border, width: 1.2),
        boxShadow: [
          BoxShadow(
            color: p.shadow,
            blurRadius: 30,
            offset: const Offset(0, 14),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(32),
        child: Stack(
          children: [
            Positioned(
              top: -70,
              left: -50,
              child: _decorCircle(190, p.decor.withValues(alpha: 0.09)),
            ),
            Positioned(
              bottom: -80,
              right: -40,
              child: _decorCircle(220, p.decor.withValues(alpha: 0.07)),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 22),
              child: Column(
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: _heroChip(
                          stateLabel(s.state),
                          p.icon,
                          p.foreground,
                          p.chipBg,
                        ),
                      ),
                      const Spacer(),
                      const SizedBox(width: 8),
                      _heroChip(
                        _shortMode(s),
                        s.mode == 'session'
                            ? Icons.timer_outlined
                            : Icons.sports_esports_rounded,
                        p.foreground.withValues(alpha: 0.92),
                        p.chipSoft,
                      ),
                    ],
                  ),
                  const SizedBox(height: 22),
                  SizedBox(
                    width: 232,
                    height: 232,
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        SizedBox.expand(
                          child: TweenAnimationBuilder<double>(
                            tween: Tween<double>(end: progress),
                            duration: const Duration(milliseconds: 550),
                            curve: Curves.easeOutCubic,
                            builder: (BuildContext context, double value, _) {
                              return CircularProgressIndicator(
                                value: value,
                                strokeWidth: 13,
                                strokeCap: StrokeCap.round,
                                backgroundColor: p.track,
                                color: p.accent,
                              );
                            },
                          ),
                        ),
                        Container(
                          width: 188,
                          height: 188,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: p.inner,
                          ),
                        ),
                        Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              active ? 'الوقت المتبقي' : 'المؤقت',
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                                color: p.foreground.withValues(alpha: 0.85),
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              formatHms(active ? _shownRemaining : 0),
                              textDirection: TextDirection.ltr,
                              style: TextStyle(
                                fontSize: 44,
                                height: 1.15,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 1.2,
                                color: p.foreground,
                                fontFeatures: const [FontFeature.tabularFigures()],
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              active
                                  ? 'من أصل ${formatCompactMinutes((s.limitSeconds / 60).round())} • ${formatEgp(egpForSeconds(s.limitSeconds))}'
                                  : 'جاهز للبدء',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w500,
                                color: p.foreground.withValues(alpha: 0.8),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),
                  Text(
                    stateHint(s.state),
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 14,
                      height: 1.45,
                      fontWeight: FontWeight.w500,
                      color: p.foreground.withValues(alpha: 0.92),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                    decoration: BoxDecoration(
                      color: p.rowBg,
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          s.gameRunning
                              ? Icons.sports_esports_rounded
                              : Icons.videogame_asset_off_rounded,
                          color: p.foreground,
                          size: 22,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            s.gameStatusText,
                            style: TextStyle(
                              color: p.foreground,
                              fontSize: 13.5,
                              fontWeight: FontWeight.w600,
                              height: 1.35,
                            ),
                          ),
                        ),
                        if (s.scope == 'daily') ...[
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 10, vertical: 5),
                            decoration: BoxDecoration(
                              color: p.chipBg,
                              borderRadius: BorderRadius.circular(30),
                            ),
                            child: Text(
                              'حصة يومية',
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                                color: p.foreground,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _heroChip(String text, IconData icon, Color fg, Color bg) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(30),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 15, color: fg),
          const SizedBox(width: 5),
          Flexible(
            child: Text(
              text,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                color: fg,
                height: 1.2,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildUsageCard(GuardStatus status) {
    final bool showDaily = status.scope == 'daily' && status.hasActiveTimer;
    return WarmCard(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
      child: Column(
        children: [
          Row(
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  color: AppColors.honeySoft.withValues(alpha: 0.6),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: const Icon(
                  Icons.local_fire_department_rounded,
                  color: AppColors.terracottaDark,
                  size: 26,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'وقت اللعب المستخدم اليوم',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: AppColors.cocoa,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      formatArabicSeconds(status.usedTodaySeconds),
                      style: const TextStyle(
                        fontSize: 19,
                        fontWeight: FontWeight.w800,
                        color: AppColors.espresso,
                      ),
                    ),
                  ],
                ),
              ),
              Container(width: 1, height: 44, color: AppColors.border),
              const SizedBox(width: 12),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'الإجمالي اليوم',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: AppColors.cocoa,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    formatEgp(egpForSeconds(status.usedTodaySeconds)),
                    style: const TextStyle(
                      fontSize: 19,
                      fontWeight: FontWeight.w800,
                      color: AppColors.terracottaDark,
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: const Color(0xFFFFF6EC),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppColors.border),
            ),
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 12,
              runSpacing: 6,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.payments_outlined,
                      size: 17,
                      color: AppColors.terracottaDark,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      'سعر الساعة: ${formatEgp(kHourlyRateEgp)}',
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: AppColors.cocoa,
                      ),
                    ),
                  ],
                ),
                if (showDaily)
                  Text(
                    'رصيد اليوم: ${formatArabicSeconds(status.dailyRemainingSeconds)}',
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: AppColors.terracottaDark,
                    ),
                  ),
                if (status.parentalEnabled)
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        _pin.isEmpty
                            ? Icons.lock_open_rounded
                            : Icons.lock_rounded,
                        size: 15,
                        color: _pin.isEmpty
                            ? AppColors.danger
                            : AppColors.olive,
                      ),
                      const SizedBox(width: 5),
                      Text(
                        _pin.isEmpty
                            ? 'أضف الرقم السري من الإعدادات'
                            : 'الرقم السري مفعّل',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: _pin.isEmpty
                              ? AppColors.danger
                              : AppColors.olive,
                        ),
                      ),
                    ],
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSectionTitle(String title, String subtitle) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Text(
          title,
          style: const TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w800,
            color: AppColors.espresso,
            height: 1.2,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            subtitle,
            textAlign: TextAlign.end,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w500,
              color: AppColors.latte,
              height: 1.4,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildPresets() {
    return Row(
      children: [
        _presetTile(value: '30', unit: 'دقيقة', minutes: 30),
        const SizedBox(width: 10),
        _presetTile(value: '1', unit: 'ساعة', minutes: 60),
        const SizedBox(width: 10),
        _presetTile(value: '2', unit: 'ساعة', minutes: 120),
        const SizedBox(width: 10),
        _presetTile(value: '3', unit: 'ساعات', minutes: 180),
      ],
    );
  }

  Widget _presetTile({
    required String value,
    required String unit,
    required int minutes,
  }) {
    final bool enabled = !_busy;
    return Expanded(
      child: Opacity(
        opacity: enabled ? 1 : 0.55,
        child: Material(
          color: Colors.transparent,
          borderRadius: BorderRadius.circular(22),
          clipBehavior: Clip.antiAlias,
          child: Ink(
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color(0xFFFFF4E4), Color(0xFFFFE2C4)],
              ),
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: AppColors.peach, width: 1.2),
              boxShadow: [
                BoxShadow(
                  color: AppColors.terracotta.withValues(alpha: 0.10),
                  blurRadius: 14,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: InkWell(
              onTap: enabled ? () => _startTimer(minutes) : null,
              child: SizedBox(
                height: 110,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      value,
                      style: const TextStyle(
                        fontSize: 30,
                        fontWeight: FontWeight.w800,
                        color: AppColors.terracottaDark,
                        height: 1.05,
                        fontFeatures: [FontFeature.tabularFigures()],
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      unit,
                      style: const TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                        color: AppColors.cocoa,
                        height: 1.3,
                      ),
                    ),
                    const SizedBox(height: 1),
                    Text(
                      formatEgp(egpForMinutes(minutes)),
                      style: const TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: AppColors.terracottaDark,
                        height: 1.3,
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

  Widget _buildExtendSection(GuardStatus status) {
    final bool enabled = status.hasActiveTimer && !_busy;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildSectionTitle(
          'تمديد الوقت',
          status.hasActiveTimer
              ? 'سعر الساعة ${formatEgp(kHourlyRateEgp)}'
              : 'متاح عند وجود مؤقت نشط',
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            _extendButton(15, enabled),
            const SizedBox(width: 10),
            _extendButton(30, enabled),
            const SizedBox(width: 10),
            _extendButton(60, enabled),
          ],
        ),
      ],
    );
  }

  Widget _extendButton(int minutes, bool enabled) {
    return Expanded(
      child: OutlinedButton.icon(
        onPressed: enabled ? () => _extend(minutes) : null,
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.terracottaDark,
          backgroundColor: enabled
              ? const Color(0xFFFFF3E5)
              : const Color(0xFFF7EDE2),
          side: const BorderSide(color: AppColors.peach, width: 1.2),
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 12),
          minimumSize: const Size(0, 50),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
          textStyle: const TextStyle(
            fontFamily: 'Tajawal',
            fontSize: 15,
            fontWeight: FontWeight.w800,
          ),
        ),
        icon: const Icon(Icons.add_rounded, size: 19),
        label: Text(
          '$minutes د',
          overflow: TextOverflow.ellipsis,
        ),
      ),
    );
  }

  Widget _buildControls(GuardStatus status) {
    final bool canPauseOrCancel = status.hasActiveTimer && !_busy;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildSectionTitle('التحكم', 'إجراءات فورية على المؤقت'),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: FilledButton.icon(
                onPressed: canPauseOrCancel ? _togglePause : null,
                style: FilledButton.styleFrom(
                  backgroundColor: status.isPaused
                      ? AppColors.olive
                      : AppColors.terracottaDark,
                  minimumSize: const Size(0, 56),
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                ),
                icon: Icon(
                  status.isPaused
                      ? Icons.play_arrow_rounded
                      : Icons.pause_rounded,
                ),
                label: Text(status.isPaused ? 'استئناف' : 'إيقاف مؤقت'),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: OutlinedButton.icon(
                onPressed: canPauseOrCancel ? _cancelTimer : null,
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.danger,
                  disabledForegroundColor:
                      AppColors.danger.withValues(alpha: 0.4),
                  side: BorderSide(
                    color: canPauseOrCancel
                        ? AppColors.danger.withValues(alpha: 0.35)
                        : AppColors.border,
                  ),
                  backgroundColor: Colors.white.withValues(alpha: 0.55),
                  minimumSize: const Size(0, 56),
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                ),
                icon: const Icon(Icons.stop_circle_outlined),
                label: const Text('إلغاء'),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        OutlinedButton.icon(
          onPressed: (!_busy && _connectionError == null) ? _testNotify : null,
          style: OutlinedButton.styleFrom(
            foregroundColor: AppColors.terracottaDark,
            backgroundColor: Colors.white.withValues(alpha: 0.55),
            minimumSize: const Size(0, 54),
          ),
          icon: const Icon(Icons.notifications_active_rounded),
          label: const Text('إرسال إشعار تجريبي إلى PS4'),
        ),
      ],
    );
  }

  Widget _buildFooter(GuardStatus status) {
    return Column(
      children: [
        Text(
          'Playtime Guard Mobile v$kAppVersion  •  خدمة PS4 v${status.version}',
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: AppColors.latte,
          ),
        ),
        const SizedBox(height: 4),
        const Text(
          'اسحب لأسفل لتحديث البيانات',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 11.5,
            color: AppColors.latte,
          ),
        ),
      ],
    );
  }

  Widget _decorCircle(double size, Color color) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(shape: BoxShape.circle, color: color),
    );
  }

  String _shortMode(GuardStatus s) {
    if (s.mode == 'session') return 'من الآن';
    return 'أثناء اللعب';
  }
}

class _ErrorTip extends StatelessWidget {
  const _ErrorTip(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(
            padding: EdgeInsets.only(top: 5),
            child: Icon(
              Icons.circle,
              size: 5,
              color: AppColors.terracotta,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(
                fontSize: 12.8,
                height: 1.45,
                fontWeight: FontWeight.w600,
                color: AppColors.cocoa,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _HeroPalette {
  const _HeroPalette({
    required this.gradient,
    required this.foreground,
    required this.accent,
    required this.track,
    required this.inner,
    required this.border,
    required this.shadow,
    required this.chipBg,
    required this.chipSoft,
    required this.rowBg,
    required this.decor,
    required this.icon,
  });

  final List<Color> gradient;
  final Color foreground;
  final Color accent;
  final Color track;
  final Color inner;
  final Color border;
  final Color shadow;
  final Color chipBg;
  final Color chipSoft;
  final Color rowBg;
  final Color decor;
  final IconData icon;

  factory _HeroPalette.of(String state) {
    switch (state) {
      case 'running':
        return const _HeroPalette(
          gradient: [Color(0xFF8E2F0B), Color(0xFFC2410C), Color(0xFFED6A1C)],
          foreground: Colors.white,
          accent: Color(0xFFFFD166),
          track: Color(0x2EFFFFFF),
          inner: Color(0x1AFFFFFF),
          border: Color(0x33FFFFFF),
          shadow: Color(0x4DC2410C),
          chipBg: Color(0x2EFFFFFF),
          chipSoft: Color(0x1FFFFFFF),
          rowBg: Color(0x1FFFFFFF),
          decor: Colors.white,
          icon: Icons.timer_rounded,
        );
      case 'armed':
        return const _HeroPalette(
          gradient: [Color(0xFF6D250F), Color(0xFF9A3412), Color(0xFFC2410C)],
          foreground: Colors.white,
          accent: Color(0xFFFFD166),
          track: Color(0x2EFFFFFF),
          inner: Color(0x1AFFFFFF),
          border: Color(0x33FFFFFF),
          shadow: Color(0x459A3412),
          chipBg: Color(0x2EFFFFFF),
          chipSoft: Color(0x1FFFFFFF),
          rowBg: Color(0x1FFFFFFF),
          decor: Colors.white,
          icon: Icons.hourglass_top_rounded,
        );
      case 'paused':
        return const _HeroPalette(
          gradient: [Color(0xFF7C3A06), Color(0xFFA8500A), Color(0xFFD97706)],
          foreground: Colors.white,
          accent: Color(0xFFFFE8A3),
          track: Color(0x2EFFFFFF),
          inner: Color(0x1AFFFFFF),
          border: Color(0x33FFFFFF),
          shadow: Color(0x40A8500A),
          chipBg: Color(0x2EFFFFFF),
          chipSoft: Color(0x1FFFFFFF),
          rowBg: Color(0x1FFFFFFF),
          decor: Colors.white,
          icon: Icons.pause_circle_outline_rounded,
        );
      case 'expiring':
        return const _HeroPalette(
          gradient: [Color(0xFF6B1414), Color(0xFF991B1B), Color(0xFFC2410C)],
          foreground: Colors.white,
          accent: Color(0xFFFFD166),
          track: Color(0x2EFFFFFF),
          inner: Color(0x1AFFFFFF),
          border: Color(0x33FFFFFF),
          shadow: Color(0x40991B1B),
          chipBg: Color(0x2EFFFFFF),
          chipSoft: Color(0x1FFFFFFF),
          rowBg: Color(0x1FFFFFFF),
          decor: Colors.white,
          icon: Icons.warning_amber_rounded,
        );
      case 'idle':
      default:
        return const _HeroPalette(
          gradient: [Color(0xFFFFFDF9), Color(0xFFFFF0DF)],
          foreground: AppColors.espresso,
          accent: AppColors.terracotta,
          track: Color(0xFFF6DFC8),
          inner: Color(0xB3FFFFFF),
          border: AppColors.border,
          shadow: Color(0x24C2410C),
          chipBg: Color(0xFFFFE7CF),
          chipSoft: Color(0xFFFFF1E1),
          rowBg: Color(0xFFFFF4E8),
          decor: AppColors.terracotta,
          icon: Icons.hourglass_empty_rounded,
        );
    }
  }
}

class _CircleIconButton extends StatelessWidget {
  const _CircleIconButton({
    required this.icon,
    required this.onTap,
    this.tooltip,
  });

  final IconData icon;
  final VoidCallback onTap;
  final String? tooltip;

  @override
  Widget build(BuildContext context) {
    final Widget button = Material(
      color: AppColors.surface,
      shape: const CircleBorder(
        side: BorderSide(color: AppColors.border, width: 1.2),
      ),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(9),
          child: Icon(icon, size: 21, color: AppColors.cocoa),
        ),
      ),
    );
    if (tooltip == null) return button;
    return Tooltip(message: tooltip!, child: button);
  }
}
