import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../utils/workspace_store.dart';

class TemplateManagerScreen extends StatefulWidget {
  const TemplateManagerScreen({super.key, this.pickMode = false});

  /// When true, tapping "Use Template" pops and returns the selected template.
  final bool pickMode;

  @override
  State<TemplateManagerScreen> createState() => _TemplateManagerScreenState();
}

class _TemplateManagerScreenState extends State<TemplateManagerScreen> {
  late List<MessageTemplate> _templates = WorkspaceStore.getTemplates();
  bool _searching = false;
  String _query = '';
  int _tabIndex = 0; // 0 = My Templates, 1 = Personalized

  IconData _categoryIcon(String category) {
    return switch (category) {
      'meeting' => Icons.event_note_outlined,
      'payment' => Icons.receipt_long_outlined,
      'thanks' => Icons.favorite_border_rounded,
      'offer' => Icons.campaign_outlined,
      'followup' => Icons.mark_chat_read_outlined,
      _ => Icons.description_outlined,
    };
  }

  List<MessageTemplate> get _filtered {
    final q = _query.trim().toLowerCase();
    return _templates.where((tpl) {
      if (_tabIndex == 1 && !tpl.isPersonalized) return false;
      if (q.isEmpty) return true;
      return tpl.title.toLowerCase().contains(q) ||
          tpl.body.toLowerCase().contains(q);
    }).toList();
  }

