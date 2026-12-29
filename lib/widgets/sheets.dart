import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../api.dart';
import '../devices.dart';
import '../format.dart';
import '../pricing.dart';
import '../theme.dart';

/// Result returned by the custom-duration bottom sheet.
class CustomTimerRequest {
  const CustomTimerRequest({
    required this.minutes,
    required this.mode,
    required this.scope,
  });

  final int minutes;
  final String mode;
  final String scope;
}

/// Bottom sheet for choosing a custom duration, counting mode and scope.
class CustomTimerSheet extends StatefulWidget {
  const CustomTimerSheet({super.key});

  @override
  State<CustomTimerSheet> createState() => _CustomTimerSheetState();
}

class _CustomTimerSheetState extends State<CustomTimerSheet> {
  final TextEditingController _controller = TextEditingController();
  String _mode = 'in_game';
  String _scope = 'session';
  String? _error;

  static const List<int> _quickMinutes = [45, 90, 150, 240, 480];

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  int? get _enteredMinutes {
    final int? minutes = int.tryParse(_controller.text.trim());
    if (minutes == null || minutes < 1 || minutes > 720) return null;
    return minutes;
  }

  void _submit() {
    FocusScope.of(context).unfocus();
    final int? minutes = int.tryParse(_controller.text.trim());
    if (minutes == null || minutes < 1 || minutes > 720) {
      setState(() {
        _error = 'أدخل مدة صحيحة بين 1 و720 دقيقة (12 ساعة كحد أقصى).';
      });
      return;
    }
    Navigator.of(context).pop(
      CustomTimerRequest(minutes: minutes, mode: _mode, scope: _scope),
    );
  }

