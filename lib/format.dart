/// Arabic-aware formatting helpers and labels shared by the UI.

String _two(int n) => n.toString().padLeft(2, '0');

/// `HH:MM:SS` countdown string (clamped at zero).
String formatHms(int totalSeconds) {
  final int s = totalSeconds < 0 ? 0 : totalSeconds;
  final int h = s ~/ 3600;
  final int m = (s % 3600) ~/ 60;
  final int sec = s % 60;
  return '${_two(h)}:${_two(m)}:${_two(sec)}';
}

String _hoursWord(int h) {
  if (h == 1) return 'ساعة';
  if (h == 2) return 'ساعتان';
  if (h >= 3 && h <= 10) return '$h ساعات';
  return '$h ساعة';
}

String _minutesWord(int m) {
  if (m == 1) return 'دقيقة';
  if (m == 2) return 'دقيقتان';
  if (m >= 3 && m <= 10) return '$m دقائق';
  return '$m دقيقة';
}

/// Human Arabic duration for a whole number of minutes, e.g. "ساعة و30 دقيقة".
String formatArabicMinutes(int totalMinutes) {
  if (totalMinutes <= 0) return '0 دقيقة';
  final int h = totalMinutes ~/ 60;
  final int m = totalMinutes % 60;
  if (h > 0 && m > 0) return '${_hoursWord(h)} و${_minutesWord(m)}';
  if (h > 0) return _hoursWord(h);
  return _minutesWord(m);
}

/// Human Arabic duration for seconds (rounded up to the nearest minute).
String formatArabicSeconds(int totalSeconds) {
  if (totalSeconds <= 0) return '0 دقيقة';
  final int minutes = (totalSeconds + 59) ~/ 60;
  return formatArabicMinutes(minutes);
}

/// Compact duration such as "30 د" or "2 س 15 د" for chips and buttons.
String formatCompactMinutes(int totalMinutes) {
  final int h = totalMinutes ~/ 60;
  final int m = totalMinutes % 60;
  if (h > 0 && m > 0) return '$h س $m د';
  if (h > 0) return '$h س';
  return '$m د';
}

const Map<String, String> kStateLabels = {
  'idle': 'لا يوجد مؤقت نشط',
  'armed': 'بانتظار بدء اللعب',
  'running': 'العدّاد يعمل',
  'paused': 'متوقف مؤقتاً',
  'expiring': 'جاري إنهاء الوقت',
};

String stateLabel(String state) => kStateLabels[state] ?? state;

String stateHint(String state) {
  switch (state) {
    case 'armed':
      return 'المؤقت جاهز وسيبدأ العدّ فور تشغيل اللعبة على البلايستيشن.';
    case 'running':
      return 'الوقت المتبقي ينقص الآن.';
    case 'paused':
      return 'العدّ متوقف مؤقتاً — اضغط «استئناف» لمتابعة الوقت.';
    case 'expiring':
      return 'انتهى الوقت وجاري تطبيق إجراء الطاقة على البلايستيشن.';
    case 'idle':
    default:
      return 'اختر مدة بالأسفل لبدء مؤقت جديد.';
  }
}

String modeLabel(String mode) {
  switch (mode) {
    case 'session':
      return 'يبدأ العد فوراً';
    case 'in_game':
    default:
      return 'يُحتسب أثناء اللعب فقط';
  }
}

String scopeLabel(String scope) {
  switch (scope) {
    case 'daily':
      return 'حصة يومية';
    case 'session':
    default:
      return 'جلسة واحدة';
  }
}

String powerActionLabel(String action) {
  switch (action) {
    case 'rest_mode':
      return 'وضع الراحة';
    case 'none':
      return 'بدون إجراء';
    case 'turn_off':
    default:
      return 'إيقاف تشغيل الجهاز';
  }
}
