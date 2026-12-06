import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../data/repositories/auth_repository.dart';
import '../../../data/repositories/msafe_repository.dart';
import '../../../domain/models.dart';
import '../../core/msafe_theme.dart';

class ChatbotFab extends StatelessWidget {
  const ChatbotFab({super.key});

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthRepository>().user;
    if (user == null || !user.role.isStaff) {
      return const SizedBox.shrink();
    }
    return FloatingActionButton.extended(
      heroTag: 'msafe-chatbot-fab',
      backgroundColor: MsafeColors.yellowSoft,
      foregroundColor: Colors.black,
      icon: const Icon(Icons.smart_toy_outlined, size: 18),
      onPressed: () => showModalBottomSheet(
        context: context,
        isScrollControlled: true,
        backgroundColor: Colors.transparent,
        builder: (_) => const _ChatbotSheet(),
      ),
      label: const Text('RAG Assistant', style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold)),
    );
  }
}

class _ChatbotSheet extends StatefulWidget {
  const _ChatbotSheet();

  @override
  State<_ChatbotSheet> createState() => _ChatbotSheetState();
}

class _ChatbotSheetState extends State<_ChatbotSheet> {
  static const _suggestions = {
    MsafeRole.shiftIncharge: [
      'Prepare the shift safety report',
      'Which workers on my shift have violations?',
      'What are the methane alert limits?',
    ],
    MsafeRole.safetyOfficer: [
      'Generate the statutory PPE register for this month',
      'Who are the repeat offenders?',
      'Report for worker W001',
    ],
    MsafeRole.mineManager: [
      'Generate the mine operations summary',
      'Show recent critical alerts',
      'How is the risk score calculated?',
    ],
  };

  final _ctrl = TextEditingController();
  final _scrollCtrl = ScrollController();
  final List<ChatMessage> _log = [
    const ChatMessage(
      fromMe: false,
      text: 'Hi, I answer from the M-SAFE knowledge base and records your role can see, and I can generate standard PDF reports. Ask me something.',
    ),
  ];
  bool _busy = false;

