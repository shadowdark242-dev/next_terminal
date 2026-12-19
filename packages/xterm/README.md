# xterm (vendored)

Vendored copy of [`xterm` 4.0.0](https://pub.dev/packages/xterm)
(MIT, see `LICENSE`) with a fix needed by Next Terminal:

- **Text input uses the delta model.** Upstream diffed each editing state
  against an initial state and reset the platform after every keystroke. When
  typing fast the reset raced with the next key, so characters were sent twice
  (`hello` → `hhello`). `CustomTextEdit` now implements `DeltaTextInputClient`
  and forwards exactly the inserted/deleted text
  (see `lib/src/ui/custom_text_edit.dart`, "next_terminal patch").
