import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'api.dart';
import 'screens/home_page.dart';
import 'screens/setup_page.dart';
import 'storage.dart';
import 'theme.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const PlaytimeGuardApp());
}

class PlaytimeGuardApp extends StatelessWidget {
  const PlaytimeGuardApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Playtime Guard',
      debugShowCheckedModeBanner: false,
      theme: buildAppTheme(),
      locale: const Locale('ar'),
      supportedLocales: const [Locale('ar'), Locale('en')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      builder: (BuildContext context, Widget? child) {
        return Directionality(
          textDirection: TextDirection.rtl,
          child: child ?? const SizedBox.shrink(),
        );
      },
      home: const RootGate(),
    );
  }
}

/// Decides between the setup screen (first run) and the home dashboard.
class RootGate extends StatefulWidget {
  const RootGate({super.key});

  @override
  State<RootGate> createState() => _RootGateState();
}

class _RootGateState extends State<RootGate> {
  bool _loading = true;
  String? _host;
  GuardStatus? _initialStatus;

  @override
  void initState() {
    super.initState();
    _restore();
  }

  Future<void> _restore() async {
    String? saved;
    try {
      saved = await loadSavedHost();
    } catch (_) {
      saved = null;
    }
    if (!mounted) return;
    String? validHost;
    if (saved != null) {
      final String normalized = GuardApi.normalizeHost(saved);
      if (GuardApi.isValidHost(normalized)) validHost = normalized;
    }
    setState(() {
      _host = validHost;
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return Scaffold(
        body: WarmBackground(
          child: Center(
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
                  width: 30,
                  height: 30,
                  child: CircularProgressIndicator(
                    strokeWidth: 3,
                    color: AppColors.terracotta,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    final String? host = _host;
    if (host == null) {
      return SetupPage(
        onConnected: (String connectedHost, GuardStatus? status) {
          setState(() {
            _host = connectedHost;
            _initialStatus = status;
          });
        },
      );
    }

    return HomePage(
      key: ValueKey<String>(host),
      initialHost: host,
      initialStatus: _initialStatus,
    );
  }
}
