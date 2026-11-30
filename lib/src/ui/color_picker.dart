import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'app_theme.dart';

/// Ready-made palettes for command icons.
const iconPalettes = <String, List<Color>>{
  'Default': [
    Color(0xFF4C8DFF),
    Color(0xFF8CC265),
    Color(0xFFD18F52),
    Color(0xFFE05561),
    Color(0xFFC162DE),
    Color(0xFF42B3C2),
    Color(0xFFE5C07B),
    Color(0xFF8B93A1),
  ],
  'Pastel': [
    Color(0xFFA5C8FF),
    Color(0xFFB9E4A7),
    Color(0xFFFFD3A5),
    Color(0xFFFFADAD),
    Color(0xFFD7B8F3),
    Color(0xFFA8E6E2),
    Color(0xFFFFF1A8),
    Color(0xFFD9D9E3),
  ],
  'Neon': [
    Color(0xFF00E5FF),
    Color(0xFF39FF14),
    Color(0xFFFF9100),
    Color(0xFFFF1744),
    Color(0xFFD500F9),
    Color(0xFF00E676),
    Color(0xFFFFEA00),
    Color(0xFFF50057),
  ],
  'Earth': [
    Color(0xFF6B8E23),
    Color(0xFFA0522D),
    Color(0xFFCD853F),
    Color(0xFF8FBC8F),
    Color(0xFFB8860B),
    Color(0xFF708090),
    Color(0xFFBC8F8F),
    Color(0xFF556B2F),
  ],
};

/// Palette swatches plus a "custom" choice with hue/saturation/brightness
/// sliders and a hex field. `null` means "default accent color".
class IconColorPicker extends StatefulWidget {
  const IconColorPicker({
    super.key,
    required this.value,
    required this.onChanged,
  });

  final Color? value;
  final ValueChanged<Color?> onChanged;

  @override
  State<IconColorPicker> createState() => _IconColorPickerState();
}

class _IconColorPickerState extends State<IconColorPicker> {
  late String _palette = _paletteOf(widget.value) ?? iconPalettes.keys.first;
  late bool _custom = widget.value != null && _paletteOf(widget.value) == null;
  late HSVColor _hsv = HSVColor.fromColor(widget.value ?? AppColors.accent);
  late final TextEditingController _hex = TextEditingController(
    text: _toHex(widget.value ?? AppColors.accent),
  );

  static String? _paletteOf(Color? color) {
    if (color == null) return null;
    for (final entry in iconPalettes.entries) {
      if (entry.value.any((c) => c.toARGB32() == color.toARGB32())) {
        return entry.key;
      }
    }
    return null;
  }

  static String _toHex(Color color) => color
      .toARGB32()
      .toRadixString(16)
      .padLeft(8, '0')
      .substring(2)
      .toUpperCase();

  @override
  void dispose() {
    _hex.dispose();
    super.dispose();
  }

  void _setCustom(HSVColor hsv) {
    setState(() => _hsv = hsv);
    final color = hsv.toColor();
    _hex.text = _toHex(color);
    widget.onChanged(color);
  }

  void _onHex(String text) {
    final clean = text.replaceAll('#', '').trim();
    if (clean.length != 6) return;
    final value = int.tryParse(clean, radix: 16);
    if (value == null) return;
    final color = Color(0xFF000000 | value);
    setState(() => _hsv = HSVColor.fromColor(color));
    widget.onChanged(color);
  }

