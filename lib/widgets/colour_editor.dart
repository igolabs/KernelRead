import 'package:material_ui/material_ui.dart';

import '../models/reading_theme.dart';

/// Swatches, three sliders and a hex field.
class ColourEditor extends StatefulWidget {
  const ColourEditor({required this.label, required this.colour, required this.swatches, required this.onChanged, super.key});

  final String label;
  final Color colour;
  final List<Color> swatches;
  final ValueChanged<Color> onChanged;

  @override
  State<ColourEditor> createState() => _ColourEditorState();
}

class _ColourEditorState extends State<ColourEditor> {
  late HSVColor _hsv = HSVColor.fromColor(widget.colour);
  late final _field = TextEditingController(text: hex(widget.colour));

  @override
  void didUpdateWidget(ColourEditor old) {
    super.didUpdateWidget(old);
    // Keep the hue while dragging through grey or black, where it has no effect.
    if (hex(_hsv.toColor()) != hex(widget.colour)) _hsv = HSVColor.fromColor(widget.colour);
    if (parseHex(_field.text) != widget.colour) _field.text = hex(widget.colour);
  }

  @override
  void dispose() {
    _field.dispose();
    super.dispose();
  }

  void _set(HSVColor hsv) {
    _hsv = hsv;
    widget.onChanged(hsv.toColor());
  }

  Widget _slider(String name, double value, double max, HSVColor Function(double) make) => Row(
    children: [
      SizedBox(width: 84, child: Text(name)),
      Expanded(
        child: Slider(
          value: value.clamp(0, max), max: max,
          semanticFormatterCallback: (v) => '${widget.label} $name ${(v / max * 100).round()} percent',
          onChanged: (v) => _set(make(v)),
        ),
      ),
    ],
  );

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(child: Text(widget.label, style: Theme.of(context).textTheme.titleSmall)),
            SizedBox(
              width: 104,
              child: TextField(
                controller: _field,
                decoration: const InputDecoration(isDense: true, border: OutlineInputBorder()),
                onChanged: (value) {
                  final colour = parseHex(value);
                  if (colour != null) _set(HSVColor.fromColor(colour));
                },
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final swatch in widget.swatches)
              Semantics(
                button: true,
                selected: swatch == widget.colour,
                label: '${widget.label} ${hex(swatch)}',
                child: InkWell(
                  customBorder: const CircleBorder(),
                  onTap: () => _set(HSVColor.fromColor(swatch)),
                  child: Container(
                    width: 40, height: 40,
                    decoration: BoxDecoration(
                      color: swatch, shape: BoxShape.circle,
                      border: Border.all(
                        color: swatch == widget.colour ? scheme.primary : scheme.outlineVariant,
                        width: swatch == widget.colour ? 3 : 1,
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
        _slider('Hue', _hsv.hue, 360, (v) => _hsv.withHue(v)),
        _slider('Strength', _hsv.saturation, 1, (v) => _hsv.withSaturation(v)),
        _slider('Brightness', _hsv.value, 1, (v) => _hsv.withValue(v)),
      ],
    );
  }
}