  @override
  Widget build(BuildContext context) {
    final double keyboard = MediaQuery.viewInsetsOf(context).bottom;
    return Padding(
      padding: EdgeInsets.only(bottom: keyboard),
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
                        'مدة مخصصة',
                        style: TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w800,
                          color: AppColors.espresso,
                        ),
                      ),
                    ),
                    _CloseButton(onTap: () => Navigator.of(context).pop()),
                  ],
                ),
                const SizedBox(height: 4),
                const Text(
                  'كم دقيقة تريد أن يلعب البلايستيشن؟',
                  style: TextStyle(
                    fontSize: 14,
                    color: AppColors.cocoa,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: _controller,
                  autofocus: true,
                  keyboardType: TextInputType.number,
                  textAlign: TextAlign.center,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  onChanged: (_) {
                    setState(() => _error = null);
                  },
                  onSubmitted: (_) => _submit(),
                  style: const TextStyle(
                    fontFamily: 'Tajawal',
                    fontSize: 28,
                    fontWeight: FontWeight.w800,
                    color: AppColors.espresso,
                  ),
                  decoration: const InputDecoration(
                    hintText: 'مثال: 45',
                    prefixIcon: Icon(Icons.timer_outlined, color: AppColors.terracotta),
                    suffixText: 'دقيقة',
                  ),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: _quickMinutes.map(_buildQuickChip).toList(),
                ),
                const SizedBox(height: 14),
                _buildPricePreview(),
                const SizedBox(height: 20),
                const _FieldLabel('طريقة العدّ'),
                const SizedBox(height: 8),
                IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(
                        child: _OptionCard(
                          title: 'أثناء اللعب',
                          subtitle: 'يبدأ العد عند تشغيل اللعبة',
                          icon: Icons.sports_esports_rounded,
                          selected: _mode == 'in_game',
                          onTap: () => setState(() => _mode = 'in_game'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _OptionCard(
                          title: 'من الآن',
                          subtitle: 'يبدأ العد فوراً دون انتظار',
                          icon: Icons.timer_rounded,
                          selected: _mode == 'session',
                          onTap: () => setState(() => _mode = 'session'),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),
                const _FieldLabel('نوع المؤقت'),
                const SizedBox(height: 8),
                IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(
                        child: _OptionCard(
                          title: 'جلسة واحدة',
                          subtitle: 'المدة لهذه الجلسة فقط',
                          icon: Icons.bolt_rounded,
                          selected: _scope == 'session',
                          onTap: () => setState(() => _scope = 'session'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _OptionCard(
                          title: 'حصة يومية',
                          subtitle: 'حد أقصى لوقت اليوم كله',
                          icon: Icons.calendar_today_rounded,
                          selected: _scope == 'daily',
                          onTap: () => setState(() => _scope = 'daily'),
                        ),
                      ),
                    ],
                  ),
                ),
                if (_error != null) ...[
                  const SizedBox(height: 14),
                  Text(
                    _error!,
                    style: const TextStyle(
                      color: AppColors.danger,
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
                const SizedBox(height: 22),
                FilledButton.icon(
                  onPressed: _submit,
                  icon: const Icon(Icons.play_arrow_rounded),
                  label: const Text('ابدأ المؤقت'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildPricePreview() {
    final int? minutes = _enteredMinutes;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
          colors: [Color(0xFFFFF6EC), Color(0xFFFFE7CF)],
        ),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.peach),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.payments_outlined,
            size: 20,
            color: AppColors.terracottaDark,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'التكلفة التقديرية',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: AppColors.cocoa,
                  ),
                ),
                const SizedBox(height: 1),
                Text(
                  'سعر الساعة ${formatEgp(kHourlyRateEgp)}',
                  style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: AppColors.latte,
                  ),
                ),
              ],
            ),
          ),
          Text(
            minutes == null ? '—' : formatEgp(egpForMinutes(minutes)),
            style: const TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w800,
              color: AppColors.terracottaDark,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildQuickChip(int minutes) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(30),
        onTap: () {
          setState(() {
            _controller.text = '$minutes';
            _error = null;
          });
        },
        child: Ink(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: const Color(0xFFFFF3E5),
            borderRadius: BorderRadius.circular(30),
            border: Border.all(color: AppColors.peach),
          ),
          child: Text(
            '${formatCompactMinutes(minutes)} • ${formatEgp(egpForMinutes(minutes))}',
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: AppColors.terracottaDark,
            ),
          ),
        ),
      ),
    );
  }
}

/// Values returned by the settings sheet.
class SettingsResult {
  const SettingsResult({required this.host, required this.pin});

  final String host;
  final String pin;
}

/// Bottom sheet showing the current server address / parental PIN and letting
/// the user edit them.
class SettingsSheet extends StatefulWidget {
  const SettingsSheet({
    super.key,
    required this.currentHost,
    required this.currentPin,
    required this.connected,
    required this.serverVersion,
    this.parentalEnabled = false,
  });

  final String currentHost;
  final String currentPin;
  final bool connected;
  final String? serverVersion;
  final bool parentalEnabled;

  @override
  State<SettingsSheet> createState() => _SettingsSheetState();
}

