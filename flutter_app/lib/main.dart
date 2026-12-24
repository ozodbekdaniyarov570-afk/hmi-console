import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'app_state.dart';
import 'ui/screens.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setPreferredOrientations(
      [DeviceOrientation.landscapeLeft, DeviceOrientation.landscapeRight]);
  await SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
  final state = AppState();
  runApp(HmiApp(state: state));
  await state.init();
}

class HmiApp extends StatelessWidget {
  const HmiApp({super.key, required this.state});
  final AppState state;

  @override
  Widget build(BuildContext context) => MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: ThemeData(colorSchemeSeed: const Color(0xFF0B5CE6), useMaterial3: true),
        home: HomeShell(state: state),
      );
}

enum AppPage { panel, settings, log }

class HomeShell extends StatefulWidget {
  const HomeShell({super.key, required this.state});
  final AppState state;

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  final List<AppPage> _stack = [AppPage.panel];

  void _open(AppPage p) {
    if (_stack.last != p) setState(() => _stack.add(p));
  }

  void _home() => setState(() => _stack.removeRange(1, _stack.length));

  void _back() {
    if (_stack.length > 1) setState(() => _stack.removeLast());
  }

  @override
  Widget build(BuildContext context) {
    final state = widget.state;
    return PopScope(
      canPop: _stack.length == 1,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) _back();
      },
      child: Scaffold(
        backgroundColor: const Color(0xFFE9ECE4),
        body: SafeArea(
          child: ListenableBuilder(
            listenable: state,
            builder: (context, _) => Column(children: [
              Expanded(
                child: switch (_stack.last) {
                  AppPage.panel => PanelView(state: state),
                  AppPage.settings => SettingsView(state: state),
                  AppPage.log => LogView(state: state),
                },
              ),
              _bottomBar(state),
            ]),
          ),
        ),
      ),
    );
  }

  Widget _bottomBar(AppState state) => Container(
        height: 60,
        color: const Color(0xFF1C2435),
        padding: const EdgeInsets.symmetric(horizontal: 10),
        child: Row(children: [
          _status('USB', true),
          _status('Master', state.transport.isOpen),
          _status('Gas', true),
          const Spacer(),
          _nav(Icons.home_outlined, 'Home', _home),
          _nav(Icons.arrow_back, 'Back', _back),
          _nav(Icons.check_circle_outline, 'OK', state.resync),
          _nav(Icons.restart_alt, 'Reset', state.resetAll),
          const Spacer(),
          PopupMenuButton<AppPage>(
            icon: const Icon(Icons.more_horiz, color: Colors.white),
            onSelected: _open,
            itemBuilder: (_) => const [
              PopupMenuItem(value: AppPage.settings, child: Text('Sozlamalar')),
              PopupMenuItem(value: AppPage.log, child: Text('Debug log')),
            ],
          ),
        ]),
      );

  Widget _status(String name, bool ok) => Padding(
        padding: const EdgeInsets.only(right: 12),
        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          Container(
            width: 20,
            height: 20,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: ok ? const Color(0xFF22C32E) : Colors.grey,
            ),
          ),
          const SizedBox(height: 3),
          Text(name, style: const TextStyle(color: Colors.white, fontSize: 11)),
        ]),
      );

  Widget _nav(IconData icon, String label, VoidCallback onTap) => InkWell(
        onTap: onTap,
        child: SizedBox(
          width: 76,
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            Icon(icon, color: Colors.white, size: 28),
            Text(label, style: const TextStyle(color: Colors.white, fontSize: 11)),
          ]),
        ),
      );
}
