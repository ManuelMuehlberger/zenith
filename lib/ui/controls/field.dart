part of '../controls.dart';

/// filled: in a white card or sheet. search: the white pill above a list.
/// name: a large name on a line. title: the answer to a question, on the page.
enum ZFieldKind { filled, search, name, title }

/// What is typed, for the keyboard. Only words are corrected.
// policy: allow-public-api one of the choices of [ZTextField].
enum ZFieldInput {
  words,
  address,

  /// A name or a key that is no word.
  code,

  /// Shown as dots.
  secret;

  TextInputType? get _keyboard => switch (this) {
    words => null,
    address => TextInputType.url,
    code || secret => TextInputType.visiblePassword,
  };
}

/// [label] is read out. [hint] stands in the empty field, else the label.
class ZTextField extends StatefulWidget {
  const ZTextField({
    required this.label,
    required this.controller,
    this.kind = ZFieldKind.filled,
    this.hint,
    this.maxLines = 1,
    this.maxLength,
    this.leading,
    this.onChanged,
    this.bold = false,
    this.input = ZFieldInput.words,
    super.key,
  });
  final String label;
  final TextEditingController controller;
  final ZFieldInput input;
  final ZFieldKind kind;
  final String? hint;
  final int maxLines;
  final int? maxLength;
  final Widget? leading;
  final ValueChanged<String>? onChanged;

  /// A filled or search field in the text of a row title instead of the body.
  final bool bold;

  @override
  State<ZTextField> createState() => _ZTextFieldState();
}

class _ZTextFieldState extends State<ZTextField> {
  var _focused = false;

  bool get _isWords => widget.input == ZFieldInput.words;

  TextStyle get _style => switch (widget.kind) {
    ZFieldKind.filled ||
    ZFieldKind.search => widget.bold ? ZText.name : ZText.body,
    ZFieldKind.name => ZText.heading,
    ZFieldKind.title => ZText.title,
  };

  /// The height of one line of the field in the design.
  double get _height => switch (widget.kind) {
    ZFieldKind.filled => ZSize.button,
    ZFieldKind.search || ZFieldKind.name => 52,
    ZFieldKind.title => 60,
  };

  double get _corner => switch (widget.kind) {
    ZFieldKind.filled => ZSize.fieldCorner,
    ZFieldKind.search => 26,
    ZFieldKind.name || ZFieldKind.title => 0,
  };

  EdgeInsets get _padding {
    if (widget.maxLines > 1) {
      return const EdgeInsets.symmetric(horizontal: 14, vertical: 12);
    }
    final line = _style.fontSize! * _style.height!;
    return EdgeInsets.symmetric(
      horizontal: _corner == 0 ? 0 : 16,
      vertical: (_height - line) / 2,
    );
  }

  InputBorder _border(ZColors z) => switch (widget.kind) {
    ZFieldKind.filled || ZFieldKind.search => OutlineInputBorder(
      borderSide: BorderSide.none,
      // Else the text sits 4 further in than the padding says.
      gapPadding: 0,
      borderRadius: BorderRadius.circular(_corner),
    ),
    ZFieldKind.name => UnderlineInputBorder(
      borderSide: BorderSide(color: z.dashed),
      borderRadius: BorderRadius.zero,
    ),
    ZFieldKind.title => UnderlineInputBorder(
      borderSide: BorderSide(color: z.ink, width: 3),
      borderRadius: BorderRadius.zero,
    ),
  };

  InputDecoration _decoration(ZColors z) {
    final border = _border(z);
    return InputDecoration(
      hint: ExcludeSemantics(
        child: Text(
          widget.hint ?? widget.label,
          maxLines: widget.maxLines,
          overflow: TextOverflow.ellipsis,
          style: _style.copyWith(color: z.inkSoft),
        ),
      ),
      prefixIcon: widget.leading == null
          ? null
          : Padding(
              // The decoration adds 4 of its own before the text.
              padding: const EdgeInsets.only(left: 16, right: 6),
              child: widget.leading,
            ),
      prefixIconConstraints: const BoxConstraints(),
      counterText: '',
      isDense: true,
      visualDensity: VisualDensity.standard,
      contentPadding: _padding,
      filled: _corner != 0,
      fillColor: widget.kind == ZFieldKind.search ? z.card : z.fill,
      border: border,
      enabledBorder: border,
      focusedBorder: border,
    );
  }

  /// Room kept in view around the caret. Below it, that of the other lines, so
  /// that the keyboard covers no part of a field of several.
  EdgeInsets _roomAround(BuildContext context) {
    const around = EdgeInsets.all(20);
    if (widget.maxLines == 1) return around;
    final line =
        MediaQuery.textScalerOf(context).scale(_style.fontSize!) *
        _style.height!;
    final below = (widget.maxLines - 1) * line + _padding.bottom;
    return around + EdgeInsets.only(bottom: below);
  }

  /// The ring is for keyboard and switch. A finger sees the cursor.
  void _onFocus(bool focused) => setState(() {
    _focused =
        focused &&
        FocusManager.instance.highlightMode == FocusHighlightMode.traditional;
  });

  @override
  Widget build(BuildContext context) {
    final z = context.z;
    Widget field = MergeSemantics(
      child: Semantics(
        label: widget.label,
        child: TextField(
          controller: widget.controller,
          minLines: widget.maxLines,
          maxLines: widget.maxLines,
          maxLength: widget.maxLength,
          onChanged: widget.onChanged,
          keyboardType: widget.input._keyboard,
          obscureText: widget.input == ZFieldInput.secret,
          autocorrect: _isWords,
          enableSuggestions: _isWords,
          smartDashesType: _isWords ? null : SmartDashesType.disabled,
          smartQuotesType: _isWords ? null : SmartQuotesType.disabled,
          scrollPadding: _roomAround(context),
          style: _style.copyWith(color: z.ink),
          decoration: _decoration(z),
        ),
      ),
    );
    // A large title grows less (TY6).
    if (widget.kind == ZFieldKind.title) {
      field = MediaQuery.withClampedTextScaling(
        maxScaleFactor: 1.3,
        child: field,
      );
    }
    return Focus(
      canRequestFocus: false,
      skipTraversal: true,
      onFocusChange: _onFocus,
      child: CustomPaint(
        foregroundPainter: _focused ? ZFocusRing(z.ink, _corner) : null,
        child: field,
      ),
    );
  }
}
