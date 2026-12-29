import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../api.dart';
import '../devices.dart';
import '../discovery.dart';
import '../format.dart';
import '../theme.dart';

/// Called by [DeviceManagerSheet] whenever the device list or the selected
/// device changes.
typedef DevicesChanged = void Function(
  List<GuardDevice> devices,
  String selectedHost,
);

/// Opens the network scan sheet. Resolves with the device the user tapped, or
/// null when the sheet is dismissed.
Future<DiscoveredDevice?> showDeviceScanSheet(
  BuildContext context, {
  required Iterable<GuardDevice> devices,
}) {
  final Set<String> savedHosts =
      devices.map((GuardDevice d) => d.host).toSet();
  return showModalBottomSheet<DiscoveredDevice>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => DeviceScanSheet(savedHosts: savedHosts),
  );
}

/// Bottom sheet that scans the local network for PS4s running the Playtime
/// Guard service and lists what it finds.
class DeviceScanSheet extends StatefulWidget {
  const DeviceScanSheet({super.key, required this.savedHosts});

  final Set<String> savedHosts;

  @override
  State<DeviceScanSheet> createState() => _DeviceScanSheetState();
}

class _DeviceScanSheetState extends State<DeviceScanSheet> {
  bool _scanning = true;
  bool _cancelled = false;
  int _done = 0;
  int _total = 0;
  List<DiscoveredDevice> _found = const <DiscoveredDevice>[];

  @override
  void initState() {
    super.initState();
    _start();
  }

  @override
  void dispose() {
    _cancelled = true;
    super.dispose();
  }

