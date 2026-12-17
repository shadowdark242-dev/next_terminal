import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class CustomTextEdit extends StatefulWidget {
  CustomTextEdit({
    super.key,
    required this.child,
    required this.onInsert,
    required this.onDelete,
    required this.onComposing,
    required this.onAction,
    required this.onKeyEvent,
    required this.focusNode,
    this.autofocus = false,
    this.readOnly = false,
    // this.initEditingState = TextEditingValue.empty,
    this.inputType = TextInputType.text,
    this.inputAction = TextInputAction.newline,
    this.keyboardAppearance = Brightness.light,
    this.deleteDetection = false,
  });

  final Widget child;

  final void Function(String) onInsert;

  final void Function() onDelete;

  final void Function(String?) onComposing;

  final void Function(TextInputAction) onAction;

  final KeyEventResult Function(FocusNode, KeyEvent) onKeyEvent;

  final FocusNode focusNode;

  final bool autofocus;

  final bool readOnly;

  final TextInputType inputType;

  final TextInputAction inputAction;

  final Brightness keyboardAppearance;

  final bool deleteDetection;

  @override
  CustomTextEditState createState() => CustomTextEditState();
}

class CustomTextEditState extends State<CustomTextEdit>
    with TextInputClient, DeltaTextInputClient {
  /// next_terminal: receives input-connection diagnostics (attach, close,
  /// fallback typing) so the app can show them in its log.
  static void Function(String message)? debugLog;

  /// The most recent key and text-input events, newest last. Shown in the
  /// app's log to find out what the platform really delivers.
  static final List<String> recentEvents = [];

  static void _note(String event) {
    final now = DateTime.now();
    String two(int v) => v.toString().padLeft(2, '0');
    final stamp =
        '${two(now.minute)}:${two(now.second)}.${now.millisecond.toString().padLeft(3, '0')}';
    recentEvents.add('$stamp $event');
    if (recentEvents.length > 80) recentEvents.removeAt(0);
  }

  static String _range(TextRange r) => '${r.start}-${r.end}';

  static String _show(String? text) {
    if (text == null) return 'null';
    final out = StringBuffer("'");
    for (final unit in text.codeUnits) {
      if (unit < 0x20) {
        out.write('\\x${unit.toRadixString(16).padLeft(2, '0')}');
      } else if (unit == 0x20) {
        out.write('<space>');
      } else {
        out.writeCharCode(unit);
      }
    }
    return (out..write("'")).toString();
  }

  TextInputConnection? _connection;

  @override
  void initState() {
    widget.focusNode.addListener(_onFocusChange);
    super.initState();
  }

  @override
  void didUpdateWidget(CustomTextEdit oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (widget.focusNode != oldWidget.focusNode) {
      oldWidget.focusNode.removeListener(_onFocusChange);
      widget.focusNode.addListener(_onFocusChange);
    }

    if (!_shouldCreateInputConnection) {
      _closeInputConnectionIfNeeded();
    } else {
      if (oldWidget.readOnly && widget.focusNode.hasFocus) {
        _openInputConnection();
      }
    }
  }

  @override
  void dispose() {
    widget.focusNode.removeListener(_onFocusChange);
    _closeInputConnectionIfNeeded();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Focus(
      focusNode: widget.focusNode,
      autofocus: widget.autofocus,
      onKeyEvent: _onKeyEvent,
      child: widget.child,
    );
  }

  bool get hasInputConnection => _connection != null && _connection!.attached;

  void requestKeyboard() {
    if (widget.focusNode.hasFocus) {
      _openInputConnection();
    } else {
      widget.focusNode.requestFocus();
    }
  }

  void closeKeyboard() {
    if (hasInputConnection) {
      _connection?.close();
    }
  }

  void setEditingState(TextEditingValue value) {
    _currentEditingState = value;
    _connection?.setEditingState(value);
  }

  void setEditableRect(Rect rect, Rect caretRect) {
    if (!hasInputConnection) {
      return;
    }

    _connection?.setEditableSizeAndTransform(
      rect.size,
      Matrix4.translationValues(0, 0, 0),
    );

    _connection?.setCaretRect(caretRect);
  }

  void _onFocusChange() {
    _openOrCloseInputConnectionIfNeeded();
  }

  KeyEventResult _onKeyEvent(FocusNode focusNode, KeyEvent event) {
    if (event is! KeyUpEvent) {
      _note(
        'key ${event is KeyRepeatEvent ? 'repeat' : 'down'} '
        '${event.logicalKey.keyLabel.isEmpty ? event.logicalKey.debugName : event.logicalKey.keyLabel} '
        'char=${_show(event.character)} '
        'composing=${_range(_currentEditingState.composing)} '
        'connection=${hasInputConnection ? 'yes' : 'NO'}',
      );
    }
    // next_terminal patch: if the platform dropped the text input connection
    // (this can happen on desktop after the window or an overlay took focus)
    // typed characters would silently vanish. Reconnect, and type the
    // character ourselves for this key press.
    if (!_shouldCreateInputConnection) {
      return widget.onKeyEvent(focusNode, event);
    }
    if (!hasInputConnection && widget.focusNode.hasFocus) {
      debugLog?.call('input connection missing on key press; reconnecting');
      _currentEditingState = _initEditingState.copyWith();
      widget.onComposing(null);
      final character = event is KeyUpEvent ? null : event.character;
      if (character != null &&
          character.isNotEmpty &&
          character.codeUnitAt(0) >= 0x20 &&
          character.codeUnitAt(0) != 0x7f &&
          !HardwareKeyboard.instance.isMetaPressed &&
          !(HardwareKeyboard.instance.isControlPressed &&
              !HardwareKeyboard.instance.isAltPressed)) {
        _openInputConnection();
        widget.onInsert(character);
        return KeyEventResult.handled;
      }
      _openInputConnection();
    }

    if (!_currentEditingState.composing.isCollapsed) {
      // An IME composition swallows keys such as Enter and the arrows while
      // it is active. If the platform never ended it (focus change, window
      // switch) every key would be dead, so a composition that has not moved
      // for a while is treated as stale and dropped.
      final idle = DateTime.now().difference(_lastEditingUpdate);
      if (idle > const Duration(milliseconds: 1500)) {
        debugLog?.call(
          'dropped a stale IME composition (idle ${idle.inMilliseconds} ms); '
          'keys were being swallowed',
        );
        _currentEditingState = _initEditingState.copyWith();
        _connection?.setEditingState(_initEditingState);
        widget.onComposing(null);
      } else {
        return KeyEventResult.skipRemainingHandlers;
      }
    }

    return widget.onKeyEvent(focusNode, event);
  }

  DateTime _lastEditingUpdate = DateTime.now();

  void _openOrCloseInputConnectionIfNeeded() {
    if (widget.focusNode.hasFocus && widget.focusNode.consumeKeyboardToken()) {
      _openInputConnection();
    } else if (!widget.focusNode.hasFocus) {
      _closeInputConnectionIfNeeded();
    }
  }

  bool get _shouldCreateInputConnection => kIsWeb || !widget.readOnly;

  void _openInputConnection() {
    if (!_shouldCreateInputConnection) {
      return;
    }

    if (hasInputConnection) {
      _connection!.show();
    } else {
      final config = TextInputConfiguration(
        inputType: widget.inputType,
        inputAction: widget.inputAction,
        keyboardAppearance: widget.keyboardAppearance,
        autocorrect: false,
        enableSuggestions: false,
        enableIMEPersonalizedLearning: false,
        // next_terminal patch: the Windows engine refuses to register a text
        // input client without the view it belongs to ("Could not set client,
        // view ID is null"), which left the terminal without any text input.
        viewId: View.maybeOf(context)?.viewId,
        // next_terminal patch: receive individual edits instead of whole
        // editing states. See [updateEditingValueWithDeltas].
        enableDeltaModel: true,
      );

      _connection = TextInput.attach(this, config);
      debugLog?.call('input connection attached');

      _connection!.show();

      // setEditableRect(Rect.zero, Rect.zero);

      _connection!.setEditingState(_initEditingState);
    }
  }

  void _closeInputConnectionIfNeeded() {
    if (_connection != null && _connection!.attached) {
      _connection!.close();
      _connection = null;
    }
  }

  TextEditingValue get _initEditingState => widget.deleteDetection
      ? const TextEditingValue(
          text: '  ',
          selection: TextSelection.collapsed(offset: 2),
        )
      : const TextEditingValue(
          text: '',
          selection: TextSelection.collapsed(offset: 0),
        );

  late var _currentEditingState = _initEditingState.copyWith();

  @override
  TextEditingValue? get currentTextEditingValue {
    return _currentEditingState;
  }

  @override
  AutofillScope? get currentAutofillScope {
    return null;
  }

  @override
  void updateEditingValue(TextEditingValue value) {
    // Not used: the delta model is enabled, so the engine calls
    // [updateEditingValueWithDeltas] instead.
  }

  // next_terminal patch -------------------------------------------------------
  //
  // Upstream compared every new editing state with the *initial* state and
  // then reset the platform's state after each keystroke. When keys arrive
  // faster than that reset round-trips to the platform, the next state still
  // contains the previous character, which was then sent to the terminal
  // twice ("hello" -> "hhello", "nopnop"). Deltas describe exactly what
  // changed, so they cannot double-count input.
  @override
  void updateEditingValueWithDeltas(List<TextEditingDelta> textEditingDeltas) {
    _lastEditingUpdate = DateTime.now();
    for (final delta in textEditingDeltas) {
      _note(
        'text ${delta.runtimeType.toString().replaceFirst('TextEditingDelta', '')} '
        'old=${_show(delta.oldText)} new=${_show(delta.apply(TextEditingValue(text: delta.oldText)).text)} '
        'composing=${_range(delta.composing)}',
      );
      final base = delta.oldText == _currentEditingState.text
          ? _currentEditingState
          : TextEditingValue(
              text: delta.oldText,
              selection: TextSelection.collapsed(offset: delta.oldText.length),
            );

      TextEditingValue next;
      try {
        next = delta.apply(base);
      } catch (_) {
        next = TextEditingValue(
          text: delta.oldText,
          selection: delta.selection,
          composing: delta.composing,
        );
      }

      final wasComposing =
          base.composing.isValid && !base.composing.isCollapsed;
      final isComposing = next.composing.isValid && !next.composing.isCollapsed;

      _currentEditingState = next;

      if (isComposing) {
        widget.onComposing(next.composing.textInside(next.text));
        continue;
      }

      widget.onComposing(null);

      if (wasComposing) {
        // A composition (IME) finished: send the text that replaced it.
        final start = base.composing.start;
        final tail = base.text.length - base.composing.end;
        final end = next.text.length - tail;
        if (start >= 0 && end >= start && end <= next.text.length) {
          final committed = next.text.substring(start, end);
          if (committed.isNotEmpty) widget.onInsert(committed);
        }
        continue;
      }

      if (delta is TextEditingDeltaInsertion) {
        if (delta.textInserted.isNotEmpty) widget.onInsert(delta.textInserted);
      } else if (delta is TextEditingDeltaDeletion) {
        final count = delta.deletedRange.end - delta.deletedRange.start;
        for (var i = 0; i < count; i++) {
          widget.onDelete();
        }
      } else if (delta is TextEditingDeltaReplacement) {
        final count = delta.replacedRange.end - delta.replacedRange.start;
        for (var i = 0; i < count; i++) {
          widget.onDelete();
        }
        if (delta.replacementText.isNotEmpty) {
          widget.onInsert(delta.replacementText);
        }
      }
    }

    // Keep the platform's buffer short. Correctness no longer depends on when
    // this reset reaches the platform.
    final composing = _currentEditingState.composing;
    if ((!composing.isValid || composing.isCollapsed) &&
        _currentEditingState.text != _initEditingState.text) {
      _currentEditingState = _initEditingState;
      _connection?.setEditingState(_initEditingState);
    }
  }
  // end of next_terminal patch ------------------------------------------------

  @override
  void performAction(TextInputAction action) {
    // print('performAction $action');
    widget.onAction(action);
  }

  @override
  void updateFloatingCursor(RawFloatingCursorPoint point) {
    // print('updateFloatingCursor $point');
  }

  @override
  void showAutocorrectionPromptRect(int start, int end) {
    // print('showAutocorrectionPromptRect');
  }

  @override
  void connectionClosed() {
    debugLog?.call('input connection closed by the platform');
    _connection = null;
    _currentEditingState = _initEditingState.copyWith();
    widget.onComposing(null);
    // Reconnect when the terminal still has the focus; otherwise typing
    // would stop working until the next click.
    if (mounted && widget.focusNode.hasFocus) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && widget.focusNode.hasFocus && !hasInputConnection) {
          _openInputConnection();
        }
      });
    }
  }

  @override
  void performPrivateCommand(String action, Map<String, dynamic> data) {
    // print('performPrivateCommand $action');
  }

  @override
  void insertTextPlaceholder(Size size) {
    // print('insertTextPlaceholder');
  }

  @override
  void removeTextPlaceholder() {
    // print('removeTextPlaceholder');
  }

  @override
  void showToolbar() {
    // print('showToolbar');
  }
}