  Future<void> _openEditor([MessageTemplate? existing]) async {
    final titleCtrl = TextEditingController(text: existing?.title ?? '');
    final bodyCtrl = TextEditingController(text: existing?.body ?? '');
    String category = existing?.category ?? 'general';

    final saved = await showModalBottomSheet<MessageTemplate>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (context) => StatefulBuilder(
        builder: (context, setModalState) {
          final colors = Theme.of(context).colorScheme;
          void insertTag(String tag) {
            final text = bodyCtrl.text;
            final sel = bodyCtrl.selection;
            final start = sel.isValid ? sel.start : text.length;
            final end = sel.isValid ? sel.end : text.length;
            final updated = text.replaceRange(start, end, tag);
            bodyCtrl.value = TextEditingValue(
              text: updated,
              selection: TextSelection.collapsed(offset: start + tag.length),
            );
          }

          return Padding(
            padding: EdgeInsets.fromLTRB(
              20,
              20,
              20,
              MediaQuery.viewInsetsOf(context).bottom + 20,
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          existing == null
                              ? 'Create New Template'
                              : 'Edit Template',
                          style: Theme.of(context).textTheme.titleLarge
                              ?.copyWith(fontWeight: FontWeight.w700),
                        ),
                      ),
                      IconButton(
                        onPressed: () => Navigator.pop(context),
                        icon: const Icon(Icons.close_rounded),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: titleCtrl,
                    textCapitalization: TextCapitalization.words,
                    decoration: const InputDecoration(
                      labelText: 'Template title',
                      hintText: 'e.g. Meeting Reminder',
                    ),
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    controller: bodyCtrl,
                    minLines: 4,
                    maxLines: 6,
                    maxLength: 1000,
                    decoration: const InputDecoration(
                      labelText: 'Message content',
                      hintText: 'Hi {name}, ...',
                      alignLabelWithHint: true,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Insert placeholder',
                    style: Theme.of(context).textTheme.labelMedium?.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    children: [
                      for (final tag in const ['{name}', '{date}', '{time}'])
                        ActionChip(
                          label: Text(tag),
                          onPressed: () => insertTag(tag),
                        ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  FilledButton(
                    onPressed: () {
                      final title = titleCtrl.text.trim();
                      final body = bodyCtrl.text.trim();
                      if (title.isEmpty || body.isEmpty) return;
                      Navigator.pop(
                        context,
                        MessageTemplate(
                          id:
                              existing?.id ??
                              'tpl_${DateTime.now().millisecondsSinceEpoch}',
                          title: title,
                          body: body,
                          category: category,
                        ),
                      );
                    },
                    child: Text(
                      existing == null ? 'Save Template' : 'Update Template',
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );

    Future.delayed(const Duration(milliseconds: 400), () {
      titleCtrl.dispose();
      bodyCtrl.dispose();
    });

    if (saved == null || !mounted) return;
    final next = [..._templates];
    final idx = next.indexWhere((e) => e.id == saved.id);
    if (idx >= 0) {
      next[idx] = saved;
    } else {
      next.insert(0, saved);
    }
    await WorkspaceStore.saveTemplates(next);
    if (mounted) setState(() => _templates = next);
  }

  Future<void> _deleteTemplate(MessageTemplate tpl) async {
    final next = _templates.where((e) => e.id != tpl.id).toList();
    await WorkspaceStore.saveTemplates(next);
    if (mounted) setState(() => _templates = next);
  }

  Future<void> _useTemplate(MessageTemplate tpl) async {
    if (widget.pickMode) {
      Navigator.pop(context, tpl);
      return;
    }
    await Clipboard.setData(ClipboardData(text: tpl.body));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Copied "${tpl.title}" to clipboard')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final items = _filtered;

    return Scaffold(
      appBar: AppBar(
        title: _searching
            ? TextField(
                autofocus: true,
                decoration: const InputDecoration(
                  hintText: 'Search templates...',
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                  filled: false,
                  contentPadding: EdgeInsets.zero,
                ),
                onChanged: (v) => setState(() => _query = v),
              )
            : const Text(
                'Template Manager',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
        actions: [
          IconButton(
            tooltip: _searching ? 'Close search' : 'Search',
            onPressed: () => setState(() {
              _searching = !_searching;
              if (!_searching) _query = '';
            }),
            icon: Icon(_searching ? Icons.close_rounded : Icons.search_rounded),
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 600),
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
                  child: Row(
                    children: [
                      Expanded(
                        child: _TabPill(
                          label: 'My Templates',
                          selected: _tabIndex == 0,
                          onTap: () => setState(() => _tabIndex = 0),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _TabPill(
                          label: 'Personalized',
                          selected: _tabIndex == 1,
                          onTap: () => setState(() => _tabIndex = 1),
                        ),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: items.isEmpty
                      ? Center(
                          child: Padding(
                            padding: const EdgeInsets.all(32),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.description_outlined,
                                  size: 44,
                                  color: colors.onSurfaceVariant,
                                ),
                                const SizedBox(height: 12),
                                Text(
                                  'No templates found',
                                  style: Theme.of(context).textTheme.titleMedium
                                      ?.copyWith(fontWeight: FontWeight.w600),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  'Create reusable messages with {name} placeholders.',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    color: colors.onSurfaceVariant,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        )
                      : ListView.separated(
                          padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
                          itemCount: items.length,
                          separatorBuilder: (_, _) =>
                              const SizedBox(height: 12),
                          itemBuilder: (context, index) {
                            final tpl = items[index];
                            return Card(
                              child: Padding(
                                padding: const EdgeInsets.all(14),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Container(
                                      width: 42,
                                      height: 42,
                                      decoration: BoxDecoration(
                                        color: colors.primaryContainer,
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                      child: Icon(
                                        _categoryIcon(tpl.category),
                                        color: colors.onPrimaryContainer,
                                        size: 20,
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Row(
                                            children: [
                                              Expanded(
                                                child: Text(
                                                  tpl.title,
                                                  style: const TextStyle(
                                                    fontWeight: FontWeight.w600,
                                                    fontSize: 15,
                                                  ),
                                                ),
                                              ),
                                              PopupMenuButton<String>(
                                                icon: Icon(
                                                  Icons.more_vert_rounded,
                                                  size: 20,
                                                  color:
                                                      colors.onSurfaceVariant,
                                                ),
                                                onSelected: (action) {
                                                  if (action == 'edit') {
                                                    _openEditor(tpl);
                                                  } else if (action ==
                                                      'delete') {
                                                    _deleteTemplate(tpl);
                                                  }
                                                },
                                                itemBuilder: (_) => const [
                                                  PopupMenuItem(
                                                    value: 'edit',
                                                    child: Text('Edit'),
                                                  ),
                                                  PopupMenuItem(
                                                    value: 'delete',
                                                    child: Text('Delete'),
                                                  ),
                                                ],
                                              ),
                                            ],
                                          ),
                                          Text(
                                            tpl.body,
                                            maxLines: 2,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              color: colors.onSurfaceVariant,
                                              height: 1.4,
                                              fontSize: 13,
                                            ),
                                          ),
                                          const SizedBox(height: 10),
                                          Row(
                                            children: [
                                              if (tpl.isPersonalized)
                                                Container(
                                                  padding:
                                                      const EdgeInsets.symmetric(
                                                        horizontal: 8,
                                                        vertical: 3,
                                                      ),
                                                  decoration: BoxDecoration(
                                                    color: colors
                                                        .surfaceContainerHighest,
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                          8,
                                                        ),
                                                  ),
                                                  child: Text(
                                                    'Personalized',
                                                    style: TextStyle(
                                                      fontSize: 11,
                                                      color: colors
                                                          .onSurfaceVariant,
                                                      fontWeight:
                                                          FontWeight.w500,
                                                    ),
                                                  ),
                                                ),
                                              const Spacer(),
                                              FilledButton.tonal(
                                                style: FilledButton.styleFrom(
                                                  minimumSize: const Size(
                                                    0,
                                                    34,
                                                  ),
                                                  padding:
                                                      const EdgeInsets.symmetric(
                                                        horizontal: 12,
                                                      ),
                                                  shape: RoundedRectangleBorder(
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                          10,
                                                        ),
                                                  ),
                                                ),
                                                onPressed: () =>
                                                    _useTemplate(tpl),
                                                child: const Text(
                                                  'Use Template',
                                                  style: TextStyle(
                                                    fontSize: 12,
                                                    fontWeight: FontWeight.w600,
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
                  child: FilledButton.icon(
                    onPressed: () => _openEditor(),
                    icon: const Icon(Icons.add_circle_outline_rounded),
                    label: const Text('Create New Template'),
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

class _TabPill extends StatelessWidget {
  const _TabPill({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Material(
      color: selected ? colors.primaryContainer : colors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(
          color: selected ? colors.primary : colors.outlineVariant,
        ),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: Center(
            child: Text(
              label,
              style: TextStyle(
                fontWeight: FontWeight.w600,
                fontSize: 13,
                color: selected
                    ? colors.onPrimaryContainer
                    : colors.onSurfaceVariant,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