class _SettingsSheetState extends State<SettingsSheet> {
  late final TextEditingController _controller;
  late final TextEditingController _pinController;
  String? _error;
  String? _pinError;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.currentHost);
    _pinController = TextEditingController(text: widget.currentPin);
  }

  @override
  void dispose() {
    _controller.dispose();
    _pinController.dispose();
    super.dispose();
  }

  String? _validate(String host, String pin) {
    final String? hostError = GuardApi.isValidHost(host)
        ? null
        : 'عنوان IP غير صحيح. مثال: 192.168.1.15';
    final String? pinError = GuardApi.isValidPin(pin)
        ? null
        : 'الرقم السري يجب أن يكون من 4 إلى 8 أرقام (أو اتركه فارغاً).';
    setState(() {
      _error = hostError;
      _pinError = pinError;
    });
    return hostError ?? pinError;
  }

  void _save() {
    final String host = GuardApi.normalizeHost(_controller.text);
    final String pin = _pinController.text.trim();
    if (_validate(host, pin) != null) return;
    Navigator.of(context).pop(SettingsResult(host: host, pin: pin));
  }

  void _selectDevice(GuardDevice device) {
    final String pin = _pinController.text.trim();
    if (_validate(host: device.host, pin: pin) != null) return;
    Navigator.of(context).pop(SettingsResult(host: device.host, pin: pin));
  }

  Widget _deviceButton(GuardDevice device) {
    final bool current = device.host == widget.currentHost;
    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(16),
      clipBehavior: Clip.antiAlias,
      child: Ink(
        decoration: BoxDecoration(
          color: current ? const Color(0xFFFFE7CF) : const Color(0xFFFFF6EC),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: current ? AppColors.terracotta : AppColors.border,
            width: 1.2,
          ),
        ),
        child: InkWell(
          onTap: () => _selectDevice(device),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.videogame_asset_rounded,
                      size: 16,
                      color: current
                          ? AppColors.terracottaDark
                          : AppColors.cocoa,
                    ),
                    const SizedBox(width: 5),
                    Flexible(
                      child: Text(
                        device.label,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                          color: AppColors.espresso,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 3),
                Text(
                  device.host,
                  textDirection: TextDirection.ltr,
                  style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: AppColors.terracottaDark,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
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
                        'الإعدادات',
                        style: TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w800,
                          color: AppColors.espresso,
                        ),
                      ),
                    ),
                    _CloseButton(onTap: () => Navigator.of(context).pop()),
                  ],
                ),
                const SizedBox(height: 16),
                const _FieldLabel('عنوان IP البلايستيشن'),
                const SizedBox(height: 8),
                TextField(
                  controller: _controller,
                  keyboardType: TextInputType.url,
                  textInputAction: TextInputAction.next,
                  textDirection: TextDirection.ltr,
                  textAlign: TextAlign.center,
                  autocorrect: false,
                  enableSuggestions: false,
                  onChanged: (_) {
                    if (_error != null) setState(() => _error = null);
                  },
                  style: const TextStyle(
                    fontFamily: 'Tajawal',
                    fontSize: 22,
                    fontWeight: FontWeight.w700,
                    color: AppColors.espresso,
                    letterSpacing: 0.5,
                  ),
                  decoration: const InputDecoration(
                    hintText: '192.168.1.15',
                    prefixIcon: Icon(Icons.lan_rounded, color: AppColors.terracotta),
                  ),
                ),
                if (_error != null) ...[
                  const SizedBox(height: 10),
                  Text(
                    _error!,
                    style: const TextStyle(
                      color: AppColors.danger,
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
                const SizedBox(height: 16),
                const _FieldLabel('الرقم السري للمراقبة الأبوية على PS4'),
                const SizedBox(height: 8),
                TextField(
                  controller: _pinController,
                  keyboardType: TextInputType.number,
                  textInputAction: TextInputAction.done,
                  textDirection: TextDirection.ltr,
                  textAlign: TextAlign.center,
                  autocorrect: false,
                  enableSuggestions: false,
                  maxLength: 8,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  onSubmitted: (_) => _save(),
                  onChanged: (_) {
                    if (_pinError != null) setState(() => _pinError = null);
                  },
                  style: const TextStyle(
                    fontFamily: 'Tajawal',
                    fontSize: 22,
                    fontWeight: FontWeight.w700,
                    color: AppColors.espresso,
                    letterSpacing: 6,
                  ),
                  decoration: const InputDecoration(
                    hintText: '1122',
                    counterText: '',
                    prefixIcon: Icon(Icons.lock_rounded, color: AppColors.terracotta),
                  ),
                ),
                const SizedBox(height: 6),
                const Text(
                  'الرقم الافتراضي 1122 ويُرسل تلقائياً مع كل أمر. غيّره فقط إذا غيّرت الرقم السري على البلايستيشن، أو اتركه فارغاً إذا لم تفعّل المراقبة الأبوية.',
                  style: TextStyle(
                    fontSize: 12,
                    color: AppColors.latte,
                    fontWeight: FontWeight.w500,
                    height: 1.45,
                  ),
                ),
                if (_pinError != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    _pinError!,
                    style: const TextStyle(
                      color: AppColors.danger,
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
                const SizedBox(height: 16),
                const _FieldLabel('أجهزة محفوظة'),
                const SizedBox(height: 8),
                Row(
                  children: [
                    for (int i = 0; i < kPresetDevices.length; i++) ...[
                      if (i > 0) const SizedBox(width: 10),
                      Expanded(child: _deviceButton(kPresetDevices[i])),
                    ],
                  ],
                ),
                const SizedBox(height: 14),
                FilledButton.icon(
                  onPressed: _save,
                  icon: const Icon(Icons.refresh_rounded),
                  label: const Text('حفظ وإعادة الاتصال'),
                ),
                const SizedBox(height: 20),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFFF6EC),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Column(
                    children: [
                      _InfoRow(
                        label: 'حالة الاتصال',
                        value: widget.connected ? 'متصل' : 'غير متصل',
                        valueColor: widget.connected
                            ? AppColors.olive
                            : AppColors.danger,
                      ),
                      const Divider(height: 1, color: AppColors.border),
                      const _InfoRow(label: 'المنفذ', value: '$kGuardPort'),
                      const Divider(height: 1, color: AppColors.border),
                      _InfoRow(
                        label: 'إصدار خدمة PS4',
                        value: widget.serverVersion != null
                            ? 'v${widget.serverVersion}'
                            : '—',
                      ),
                      const Divider(height: 1, color: AppColors.border),
                      _InfoRow(
                        label: 'المراقبة الأبوية على PS4',
                        value: widget.parentalEnabled ? 'مفعّلة' : 'غير مفعّلة',
                        valueColor: widget.parentalEnabled
                            ? AppColors.olive
                            : AppColors.espresso,
                      ),
                      const Divider(height: 1, color: AppColors.border),
                      const _InfoRow(label: 'إصدار التطبيق', value: 'v1.0.1'),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                const Text(
                  'يتصل التطبيق مباشرة بخدمة Playtime Guard على البلايستيشن عبر شبكتك المحلية، دون الحاجة إلى إنترنت.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 12.5,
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

class _CloseButton extends StatelessWidget {
  const _CloseButton({required this.onTap});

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

class _FieldLabel extends StatelessWidget {
  const _FieldLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: const TextStyle(
        fontSize: 14.5,
        fontWeight: FontWeight.w800,
        color: AppColors.espresso,
      ),
    );
  }
}

class _OptionCard extends StatelessWidget {
  const _OptionCard({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: selected ? const Color(0xFFFFE8D1) : Colors.white,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: selected ? AppColors.terracotta : AppColors.border,
              width: selected ? 1.7 : 1.2,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(
                    icon,
                    size: 19,
                    color: selected ? AppColors.terracottaDark : AppColors.latte,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      title,
                      style: TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w800,
                        color: selected
                            ? AppColors.terracottaDeep
                            : AppColors.espresso,
                      ),
                    ),
                  ),
                  if (selected)
                    const Icon(Icons.check_circle_rounded,
                        size: 18, color: AppColors.terracotta),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                subtitle,
                style: const TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w500,
                  color: AppColors.cocoa,
                  height: 1.35,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({
    required this.label,
    required this.value,
    this.valueColor = AppColors.espresso,
  });

  final String label;
  final String value;
  final Color valueColor;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 11),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: AppColors.cocoa,
              ),
            ),
          ),
          Text(
            value,
            textDirection: TextDirection.ltr,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w800,
              color: valueColor,
            ),
          ),
        ],
      ),
    );
  }
}