  Future<void> _start() async {
    setState(() {
      _scanning = true;
      _done = 0;
      _total = 0;
      _found = const <DiscoveredDevice>[];
    });
    final List<DiscoveredDevice> found = await DeviceDiscovery.scan(
      savedHosts: widget.savedHosts,
      onProgress: (int done, int total) {
        if (!mounted || _cancelled) return;
        setState(() {
          _done = done;
          _total = total;
        });
      },
      isCancelled: () => _cancelled,
    );
    if (!mounted || _cancelled) return;
    setState(() {
      _scanning = false;
      _found = found;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: Container(
        decoration: const BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.vertical(top: Radius.circular(30)),
        ),
        child: SafeArea(
          top: false,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 22),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const _SheetHandle(),
                const SizedBox(height: 14),
                Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'البحث عن أجهزة على الشبكة',
                        style: TextStyle(
                          fontSize: 21,
                          fontWeight: FontWeight.w800,
                          color: AppColors.espresso,
                        ),
                      ),
                    ),
                    _SheetCloseButton(
                      onTap: () => Navigator.of(context).pop(),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                const Text(
                  'خلي الموبايل والبلايستيشنات على نفس شبكة الواي فاي. البحث بيلاقي أي جهاز شغّال عليه Playtime Guard تلقائياً.',
                  style: TextStyle(
                    fontSize: 13.5,
                    color: AppColors.cocoa,
                    fontWeight: FontWeight.w500,
                    height: 1.45,
                  ),
                ),
                const SizedBox(height: 16),
                if (_scanning)
                  _buildScanning()
                else if (_found.isEmpty)
                  _buildEmpty()
                else
                  _buildResults(),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildScanning() {
    final double? value = _total > 0
        ? (_done / _total).clamp(0.0, 1.0).toDouble()
        : null;
    return WarmCard(
      padding: const EdgeInsets.all(18),
      child: Column(
        children: [
          const SizedBox(
            width: 34,
            height: 34,
            child: CircularProgressIndicator(
              strokeWidth: 3,
              color: AppColors.terracotta,
            ),
          ),
          const SizedBox(height: 14),
          const Text(
            'جارٍ فحص الشبكة...',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: AppColors.espresso,
            ),
          ),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: LinearProgressIndicator(
              value: value,
              minHeight: 7,
              backgroundColor: const Color(0xFFFFE7CF),
              color: AppColors.terracotta,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            _total > 0
                ? 'تم فحص $_done من $_total عنوان'
                : 'جارٍ تحديد عناوين الشبكة...',
            style: const TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: AppColors.latte,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmpty() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        WarmCard(
          padding: const EdgeInsets.all(18),
          child: Column(
            children: [
              Container(
                width: 64,
                height: 64,
                decoration: const BoxDecoration(
                  color: Color(0xFFFFF1E2),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.wifi_tethering_rounded,
                  size: 30,
                  color: AppColors.terracottaDark,
                ),
              ),
              const SizedBox(height: 12),
              const Text(
                'مفيش أجهزة ظهرت',
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                  color: AppColors.espresso,
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'تأكد من الحاجات دي:\n'
                '• خدمة Playtime Guard شغالة على البلايستيشن (افتح تطبيق Playtime Guard عليه).\n'
                '• الموبايل والبلايستيشن على نفس الواي فاي (مش شبكة ضيوف).\n'
                '• تقدر كمان تضيف الجهاز بعنوان IP يدوياً من «إدارة الأجهزة».',
                style: TextStyle(
                  fontSize: 13,
                  height: 1.55,
                  fontWeight: FontWeight.w600,
                  color: AppColors.cocoa,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        FilledButton.icon(
          onPressed: _start,
          icon: const Icon(Icons.refresh_rounded),
          label: const Text('إعادة البحث'),
        ),
      ],
    );
  }

  Widget _buildResults() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'تم العثور على ${_found.length} ${_found.length == 1 ? 'جهاز' : 'أجهزة'} — اضغط على الجهاز للاتصال به:',
          style: const TextStyle(
            fontSize: 13.5,
            fontWeight: FontWeight.w700,
            color: AppColors.espresso,
          ),
        ),
        const SizedBox(height: 10),
        for (final DiscoveredDevice device in _found) ...[
          _FoundDeviceCard(
            device: device,
            saved: widget.savedHosts.contains(device.host),
            onTap: () => Navigator.of(context).pop(device),
          ),
          const SizedBox(height: 10),
        ],
        const SizedBox(height: 4),
        OutlinedButton.icon(
          onPressed: _start,
          icon: const Icon(Icons.refresh_rounded),
          label: const Text('إعادة البحث'),
        ),
      ],
    );
  }
}

class _FoundDeviceCard extends StatelessWidget {
  const _FoundDeviceCard({
    required this.device,
    required this.saved,
    required this.onTap,
  });

  final DiscoveredDevice device;
  final bool saved;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final GuardStatus status = device.status;
    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(20),
      clipBehavior: Clip.antiAlias,
      child: Ink(
        decoration: BoxDecoration(
          color: const Color(0xFFFFF6EC),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: AppColors.peach, width: 1.2),
        ),
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            child: Row(
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [AppColors.terracotta, AppColors.ember],
                    ),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: const Icon(
                    Icons.videogame_asset_rounded,
                    color: Colors.white,
                    size: 21,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        device.host,
                        textDirection: TextDirection.ltr,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          color: AppColors.espresso,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'خدمة Playtime Guard v${status.version} • ${stateLabel(status.state)}',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: AppColors.cocoa,
                          height: 1.4,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                  decoration: BoxDecoration(
                    color: saved ? AppColors.oliveSoft : const Color(0xFFFFE7CF),
                    borderRadius: BorderRadius.circular(30),
                  ),
                  child: Text(
                    saved ? 'محفوظ' : 'إضافة',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w800,
                      color: saved ? AppColors.olive : AppColors.terracottaDark,
                    ),
                  ),
                ),
                const SizedBox(width: 4),
                Icon(
                  saved ? Icons.check_circle_rounded : Icons.add_circle_rounded,
                  size: 20,
                  color: saved ? AppColors.olive : AppColors.terracotta,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Opens the device manager sheet. Every change (select, add, edit, delete) is
/// reported immediately through [onChanged].
Future<void> showDeviceManagerSheet(
  BuildContext context, {
  required List<GuardDevice> devices,
  required String currentHost,
  required DevicesChanged onChanged,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => DeviceManagerSheet(
      devices: devices,
      currentHost: currentHost,
      onChanged: onChanged,
    ),
  );
}

/// Bottom sheet listing all saved devices with scan / manual add / edit /
/// delete actions.
class DeviceManagerSheet extends StatefulWidget {
  const DeviceManagerSheet({
    super.key,
    required this.devices,
    required this.currentHost,
    required this.onChanged,
  });

  final List<GuardDevice> devices;
  final String currentHost;
  final DevicesChanged onChanged;

  @override
  State<DeviceManagerSheet> createState() => _DeviceManagerSheetState();
}

class _DeviceManagerSheetState extends State<DeviceManagerSheet> {
  late List<GuardDevice> _devices;
  late String _currentHost;

  @override
  void initState() {
    super.initState();
    _devices = List<GuardDevice>.of(widget.devices);
    _currentHost = widget.currentHost;
    if (_devices.isEmpty) {
      _devices = <GuardDevice>[
        GuardDevice(
          id: newDeviceId(_devices),
          label: nextDeviceLabel(_devices),
          host: _currentHost,
        ),
      ];
    } else if (!_devices.any((GuardDevice d) => d.host == _currentHost)) {
      _currentHost = _devices.first.host;
    }
  }

  void _commit() {
    widget.onChanged(List<GuardDevice>.unmodifiable(_devices), _currentHost);
  }

  void _select(GuardDevice device) {
    if (device.host != _currentHost) {
      setState(() => _currentHost = device.host);
      _commit();
    }
    Navigator.of(context).pop();
  }

  Future<void> _scan() async {
    final DiscoveredDevice? found = await showDeviceScanSheet(
      context,
      devices: _devices,
    );
    if (found == null || !mounted) return;
    final int existing =
        _devices.indexWhere((GuardDevice d) => d.host == found.host);
    if (existing >= 0) {
      setState(() => _currentHost = _devices[existing].host);
    } else {
      final GuardDevice device = GuardDevice(
        id: newDeviceId(_devices),
        label: nextDeviceLabel(_devices),
        host: found.host,
      );
      setState(() {
        _devices = <GuardDevice>[..._devices, device];
        _currentHost = device.host;
      });
    }
    _commit();
    if (mounted) Navigator.of(context).pop();
  }

  Future<void> _addManually() async {
    final DeviceEditResult? result = await showDeviceEditDialog(
      context,
      devices: _devices,
    );
    if (result == null || !mounted) return;
    final GuardDevice device = GuardDevice(
      id: newDeviceId(_devices),
      label: result.label,
      host: result.host,
    );
    setState(() {
      _devices = <GuardDevice>[..._devices, device];
      _currentHost = device.host;
    });
    _commit();
    Navigator.of(context).pop();
  }

  Future<void> _edit(GuardDevice device) async {
    final DeviceEditResult? result = await showDeviceEditDialog(
      context,
      devices: _devices,
      device: device,
    );
    if (result == null || !mounted) return;
    final GuardDevice updated = device.copyWith(
      label: result.label,
      host: result.host,
    );
    setState(() {
      _devices = <GuardDevice>[
        for (final GuardDevice d in _devices)
          if (d.id == device.id) updated else d,
      ];
      if (_currentHost == device.host) _currentHost = updated.host;
    });
    _commit();
  }

  Future<void> _delete(GuardDevice device) async {
    if (_devices.length <= 1) return;
    final bool? ok = await showDialog<bool>(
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
          title: const Text(
            'حذف الجهاز؟',
            style: TextStyle(
              fontSize: 19,
              fontWeight: FontWeight.w800,
              color: AppColors.espresso,
            ),
          ),
          content: Text(
            'سيتم حذف «${device.label}» (${device.host}) من قائمة الأجهزة المحفوظة.',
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
              child: const Text('رجوع'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: AppColors.danger),
              onPressed: () => Navigator.of(ctx).pop(true),
              child: const Text('حذف'),
            ),
          ],
        );
      },
    );
    if (ok != true || !mounted) return;
    final List<GuardDevice> remaining = _devices
        .where((GuardDevice d) => d.id != device.id)
        .toList();
    setState(() {
      _devices = remaining;
      if (_currentHost == device.host) _currentHost = remaining.first.host;
    });
    _commit();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: Container(
        decoration: const BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.vertical(top: Radius.circular(30)),
        ),
        child: SafeArea(
          top: false,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 22),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const _SheetHandle(),
                const SizedBox(height: 14),
                Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'أجهزتي',
                        style: TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w800,
                          color: AppColors.espresso,
                        ),
                      ),
                    ),
                    _SheetCloseButton(
                      onTap: () => Navigator.of(context).pop(),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                const Text(
                  'اضغط على أي جهاز للاتصال به. تقدر تغيّر اسمه أو عنوانه أو تحذفه، وتضيف أجهزة جديدة بالبحث في الشبكة.',
                  style: TextStyle(
                    fontSize: 13.5,
                    color: AppColors.cocoa,
                    fontWeight: FontWeight.w500,
                    height: 1.45,
                  ),
                ),
                const SizedBox(height: 14),
                for (final GuardDevice device in _devices) ...[
                  _buildDeviceCard(device),
                  const SizedBox(height: 10),
                ],
                const SizedBox(height: 4),
                FilledButton.icon(
                  onPressed: _scan,
                  icon: const Icon(Icons.wifi_tethering_rounded),
                  label: const Text('بحث عن أجهزة على الشبكة'),
                ),
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  onPressed: _addManually,
                  icon: const Icon(Icons.add_rounded),
                  label: const Text('إضافة جهاز يدوياً'),
                ),
                const SizedBox(height: 12),
                const Text(
                  'البحث بيفحص الشبكة المحلية اللي الموبايل متصل بها ويلاقي أي بلايستيشن شغّال عليه Playtime Guard. كل جهاز بيتحفظ بعنوانه الخاص، فتقدر تبدّل بينهم بضغطة واحدة.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 12,
                    color: AppColors.latte,
                    fontWeight: FontWeight.w500,
                    height: 1.5,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildDeviceCard(GuardDevice device) {
    final bool current = device.host == _currentHost;
    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(20),
      clipBehavior: Clip.antiAlias,
      child: Ink(
        decoration: BoxDecoration(
          color: current ? const Color(0xFFFFE7CF) : const Color(0xFFFFF6EC),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: current ? AppColors.terracotta : AppColors.border,
            width: current ? 1.6 : 1.2,
          ),
        ),
        child: InkWell(
          onTap: () => _select(device),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 4, 10),
            child: Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    gradient: current
                        ? const LinearGradient(
                            colors: [AppColors.terracotta, AppColors.ember],
                          )
                        : null,
                    color: current ? null : const Color(0xFFFFE7CF),
                    borderRadius: BorderRadius.circular(13),
                  ),
                  child: Icon(
                    Icons.videogame_asset_rounded,
                    size: 20,
                    color: current ? Colors.white : AppColors.terracottaDark,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              device.label,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w800,
                                color: AppColors.espresso,
                                height: 1.25,
                              ),
                            ),
                          ),
                          if (current) ...[
                            const SizedBox(width: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 7,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.terracotta,
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: const Text(
                                'الحالي',
                                style: TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w800,
                                  color: Colors.white,
                                  height: 1.3,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(
                        device.host,
                        textDirection: TextDirection.ltr,
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: AppColors.terracottaDark,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'تعديل الاسم أو العنوان',
                  visualDensity: VisualDensity.compact,
                  icon: const Icon(
                    Icons.edit_rounded,
                    size: 20,
                    color: AppColors.cocoa,
                  ),
                  onPressed: () => _edit(device),
                ),
                if (_devices.length > 1)
                  IconButton(
                    tooltip: 'حذف الجهاز',
                    visualDensity: VisualDensity.compact,
                    icon: const Icon(
                      Icons.delete_outline_rounded,
                      size: 20,
                      color: AppColors.danger,
                    ),
                    onPressed: () => _delete(device),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Values returned by the add / edit device dialog.
class DeviceEditResult {
  const DeviceEditResult({required this.label, required this.host});

  final String label;
  final String host;
}

Future<DeviceEditResult?> showDeviceEditDialog(
  BuildContext context, {
  required List<GuardDevice> devices,
  GuardDevice? device,
}) {
  return showDialog<DeviceEditResult>(
    context: context,
    builder: (_) => _DeviceEditDialog(devices: devices, device: device),
  );
}

class _DeviceEditDialog extends StatefulWidget {
  const _DeviceEditDialog({required this.devices, this.device});

  final List<GuardDevice> devices;
  final GuardDevice? device;

  @override
  State<_DeviceEditDialog> createState() => _DeviceEditDialogState();
}

class _DeviceEditDialogState extends State<_DeviceEditDialog> {
  late final TextEditingController _labelController;
  late final TextEditingController _hostController;
  String? _labelError;
  String? _hostError;

  bool get _editing => widget.device != null;

  @override
  void initState() {
    super.initState();
    _labelController = TextEditingController(
      text: widget.device?.label ?? nextDeviceLabel(widget.devices),
    );
    _hostController = TextEditingController(text: widget.device?.host ?? '');
  }

  @override
  void dispose() {
    _labelController.dispose();
    _hostController.dispose();
    super.dispose();
  }

  void _submit() {
    final String label = _labelController.text.trim();
    final String host = GuardApi.normalizeHost(_hostController.text);
    String? labelError;
    String? hostError;
    if (label.isEmpty) {
      labelError = 'اكتب اسم للجهاز، مثلاً: جهاز الصالة.';
    } else if (label.length > 30) {
      labelError = 'الاسم طويل جداً — 30 حرف كحد أقصى.';
    }
    if (host.isEmpty || !GuardApi.isValidHost(host)) {
      hostError = 'اكتب عنوان IP صحيح، مثل 192.168.1.15';
    } else if (widget.devices.any(
      (GuardDevice d) => d.host == host && d.id != widget.device?.id,
    )) {
      hostError = 'العنوان ده محفوظ بالفعل لجهاز تاني.';
    }
    if (labelError != null || hostError != null) {
      setState(() {
        _labelError = labelError;
        _hostError = hostError;
      });
      return;
    }
    Navigator.of(context).pop(DeviceEditResult(label: label, host: host));
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: AppColors.surface,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(26)),
      insetPadding: const EdgeInsets.symmetric(horizontal: 22, vertical: 24),
      titlePadding: const EdgeInsets.fromLTRB(24, 22, 24, 8),
      contentPadding: const EdgeInsets.fromLTRB(24, 0, 24, 8),
      actionsPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      title: Text(
        _editing ? 'تعديل الجهاز' : 'إضافة جهاز',
        style: const TextStyle(
          fontSize: 20,
          fontWeight: FontWeight.w800,
          color: AppColors.espresso,
        ),
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'اسم الجهاز',
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w700,
                color: AppColors.cocoa,
              ),
            ),
            const SizedBox(height: 6),
            TextField(
              controller: _labelController,
              textInputAction: TextInputAction.next,
              maxLength: 30,
              inputFormatters: [LengthLimitingTextInputFormatter(30)],
              onChanged: (_) {
                if (_labelError != null) setState(() => _labelError = null);
              },
              decoration: const InputDecoration(
                hintText: 'مثال: جهاز الصالة',
                counterText: '',
              ),
            ),
            if (_labelError != null) ...[
              const SizedBox(height: 6),
              Text(
                _labelError!,
                style: const TextStyle(
                  color: AppColors.danger,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
            const SizedBox(height: 12),
            const Text(
              'عنوان IP البلايستيشن',
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w700,
                color: AppColors.cocoa,
              ),
            ),
            const SizedBox(height: 6),
            TextField(
              controller: _hostController,
              keyboardType: TextInputType.url,
              textInputAction: TextInputAction.done,
              textDirection: TextDirection.ltr,
              textAlign: TextAlign.center,
              autocorrect: false,
              enableSuggestions: false,
              onSubmitted: (_) => _submit(),
              onChanged: (_) {
                if (_hostError != null) setState(() => _hostError = null);
              },
              style: const TextStyle(
                fontFamily: 'Tajawal',
                fontSize: 20,
                fontWeight: FontWeight.w700,
                color: AppColors.espresso,
                letterSpacing: 0.5,
              ),
              decoration: const InputDecoration(
                hintText: '192.168.1.15',
                prefixIcon: Icon(Icons.lan_rounded, color: AppColors.terracotta),
              ),
            ),
            if (_hostError != null) ...[
              const SizedBox(height: 6),
              Text(
                _hostError!,
                style: const TextStyle(
                  color: AppColors.danger,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('إلغاء'),
        ),
        FilledButton(
          onPressed: _submit,
          child: Text(_editing ? 'حفظ التعديل' : 'إضافة الجهاز'),
        ),
      ],
    );
  }
}

class _SheetHandle extends StatelessWidget {
  const _SheetHandle();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Container(
        width: 44,
        height: 5,
        decoration: BoxDecoration(
          color: AppColors.border,
          borderRadius: BorderRadius.circular(4),
        ),
      ),
    );
  }
}

class _SheetCloseButton extends StatelessWidget {
  const _SheetCloseButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: const Color(0xFFFFF1E2),
      shape: const CircleBorder(),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: const Padding(
          padding: EdgeInsets.all(8),
          child: Icon(Icons.close_rounded, size: 20, color: AppColors.cocoa),
        ),
      ),
    );
  }
}
