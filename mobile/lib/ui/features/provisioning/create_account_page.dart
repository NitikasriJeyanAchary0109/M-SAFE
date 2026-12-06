import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import '../../../data/repositories/auth_repository.dart';
import '../../../data/repositories/msafe_repository.dart';
import '../../core/msafe_theme.dart';
import '../../core/msafe_widgets.dart';
import '../chatbot/chatbot_sheet.dart';

class CreateAccountPage extends StatefulWidget {
  const CreateAccountPage({super.key, required this.kind});
  final String kind; // worker | shift_incharge | safety_officer

  @override
  State<CreateAccountPage> createState() => _CreateAccountPageState();
}

class _CreateAccountPageState extends State<CreateAccountPage> {
  static const _shifts = ['Shift A (06:00 - 14:00)', 'Shift B (14:00 - 22:00)', 'Shift C (22:00 - 06:00)'];
  static const _zones = [
    ('zone-a', 'Zone A'),
    ('zone-b', 'Zone B'),
    ('zone-c', 'Zone C'),
    ('zone-d', 'Zone D'),
  ];

  final _idCtrl = TextEditingController();
  final _nameCtrl = TextEditingController();
  final _desigCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _dobCtrl = TextEditingController();
  final _bloodCtrl = TextEditingController();
  final _addrCtrl = TextEditingController();
  String _shift = _shifts.first;
  String _zone = 'zone-c';
  bool _busy = false;
  String _error = '';
  String _done = '';

  Future<void> _submit() async {
    final name = _nameCtrl.text.trim();
    final id = _idCtrl.text.trim();
    if (name.isEmpty || (widget.kind != 'worker' && id.isEmpty)) {
      setState(() => _error = 'Please fill in all required fields.');
      return;
    }

    setState(() {
      _busy = true;
      _error = '';
      _done = '';
    });

    try {
      final repo = context.read<MsafeRepository>();
      if (widget.kind == 'worker') {
        await repo.createWorker({
          if (id.isNotEmpty) 'worker_id': id,
          'name': name,
          'shift': _shift,
          'assigned_zone': _zone,
          'contact_number': _phoneCtrl.text.trim(),
          'dob': _dobCtrl.text.trim(),
          'blood_group': _bloodCtrl.text.trim(),
          'address': _addrCtrl.text.trim(),
          'working_area': _zones.firstWhere((z) => z.$1 == _zone).$2,
          'designation': _desigCtrl.text.trim(),
        });
      } else {
        await repo.createStaff({
          'role': widget.kind,
          'staff_id': id,
          'name': name,
          'designation': _desigCtrl.text.trim(),
          'phone': _phoneCtrl.text.trim(),
          'dob': _dobCtrl.text.trim(),
          'shift': _shift,
          'blood_group': _bloodCtrl.text.trim(),
          'address': _addrCtrl.text.trim(),
        });
      }
      setState(() {
        _done = '$name was created.';
        _idCtrl.clear();
        _nameCtrl.clear();
        _desigCtrl.clear();
        _phoneCtrl.clear();
        _dobCtrl.clear();
        _bloodCtrl.clear();
        _addrCtrl.clear();
      });
    } catch (e) {
      setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final me = context.watch<AuthRepository>().user!;
    final title = switch (widget.kind) {
      'worker' => 'Create Workers',
      'shift_incharge' => 'Create Shift In Charge',
      _ => 'Create Safety Officer',
    };
    final idLabel = switch (widget.kind) {
      'worker' => 'Worker ID',
      'shift_incharge' => 'Shift In Charge ID',
      _ => 'Safety Officer ID',
    };

    return MsafeScreenShell(
      dark: true,
      floatingActionButton: const ChatbotFab(),
      child: Column(
        children: [
          BrandHeader(title: title, onBack: () => context.go(me.role.homeRoute)),
          const SizedBox(height: 12),
          GlassCard(
            radius: 40,
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 110,
                      height: 118,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(color: MsafeColors.yellowSoft, borderRadius: BorderRadius.circular(28)),
                      child: const Text('Photo', style: TextStyle(color: Colors.black54, fontSize: 13)),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        children: [
                          FieldBox(label: idLabel, controller: _idCtrl, hint: widget.kind == 'worker' ? 'auto if empty' : 'required'),
                          const SizedBox(height: 8),
                          FieldBox(label: 'Name', controller: _nameCtrl, hint: 'Full name'),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(child: FieldBox(label: 'Role', controller: _desigCtrl)),
                    const SizedBox(width: 10),
                    Expanded(child: FieldBox(label: 'Phone Number', controller: _phoneCtrl, keyboardType: TextInputType.phone)),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(child: FieldBox(label: 'DOB', controller: _dobCtrl, hint: 'YYYY-MM-DD')),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _dropdown(
                        label: 'Shift',
                        value: _shift,
                        items: _shifts.map((s) => DropdownMenuItem(value: s, child: Text(s.split(' (').first))).toList(),
                        onChanged: (v) => setState(() => _shift = v ?? _shifts.first),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(child: FieldBox(label: 'Blood Group', controller: _bloodCtrl)),
                    const SizedBox(width: 10),
                    Expanded(
                      child: widget.kind == 'worker'
                          ? _dropdown(
                              label: 'Working Area',
                              value: _zone,
                              items: _zones.map((z) => DropdownMenuItem(value: z.$1, child: Text(z.$2))).toList(),
                              onChanged: (v) => setState(() => _zone = v ?? 'zone-c'),
                            )
                          : const SizedBox.shrink(),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                FieldBox(label: 'Address', controller: _addrCtrl),
                const SizedBox(height: 10),
                const Text(
                  'Per SIH guidelines, sign-in uses the issued ID only (no password required).',
                  style: TextStyle(color: Colors.white70, fontSize: 12),
                ),
                const SizedBox(height: 14),
                YellowButton(
                  label: _busy ? 'Saving…' : (widget.kind == 'worker' ? 'Create Account' : 'Continue'),
                  busy: _busy,
                  onPressed: _submit,
                ),
                if (_error.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Text(_error, textAlign: TextAlign.center, style: const TextStyle(color: Color(0xFFFFD9D9), fontSize: 13.5)),
                ],
                if (_done.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Text(_done, textAlign: TextAlign.center, style: const TextStyle(color: Color(0xFFD6FFD6), fontSize: 13.5)),
                ],
              ],
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              TextButton(
                onPressed: () => context.go(me.role.homeRoute),
                child: const Text('Back', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, decoration: TextDecoration.underline, decorationColor: Colors.white)),
              ),
              TextButton(
                onPressed: () async {
                  await context.read<AuthRepository>().logout();
                  if (context.mounted) context.go('/roles');
                },
                child: const Text('Log out', style: TextStyle(color: Colors.white70, decoration: TextDecoration.underline, decorationColor: Colors.white70)),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _dropdown({
    required String label,
    required String value,
    required List<DropdownMenuItem<String>> items,
    required ValueChanged<String?> onChanged,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(color: Colors.white, fontSize: 15)),
        const SizedBox(height: 4),
        Container(
          height: 44,
          padding: const EdgeInsets.symmetric(horizontal: 10),
          decoration: BoxDecoration(color: MsafeColors.inputWhite, borderRadius: BorderRadius.circular(15)),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<String>(
              value: value,
              isExpanded: true,
              dropdownColor: MsafeColors.inputWhite,
              items: items,
              onChanged: onChanged,
              style: const TextStyle(fontSize: 14, color: MsafeColors.inputText),
            ),
          ),
        ),
      ],
    );
  }
}
