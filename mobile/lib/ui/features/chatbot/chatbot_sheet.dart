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
    return FloatingActionButton.extended(
      heroTag: 'msafe-chatbot-fab',
      backgroundColor: MsafeColors.yellowSoft,
      foregroundColor: Colors.black,
      onPressed: () => showModalBottomSheet(
        context: context,
        isScrollControlled: true,
        backgroundColor: Colors.transparent,
        builder: (_) => const _ChatbotSheet(),
      ),
      label: const Text('Chatbot', style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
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
    MsafeRole.mineWorker: ['Generate my compliance report', 'What PPE do I need at the gate?', 'How many non-compliance days do I have?'],
    MsafeRole.shiftIncharge: ['Prepare the shift safety report', 'Which workers on my shift have violations?', 'What are the methane alert limits?'],
    MsafeRole.safetyOfficer: ['Generate the statutory PPE register for this month', 'Who are the repeat offenders?', 'Report for worker W001'],
    MsafeRole.mineManager: ['Generate the mine operations summary', 'Show recent critical alerts', 'How is the risk score calculated?'],
  };

  final _ctrl = TextEditingController();
  final _scrollCtrl = ScrollController();
  final List<ChatMessage> _log = [
    const ChatMessage(
      fromMe: false,
      text: 'Hi, I answer from the M-SAFE knowledge base and records you are allowed to see, and I can generate standard PDF reports. Ask me something.',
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
    final role = context.watch<AuthRepository>().user?.role ?? MsafeRole.mineWorker;
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return Padding(
      padding: EdgeInsets.only(bottom: bottomInset),
      child: Container(
        height: MediaQuery.of(context).size.height * 0.74,
        decoration: const BoxDecoration(
          color: Color(0xFFFAFAFA),
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: const BoxDecoration(
                color: MsafeColors.cardTeal,
                borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text('M-SAFE Assistant', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16)),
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
                padding: const EdgeInsets.all(12),
                children: [
                  for (final m in _log) _bubble(m),
                  if (_busy)
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                        decoration: BoxDecoration(color: MsafeColors.lightBg, borderRadius: BorderRadius.circular(16)),
                        child: const Text('Looking through the records…', style: TextStyle(color: Colors.black54)),
                      ),
                    ),
                  if (_log.length == 1 && !_busy)
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: (_suggestions[role] ?? []).map((s) {
                        return ActionChip(
                          label: Text(s, style: const TextStyle(fontSize: 12)),
                          backgroundColor: Colors.white,
                          onPressed: () => _send(s),
                        );
                      }).toList(),
                    ),
                ],
              ),
            ),
            Container(
              padding: const EdgeInsets.fromLTRB(10, 8, 10, 12),
              decoration: BoxDecoration(border: Border(top: BorderSide(color: Colors.black.withValues(alpha: 0.1)))),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _ctrl,
                      maxLength: 1000,
                      onSubmitted: (_) => _send(),
                      decoration: InputDecoration(
                        counterText: '',
                        hintText: 'Ask or request a report…',
                        filled: true,
                        fillColor: const Color(0xFFEEF3F4),
                        isDense: true,
                        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(999), borderSide: BorderSide.none),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  ElevatedButton(
                    onPressed: _busy ? null : _send,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: MsafeColors.yellowSoft,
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
    );
  }

  Widget _bubble(ChatMessage m) {
    return Align(
      alignment: m.fromMe ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(12),
        constraints: const BoxConstraints(maxWidth: 320),
        decoration: BoxDecoration(
          color: m.fromMe ? MsafeColors.yellowSoft : MsafeColors.lightBg,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(m.text, style: const TextStyle(fontSize: 14, color: MsafeColors.inputText)),
            if (m.report != null) ...[
              const SizedBox(height: 8),
              InkWell(
                onTap: () => _downloadPdf(m.report!),
                child: Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12)),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(m.report!.title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                            Text('${m.report!.scope} · ${m.report!.periodLabel}', style: const TextStyle(fontSize: 11, color: Colors.black54)),
                          ],
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(color: MsafeColors.yellowSoft, borderRadius: BorderRadius.circular(999)),
                        child: const Text('PDF', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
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
                          decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.85), borderRadius: BorderRadius.circular(999)),
                          child: Text('${s.ref} · ${s.source}: ${s.title}', style: const TextStyle(fontSize: 10.5)),
                        ))
                    .toList(),
              ),
            ],
            if (m.notice != null && m.notice!.isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(m.notice!, style: const TextStyle(fontSize: 11, fontStyle: FontStyle.italic, color: Colors.black54)),
            ],
          ],
        ),
      ),
    );
  }
}
