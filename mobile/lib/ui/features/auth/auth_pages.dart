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
    _timer = Timer(const Duration(milliseconds: 1400), _goNext);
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
            constraints: const BoxConstraints(maxWidth: 380),
            child: Padding(
              padding: const EdgeInsets.all(24),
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
    (slug: 'worker', label: 'MINE WORKERS', desc: 'Personal gate clearance, vitals, logs & SOS', artLeft: true),
    (slug: 'shift-in-charge', label: 'SHIFT IN CHARGE', desc: 'Shift crew monitoring, zone gas & RAG assistant', artLeft: false),
    (slug: 'safety-officer', label: 'SAFETY OFFICER', desc: 'DGMS audits, repeat offenders & provisioning', artLeft: true),
    (slug: 'manager', label: 'MINE MANAGER', desc: 'Executive oversight, risk index & staff directory', artLeft: false),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: MsafeColors.canvasDark,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final wide = constraints.maxWidth >= 780;
            return SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
              child: Center(
                child: ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: wide ? 920 : 440),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Image.asset('assets/images/logo-mark.png', width: 58, height: 58),
                          const SizedBox(width: 14),
                          const Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('M-SAFE · Role Selection', style: TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.w800)),
                                Text('SIH 25182 — Smart PPE Compliance Monitoring & Reporting System', style: TextStyle(color: MsafeColors.cyanAccent, fontSize: 12.5)),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 24),
                      GridView.builder(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        itemCount: _roles.length,
                        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: wide ? 2 : 1,
                          crossAxisSpacing: 16,
                          mainAxisSpacing: 16,
                          mainAxisExtent: 150,
                        ),
                        itemBuilder: (_, i) {
                          final r = _roles[i];
                          return InkWell(
                            onTap: () => context.go('/login/${r.slug}'),
                            borderRadius: BorderRadius.circular(24),
                            child: Container(
                              padding: const EdgeInsets.all(16),
                              decoration: BoxDecoration(
                                color: MsafeColors.surfaceDark,
                                borderRadius: BorderRadius.circular(24),
                                border: Border.all(color: Colors.white.withValues(alpha: 0.12)),
                              ),
                              child: Row(
                                children: [
                                  Transform(
                                    alignment: Alignment.center,
                                    transform: r.artLeft ? Matrix4.identity() : Matrix4.diagonal3Values(-1, 1, 1),
                                    child: SvgPicture.asset('assets/images/role-illustration.svg', width: 112, height: 100),
                                  ),
                                  const SizedBox(width: 14),
                                  Expanded(
                                    child: Column(
                                      mainAxisAlignment: MainAxisAlignment.center,
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(r.label, style: const TextStyle(color: MsafeColors.yellow, fontSize: 16, fontWeight: FontWeight.w800)),
                                        const SizedBox(height: 4),
                                        Text(r.desc, style: const TextStyle(color: Colors.white70, fontSize: 12.5)),
                                      ],
                                    ),
                                  ),
                                  const Icon(Icons.arrow_forward_ios_rounded, color: Colors.white54, size: 16),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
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

  static const _slugMap = {
    'worker': MsafeRole.mineWorker,
    'shift-in-charge': MsafeRole.shiftIncharge,
    'safety-officer': MsafeRole.safetyOfficer,
    'manager': MsafeRole.mineManager,
  };

  Future<void> _submit(MsafeRole role) async {
    final id = _idCtrl.text.trim();
    if (id.isEmpty) return;
    setState(() { _busy = true; _error = ''; });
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
    final sampleId = switch (role) {
      MsafeRole.mineWorker => 'W001',
      MsafeRole.shiftIncharge => 'SI001',
      MsafeRole.safetyOfficer => 'SO001',
      MsafeRole.mineManager => 'MM001',
    };

    return Scaffold(
      backgroundColor: MsafeColors.canvasDark,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 460),
              child: Container(
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  color: MsafeColors.surfaceDark,
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(color: Colors.white.withValues(alpha: 0.12)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        IconButton(
                          onPressed: () => context.go('/roles'),
                          icon: const Icon(Icons.arrow_back_rounded, color: Colors.white),
                        ),
                        Image.asset('assets/images/logo-mark.png', width: 42, height: 42),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text('M-SAFE Log In', style: TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.bold)),
                              Text(role.label, style: const TextStyle(color: MsafeColors.yellow, fontSize: 13, fontWeight: FontWeight.w600)),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 18),
                    Center(child: SvgPicture.asset('assets/images/login-illustration.svg', height: 150)),
                    const SizedBox(height: 18),
                    Text(role.idLabel, style: const TextStyle(color: Colors.white70, fontSize: 14)),
                    const SizedBox(height: 8),
                    TextField(
                      controller: _idCtrl,
                      textCapitalization: TextCapitalization.characters,
                      onSubmitted: (_) => _submit(role),
                      style: const TextStyle(fontSize: 16, color: Colors.white),
                      decoration: InputDecoration(
                        hintText: 'Enter ID (demo: $sampleId)',
                        hintStyle: const TextStyle(color: Colors.white38),
                        filled: true,
                        fillColor: MsafeColors.surfaceElevated,
                        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
                        focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: MsafeColors.yellow, width: 2)),
                      ),
                    ),
                    const SizedBox(height: 16),
                    YellowButton(label: _busy ? 'Verifying…' : 'Continue', busy: _busy, onPressed: () => _submit(role)),
                    if (_error.isNotEmpty) ...[
                      const SizedBox(height: 10),
                      Text(_error, style: const TextStyle(color: MsafeColors.alertCoral, fontSize: 13)),
                    ],
                    const SizedBox(height: 14),
                    const Text(
                      'ID-only authentication per SIH jury specification. IDs are provisioned by your Mine Manager or Safety Officer.',
                      style: TextStyle(color: Colors.white54, fontSize: 11.5),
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
}
