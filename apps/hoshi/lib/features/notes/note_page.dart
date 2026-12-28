import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme.dart';
import '../../core/note_repository.dart';
import '../../core/sources/source_providers.dart';
import '../../core/widgets/floating.dart';
import '../../core/widgets/floating_sheet.dart';
import '../../core/widgets/message_view.dart';
import '../../core/widgets/page_header.dart';
import 'markdown_edit.dart';
import 'note_view.dart';

/// Where the person writes about a title. What is typed is kept without asking.
class NotePage extends ConsumerStatefulWidget {
  const NotePage(this.titleKey, {super.key, this.name = ''});

  final TitleKey titleKey;
  final String name;

  @override
  ConsumerState<NotePage> createState() => _NotePageState();
}

class _NotePageState extends ConsumerState<NotePage>
    with WidgetsBindingObserver {
  final _text = TextEditingController();
  final _undo = UndoHistoryController();
  final _focus = FocusNode();
  late final NoteRepository _notes = ref.read(noteRepositoryProvider);
  Timer? _saving;
  var _loaded = false;
  var _preview = false;
  Object? _error;

  /// What is stored, as far as this page knows.
  var _saved = '';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _notes.read(widget.titleKey).then((text) {
      if (!mounted) return;
      _saved = text;
      _text
        ..text = text
        ..addListener(_changed);
      setState(() => _loaded = true);
    }).ignore();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) _save();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _save();
    _text.dispose();
    _undo.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _changed() {
    if (_text.text == _saved) return;
    _saving?.cancel();
    _saving = Timer(const Duration(milliseconds: 700), _save);
  }

  void _save() {
    _saving?.cancel();
    if (!_loaded) return;
    final text = _text.text;
    if (text == _saved) return;
    _saved = text;
    _notes
        .write(widget.titleKey, text)
        .then(
          (_) {
            if (mounted && _error != null) setState(() => _error = null);
          },
          onError: (Object error) {
            debugPrint('The note was not kept: $error');
            _saved = '';
            if (mounted) setState(() => _error = error);
          },
        );
  }

  void _edit(TextEditingValue Function(TextEditingValue value) change) {
    _text.value = change(_text.value);
    _focus.requestFocus();
  }

  Future<void> _delete() async {
    if (!await confirm(
      context,
      title: 'Delete this note?',
      message: 'What you wrote about this title is gone then.',
      action: 'Delete',
      icon: Icons.delete_rounded,
      danger: true,
    )) {
      return;
    }
    _text.clear();
    _save();
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    return Scaffold(
      body: PageColumn(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            PageHeader(
              title: 'Notes',
              back: true,
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                spacing: 10,
                children: [
                  PillSwitch(
                    options: const {false: 'Write', true: 'Read'},
                    optionWidth: 62,
                    value: _preview,
                    onChanged: (on) => setState(() => _preview = on),
                  ),
                  FloatingIconButton(
                    icon: Icons.delete_outline_rounded,
                    label: 'Delete this note',
                    onTap: _delete,
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(gutter, 0, gutter, 8),
              child: Text(
                _error == null
                    ? [
                        if (widget.name.isNotEmpty) widget.name,
                        'only on this device',
                      ].join(', ')
                    : 'This could not be kept. ${errorMessage(_error!)}',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: _error == null ? muted : theme.colorScheme.error,
                ),
              ),
            ),
            Expanded(
              child: !_loaded
                  ? const SizedBox()
                  : _preview
                  ? _read()
                  : _write(theme),
            ),
            if (_loaded && !_preview) _toolbar(),
          ],
        ),
      ),
    );
  }

  Widget _read() => _text.text.trim().isEmpty
      ? const MessageView(
          icon: Icons.sticky_note_2_rounded,
          title: 'Nothing written yet',
        )
      : SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(
            gutter,
            8,
            gutter,
            BottomClearance.of(context),
          ),
          child: NoteText(
            _text.text,
            onChanged: (text) => setState(() => _text.text = text),
          ),
        );

  Widget _write(ThemeData theme) => TextField(
    controller: _text,
    undoController: _undo,
    focusNode: _focus,
    autofocus: _saved.isEmpty,
    expands: true,
    maxLines: null,
    textAlignVertical: TextAlignVertical.top,
    textCapitalization: TextCapitalization.sentences,
    inputFormatters: [ListContinuer()],
    style: theme.textTheme.bodyLarge?.copyWith(height: 1.5),
    decoration: const InputDecoration(
      hintText:
          'What you think of it, where you stopped, who is who…\n\n'
          '# Heading\n**bold** and *italic*\n- a list\n- [ ] something to do',
      hintMaxLines: 8,
      filled: false,
      border: InputBorder.none,
      enabledBorder: InputBorder.none,
      focusedBorder: InputBorder.none,
      contentPadding: EdgeInsets.fromLTRB(gutter, 4, gutter, 16),
    ),
  );

  static final _tools =
      <(IconData, String, TextEditingValue Function(TextEditingValue))>[
        (Icons.title_rounded, 'Heading', (v) => markLines(v, '## ')),
        (Icons.format_bold_rounded, 'Bold', (v) => wrapSelection(v, '**')),
        (Icons.format_italic_rounded, 'Italic', (v) => wrapSelection(v, '*')),
        (Icons.checklist_rounded, 'To do', (v) => markLines(v, '- [ ] ')),
        (Icons.format_list_bulleted_rounded, 'List', (v) => markLines(v, '- ')),
        (
          Icons.format_list_numbered_rounded,
          'Numbered list',
          (v) => markLines(v, '1. '),
        ),
        (Icons.format_quote_rounded, 'Quote', (v) => markLines(v, '> ')),
        (Icons.link_rounded, 'Link', insertLink),
        (
          Icons.strikethrough_s_rounded,
          'Struck out',
          (v) => wrapSelection(v, '~~'),
        ),
        (Icons.code_rounded, 'Code', (v) => wrapSelection(v, '`')),
      ];

  Widget _toolbar() => SafeArea(
    minimum: const EdgeInsets.fromLTRB(14, 4, 14, 14),
    child: FloatingPanel(
      radius: 26,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 8),
        child: Row(
          children: [
            ValueListenableBuilder(
              valueListenable: _undo,
              builder: (context, state, _) => IconButton(
                tooltip: 'Undo',
                icon: const Icon(Icons.undo_rounded),
                onPressed: state.canUndo ? _undo.undo : null,
              ),
            ),
            for (final (icon, name, change) in _tools)
              IconButton(
                tooltip: name,
                icon: Icon(icon),
                onPressed: () => _edit(change),
              ),
          ],
        ),
      ),
    ),
  );
}