  Widget _swatch(Color? color, {required bool selected, VoidCallback? onTap}) {
    return InkResponse(
      onTap: onTap,
      radius: 22,
      child: Container(
        width: 32,
        height: 32,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: color ?? AppColors.surfaceHover,
          border: Border.all(
            color: selected ? AppColors.text : Colors.transparent,
            width: 2.5,
          ),
        ),
        child: color == null
            ? const Icon(Icons.block, size: 16, color: AppColors.textMuted)
            : null,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final current = widget.value;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Text('Icon color'),
            const Spacer(),
            Icon(Icons.terminal, color: current ?? AppColors.accent, size: 22),
          ],
        ),
        const SizedBox(height: 8),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (final name in [...iconPalettes.keys, 'Custom'])
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: ChoiceChip(
                    label: Text(name),
                    visualDensity: VisualDensity.compact,
                    selected: name == 'Custom'
                        ? _custom
                        : (!_custom && _palette == name),
                    onSelected: (_) => setState(() {
                      if (name == 'Custom') {
                        _custom = true;
                        _setCustom(_hsv);
                      } else {
                        _custom = false;
                        _palette = name;
                      }
                    }),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        if (!_custom)
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _swatch(
                null,
                selected: current == null,
                onTap: () => widget.onChanged(null),
              ),
              for (final color in iconPalettes[_palette]!)
                _swatch(
                  color,
                  selected: current?.toARGB32() == color.toARGB32(),
                  onTap: () => widget.onChanged(color),
                ),
            ],
          )
        else ...[
          _slider(
            'Hue',
            _hsv.hue,
            360,
            (v) => _setCustom(_hsv.withHue(v)),
            gradient: [
              for (var h = 0; h <= 360; h += 60)
                HSVColor.fromAHSV(1, h.toDouble(), 1, 1).toColor(),
            ],
          ),
          _slider(
            'Saturation',
            _hsv.saturation,
            1,
            (v) => _setCustom(_hsv.withSaturation(v)),
            gradient: [
              _hsv.withSaturation(0).toColor(),
              _hsv.withSaturation(1).toColor(),
            ],
          ),
          _slider(
            'Brightness',
            _hsv.value,
            1,
            (v) => _setCustom(_hsv.withValue(v)),
            gradient: [Colors.black, _hsv.withValue(1).toColor()],
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              _swatch(_hsv.toColor(), selected: true),
              const SizedBox(width: 12),
              SizedBox(
                width: 130,
                child: TextField(
                  controller: _hex,
                  maxLength: 7,
                  inputFormatters: [
                    FilteringTextInputFormatter.allow(RegExp('[#0-9a-fA-F]')),
                  ],
                  decoration: const InputDecoration(
                    prefixText: '#',
                    counterText: '',
                    labelText: 'Hex',
                  ),
                  style: const TextStyle(fontFamily: 'monospace'),
                  onChanged: _onHex,
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }

  Widget _slider(
    String label,
    double value,
    double max,
    ValueChanged<double> onChanged, {
    required List<Color> gradient,
  }) {
    return Row(
      children: [
        SizedBox(
          width: 78,
          child: Text(
            label,
            style: const TextStyle(fontSize: 12, color: AppColors.textMuted),
          ),
        ),
        Expanded(
          child: Stack(
            alignment: Alignment.center,
            children: [
              // The gradient fills the slider's full width behind it.
              Positioned.fill(
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    child: SizedBox(
                      height: 6,
                      width: double.infinity,
                      child: CustomPaint(painter: _GradientTrack(gradient)),
                    ),
                  ),
                ),
              ),
              SliderTheme(
                data: SliderTheme.of(context).copyWith(
                  trackHeight: 0,
                  activeTrackColor: Colors.transparent,
                  inactiveTrackColor: Colors.transparent,
                  thumbColor: AppColors.text,
                  secondaryActiveTrackColor: Colors.transparent,
                  overlayColor: Colors.white12,
                ),
                child: Slider(
                  value: value.clamp(0, max),
                  max: max,
                  onChanged: onChanged,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _GradientTrack extends CustomPainter {
  _GradientTrack(this.colors);

  final List<Color> colors;

  @override
  void paint(Canvas canvas, Size size) {
    // Drawn as thin segments instead of a gradient shader: some GPU
    // backends render multi-stop gradients incorrectly.
    final radius = Radius.circular(size.height / 2);
    canvas.save();
    canvas.clipRRect(RRect.fromRectAndRadius(Offset.zero & size, radius));
    const segments = 96;
    final width = size.width / segments;
    final paint = Paint();
    for (var i = 0; i < segments; i++) {
      final t = i / (segments - 1) * (colors.length - 1);
      final index = t.floor().clamp(0, colors.length - 2);
      paint.color = Color.lerp(colors[index], colors[index + 1], t - index)!;
      canvas.drawRect(
        Rect.fromLTWH(i * width, 0, width + 0.5, size.height),
        paint,
      );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_GradientTrack old) => old.colors != colors;
}
