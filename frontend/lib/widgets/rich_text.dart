import 'package:flutter_quill/flutter_quill.dart';
import 'package:google_fonts/google_fonts.dart';

import '../theme/app_theme.dart';
import '../ui.dart';

/// Fonts offered in the editor's font menu: label -> Google Fonts family.
/// "Clear" is flutter_quill's sentinel for "remove the font".
const editorFonts = <String, String>{
  'Inter': 'Inter',
  'Merriweather': 'Merriweather',
  'Lora': 'Lora',
  'Playfair Display': 'Playfair Display',
  'Nunito': 'Nunito',
  'Caveat (handwriting)': 'Caveat',
  'Roboto Mono': 'Roboto Mono',
  'Default': 'Clear',
};

/// Font sizes offered in the editor. "0" is flutter_quill's "reset" value.
const editorFontSizes = <String, String>{
  '10': '10',
  '12': '12',
  '14': '14',
  '16': '16',
  '18': '18',
  '20': '20',
  '24': '24',
  '28': '28',
  '32': '32',
  '40': '40',
  'Default': '0',
};

/// Renders the `font` attribute with Google Fonts (loaded on demand).
TextStyle editorStyleBuilder(Attribute attribute) {
  if (attribute.key == Attribute.font.key && attribute.value is String) {
    try {
      return GoogleFonts.getFont(attribute.value as String);
    } catch (_) {
      return TextStyle(fontFamily: attribute.value as String);
    }
  }
  return const TextStyle();
}

/// Theme-aware overrides: flutter_quill's defaults assume a light background
/// (light-grey code blocks with dark-blue text), which is unreadable on glass.
DefaultStyles editorStyles(BuildContext context) {
  final a = context.aurora;
  final base = Theme.of(context).textTheme.bodyLarge!.copyWith(color: a.textPrimary, fontSize: 16, height: 1.65);
  final mono = GoogleFonts.robotoMono(fontSize: 13.5, color: a.isDark ? const Color(0xFFE9D5FF) : const Color(0xFF6D28D9));
  const h = HorizontalSpacing(0, 0);
  final codeBg = a.isDark ? Colors.black.withValues(alpha: 0.35) : const Color(0xFFF1EEFF);

  DefaultTextBlockStyle heading(double size, double top) => DefaultTextBlockStyle(
        GoogleFonts.plusJakartaSans(fontSize: size, fontWeight: FontWeight.w700, color: a.textPrimary, height: 1.3),
        h,
        VerticalSpacing(top, 6),
        VerticalSpacing.zero,
        null,
      );

  return DefaultStyles(
    paragraph: DefaultTextBlockStyle(base, h, const VerticalSpacing(2, 2), VerticalSpacing.zero, null),
    h1: heading(30, 18),
    h2: heading(24, 14),
    h3: heading(20, 12),
    placeHolder: DefaultTextBlockStyle(base.copyWith(color: a.textMuted), h, VerticalSpacing.zero, VerticalSpacing.zero, null),
    inlineCode: InlineCodeStyle(style: mono, backgroundColor: codeBg, radius: const Radius.circular(6)),
    code: DefaultTextBlockStyle(
      mono.copyWith(height: 1.5),
      h,
      const VerticalSpacing(8, 8),
      VerticalSpacing.zero,
      BoxDecoration(
        color: codeBg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: a.glassBorder),
      ),
    ),
    quote: DefaultTextBlockStyle(
      base.copyWith(color: a.textSecondary, fontStyle: FontStyle.italic),
      h,
      const VerticalSpacing(8, 8),
      const VerticalSpacing(4, 4),
      BoxDecoration(border: Border(left: BorderSide(width: 4, color: a.accent))),
    ),
    link: TextStyle(color: a.accent2, decoration: TextDecoration.underline, decorationColor: a.accent2),
  );
}

/// Build a Quill document from a stored note (rich Delta or legacy plain text).
Document documentFrom(List<dynamic>? delta, String plainText) {
  if (delta != null && delta.isNotEmpty) {
    try {
      return Document.fromJson(delta);
    } catch (_) {
      // Fall through to plain text if the stored delta is malformed.
    }
  }
  final doc = Document();
  if (plainText.isNotEmpty) doc.insert(0, plainText);
  return doc;
}

/// Read-only rendering of a note's rich content.
class RichNoteView extends StatefulWidget {
  const RichNoteView({super.key, required this.delta, required this.plainText});

  final List<dynamic>? delta;
  final String plainText;

  @override
  State<RichNoteView> createState() => _RichNoteViewState();
}

class _RichNoteViewState extends State<RichNoteView> {
  late QuillController _controller = _build();
  final _focus = FocusNode(canRequestFocus: false);
  final _scroll = ScrollController();

  QuillController _build() => QuillController(
        document: documentFrom(widget.delta, widget.plainText),
        selection: const TextSelection.collapsed(offset: 0),
        readOnly: true,
      );

  @override
  void didUpdateWidget(RichNoteView old) {
    super.didUpdateWidget(old);
    if (old.delta != widget.delta || old.plainText != widget.plainText) {
      _controller.dispose();
      _controller = _build();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    _focus.dispose();
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return QuillEditor(
      controller: _controller,
      focusNode: _focus,
      scrollController: _scroll,
      config: QuillEditorConfig(
        scrollable: false,
        showCursor: false,
        enableInteractiveSelection: true,
        customStyles: editorStyles(context),
        customStyleBuilder: editorStyleBuilder,
      ),
    );
  }
}