  Future<void> _send([String? preset]) async {
    final q = (preset ?? _ctrl.text).trim();
    if (q.isEmpty || _busy) return;
    _ctrl.clear();
    final history = List<ChatMessage>.from(_log);
    setState(() {
      _busy = true;
      _log.add(ChatMessage(fromMe: true, text: q));
    });
    _scrollToBottom();

    try {
      final res = await context.read<MsafeRepository>().sendChat(message: q, history: history);
      final sources = (res['sources'] as List? ?? [])
          .map((e) => ChatSource.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();
      final reportJson = res['report'];
      final report = reportJson is Map ? ChatReportCard.fromJson(Map<String, dynamic>.from(reportJson)) : null;

      setState(() {
        _log.add(ChatMessage(
          fromMe: false,
          text: (res['answer'] ?? '').toString(),
          sources: sources,
          report: report,
          notice: res['notice']?.toString(),
        ));
      });
    } catch (e) {
      setState(() => _log.add(ChatMessage(fromMe: false, text: e.toString())));
    } finally {
      if (mounted) {
        setState(() => _busy = false);
        _scrollToBottom();
      }
    }
  }

  Future<void> _downloadPdf(ChatReportCard report) async {
    try {
      final msg = await context.read<MsafeRepository>().downloadChatReportPdf(report);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
      }
    } catch (e) {
      setState(() => _log.add(ChatMessage(fromMe: false, text: e.toString())));
    }
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollCtrl.hasClients) {
        _scrollCtrl.animateTo(_scrollCtrl.position.maxScrollExtent, duration: const Duration(milliseconds: 220), curve: Curves.easeOut);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthRepository>().user;
    if (user == null || !user.role.isStaff) {
      return const SizedBox.shrink();
    }
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return Padding(
      padding: EdgeInsets.only(bottom: bottomInset),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: Container(
            height: MediaQuery.of(context).size.height * 0.76,
            decoration: const BoxDecoration(
              color: MsafeColors.surfaceDark,
              borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
            ),
            child: Column(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  decoration: const BoxDecoration(
                    color: MsafeColors.sidebarBg,
                    borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('M-SAFE RAG Assistant', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16)),
                          Text('Scoped to ${user.role.label}', style: const TextStyle(color: MsafeColors.cyanAccent, fontSize: 11.5)),
                        ],
                      ),
                      IconButton(
                        icon: const Icon(Icons.close, color: Colors.white),
                        onPressed: () => Navigator.pop(context),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: ListView(
                    controller: _scrollCtrl,
                    padding: const EdgeInsets.all(14),
                    children: [
                      for (final m in _log) _bubble(m),
                      if (_busy)
                        Align(
                          alignment: Alignment.centerLeft,
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                            decoration: BoxDecoration(color: MsafeColors.surfaceElevated, borderRadius: BorderRadius.circular(14)),
                            child: const Text('Searching SOPs & records…', style: TextStyle(color: Colors.white70)),
                          ),
                        ),
                      if (_log.length == 1 && !_busy)
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: (_suggestions[user.role] ?? []).map((s) {
                            return ActionChip(
                              label: Text(s, style: const TextStyle(fontSize: 12, color: Colors.white)),
                              backgroundColor: MsafeColors.surfaceElevated,
                              side: BorderSide(color: Colors.white.withValues(alpha: 0.15)),
                              onPressed: () => _send(s),
                            );
                          }).toList(),
                        ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.fromLTRB(12, 8, 12, 14),
                  decoration: BoxDecoration(border: Border(top: BorderSide(color: Colors.white.withValues(alpha: 0.10)))),
                  child: Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _ctrl,
                          maxLength: 1000,
                          style: const TextStyle(color: Colors.white),
                          onSubmitted: (_) => _send(),
                          decoration: InputDecoration(
                            counterText: '',
                            hintText: 'Ask SOPs, alerts, or request a PDF report…',
                            hintStyle: const TextStyle(color: Colors.white54, fontSize: 13),
                            filled: true,
                            fillColor: MsafeColors.surfaceElevated,
                            isDense: true,
                            contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(999), borderSide: BorderSide.none),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      ElevatedButton(
                        onPressed: _busy ? null : _send,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: MsafeColors.yellow,
                          foregroundColor: Colors.black,
                          shape: const StadiumBorder(),
                        ),
                        child: const Text('Send', style: TextStyle(fontWeight: FontWeight.bold)),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _bubble(ChatMessage m) {
    return Align(
      alignment: m.fromMe ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(12),
        constraints: const BoxConstraints(maxWidth: 420),
        decoration: BoxDecoration(
          color: m.fromMe ? MsafeColors.yellow : MsafeColors.surfaceElevated,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(m.text, style: TextStyle(fontSize: 13.5, color: m.fromMe ? Colors.black : Colors.white)),
            if (m.report != null) ...[
              const SizedBox(height: 8),
              InkWell(
                onTap: () => _downloadPdf(m.report!),
                child: Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(color: MsafeColors.surfaceDark, borderRadius: BorderRadius.circular(12)),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(m.report!.title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: Colors.white)),
                            Text('${m.report!.scope} · ${m.report!.periodLabel}', style: const TextStyle(fontSize: 11, color: Colors.white60)),
                          ],
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(color: MsafeColors.yellow, borderRadius: BorderRadius.circular(999)),
                        child: const Text('PDF', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: Colors.black)),
                      ),
                    ],
                  ),
                ),
              ),
            ],
            if (m.sources.isNotEmpty) ...[
              const SizedBox(height: 6),
              Wrap(
                spacing: 4,
                runSpacing: 4,
                children: m.sources
                    .map((s) => Container(
                          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                          decoration: BoxDecoration(color: Colors.black26, borderRadius: BorderRadius.circular(999)),
                          child: Text('${s.ref} · ${s.source}: ${s.title}', style: const TextStyle(fontSize: 10.5, color: MsafeColors.cyanAccent)),
                        ))
                    .toList(),
              ),
            ],
            if (m.notice != null && m.notice!.isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(m.notice!, style: const TextStyle(fontSize: 11, fontStyle: FontStyle.italic, color: Colors.white60)),
            ],
          ],
        ),
      ),
    );
  }
}
