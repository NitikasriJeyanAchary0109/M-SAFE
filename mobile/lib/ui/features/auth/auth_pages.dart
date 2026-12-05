import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import '../../../data/repositories/auth_repository.dart';
import '../../../domain/models.dart';
import '../../core/msafe_theme.dart';
import '../../core/msafe_widgets.dart';

class SplashPage extends StatefulWidget {
  const SplashPage({super.key});

  @override
  State<SplashPage> createState() => _SplashPageState();
}

class _SplashPageState extends State<SplashPage> {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer(const Duration(milliseconds: 1800), _goNext);
  }

  void _goNext() {
    if (!mounted) return;
    final user = context.read<AuthRepository>().user;
    context.go(user != null ? user.role.homeRoute : '/roles');
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: MsafeColors.splashBg,
      body: GestureDetector(
        onTap: _goNext,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 406),
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Image.asset('assets/images/logo.png', fit: BoxFit.contain),
            ),
          ),
        ),
      ),
    );
  }
}

class RoleSelectPage extends StatelessWidget {
  const RoleSelectPage({super.key});

  static const _roles = [
    (slug: 'worker', label: 'MINE\nWORKERS', artLeft: true),
    (slug: 'shift-in-charge', label: 'SHIFT IN\nCHARGE', artLeft: false),
    (slug: 'safety-officer', label: 'SAFETY\nOFFICER', artLeft: true),
    (slug: 'manager', label: 'MINE\nMANAGER', artLeft: false),
  ];

  @override
  Widget build(BuildContext context) {
    return MsafeScreenShell(
      dark: true,
      child: Column(
        children: [
          const BrandHeader(title: 'Role Selection'),
          const SizedBox(height: 16),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Column(
              children: _roles.map((r) {
                return Padding(
                  padding: const EdgeInsets.only(bottom: 16),
                  child: InkWell(
                    onTap: () => context.go('/login/${r.slug}'),
                    borderRadius: BorderRadius.circular(44),
                    child: Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: MsafeColors.outerGlass,
                        borderRadius: BorderRadius.circular(44),
                      ),
                      child: Container(
                        height: 140,
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                        decoration: BoxDecoration(
                          color: MsafeColors.cardTeal.withValues(alpha: 0.85),
                          borderRadius: BorderRadius.circular(36),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          textDirection: r.artLeft ? TextDirection.ltr : TextDirection.rtl,
                          children: [
                            Transform(
                              alignment: Alignment.center,
                              transform: r.artLeft ? Matrix4.identity() : Matrix4.diagonal3Values(-1, 1, 1),
                              child: SvgPicture.asset('assets/images/role-illustration.svg', width: 140, height: 118),
                            ),
                            Text(
                              r.label,
                              style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold, height: 1.2),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
          ),
        ],
      ),
    );
  }
}

class LoginPage extends StatefulWidget {
  const LoginPage({super.key, required this.slug});
  final String slug;

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final _idCtrl = TextEditingController();
  bool _busy = false;
  String _error = '';
  bool _showHelp = false;

  static const _slugMap = {
    'worker': MsafeRole.mineWorker,
    'shift-in-charge': MsafeRole.shiftIncharge,
    'safety-officer': MsafeRole.safetyOfficer,
    'manager': MsafeRole.mineManager,
  };

  Future<void> _submit(MsafeRole role) async {
    final id = _idCtrl.text.trim();
    if (id.isEmpty) return;
    setState(() {
      _busy = true;
      _error = '';
    });
    final res = await context.read<AuthRepository>().login(role, id);
    if (!mounted) return;
    setState(() => _busy = false);
    if (res.success) {
      context.go(role.homeRoute);
    } else {
      setState(() => _error = res.error ?? 'Sign in failed.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final role = _slugMap[widget.slug] ?? MsafeRole.mineWorker;

    return MsafeScreenShell(
      dark: true,
      child: Column(
        children: [
          BrandHeader(title: 'Log In', onBack: () => context.go('/roles')),
          const SizedBox(height: 22),
          GlassCard(
            radius: 44,
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(role.idLabel, style: const TextStyle(color: Colors.white, fontSize: 16)),
                const SizedBox(height: 8),
                TextField(
                  controller: _idCtrl,
                  textCapitalization: TextCapitalization.characters,
                  onSubmitted: (_) => _submit(role),
                  style: const TextStyle(fontSize: 16, color: MsafeColors.inputText),
                  decoration: InputDecoration(
                    hintText: switch (role) {
                      MsafeRole.mineWorker => 'e.g. W001',
                      MsafeRole.shiftIncharge => 'e.g. SI001',
                      MsafeRole.safetyOfficer => 'e.g. SO001',
                      MsafeRole.mineManager => 'e.g. MM001',
                    },
                    filled: true,
                    fillColor: Colors.white,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(15), borderSide: BorderSide.none),
                    focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(15), borderSide: const BorderSide(color: MsafeColors.yellowSoft, width: 2)),
                  ),
                ),
                const SizedBox(height: 16),
                YellowButton(label: _busy ? 'Checking…' : 'Continue', busy: _busy, onPressed: () => _submit(role)),
                if (_error.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Center(child: Text(_error, textAlign: TextAlign.center, style: const TextStyle(color: Color(0xFFFFD9D9), fontSize: 13.5))),
                ],
              ],
            ),
          ),
          const SizedBox(height: 20),
          SvgPicture.asset('assets/images/login-illustration.svg', width: 340),
          const SizedBox(height: 24),
          Wrap(
            alignment: WrapAlignment.center,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              const Text('Don’t have an account? ', style: TextStyle(color: Colors.black87, fontSize: 15)),
              TextButton(
                onPressed: () => setState(() => _showHelp = !_showHelp),
                child: const Text('Contact Admin', style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold, fontSize: 15)),
              ),
            ],
          ),
          if (_showHelp)
            const Padding(
              padding: EdgeInsets.only(top: 4),
              child: Text(
                'IDs are issued by your Mine Manager or Safety Officer.',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.black87, fontSize: 13),
              ),
            ),
        ],
      ),
    );
  }
}
