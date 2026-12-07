import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class RgbPicker extends StatefulWidget {
  const RgbPicker(this.initialColor, {super.key});

  final int initialColor;

  @override
  State<RgbPicker> createState() => _RgbPickerState();
}

class _RgbPickerState extends State<RgbPicker> {
  late final channels = [
    (widget.initialColor >> 16) & 255,
    (widget.initialColor >> 8) & 255,
    widget.initialColor & 255,
  ];
  late final controllers = [
    for (final value in channels) TextEditingController(text: '$value'),
  ];

  int get color =>
      0xff000000 | (channels[0] << 16) | (channels[1] << 8) | channels[2];

  @override
  void dispose() {
    for (final controller in controllers) {
      controller.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    const labels = ['红 R', '绿 G', '蓝 B'];
    final valid = controllers.every((c) {
      final value = int.tryParse(c.text);
      return value != null && value <= 255;
    });
    return AlertDialog(
      title: const Text('自定义 RGB'),
      scrollable: true,
      content: SizedBox(
        width: 320,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(height: 42, color: Color(color)),
            Text('#${color.toRadixString(16).substring(2).toUpperCase()}'),
            for (var i = 0; i < channels.length; i++)
              Row(
                children: [
                  Expanded(
                    child: Slider(
                      min: 0,
                      max: 255,
                      divisions: 255,
                      label: '${channels[i]}',
                      value: channels[i].toDouble(),
                      onChanged: (value) => setState(() {
                        channels[i] = value.round();
                        controllers[i].text = '${channels[i]}';
                      }),
                    ),
                  ),
                  SizedBox(
                    width: 68,
                    child: TextField(
                      controller: controllers[i],
                      decoration: InputDecoration(labelText: labels[i]),
                      keyboardType: TextInputType.number,
                      inputFormatters: [
                        FilteringTextInputFormatter.digitsOnly,
                        LengthLimitingTextInputFormatter(3),
                      ],
                      onChanged: (text) => setState(() {
                        final value = int.tryParse(text);
                        if (value != null && value <= 255) channels[i] = value;
                      }),
                    ),
                  ),
                ],
              ),
            if (!valid) const Text('每个色彩分量须为 0–255。'),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('取消'),
        ),
        FilledButton(
          onPressed: valid ? () => Navigator.pop(context, color) : null,
          child: const Text('使用颜色'),
        ),
      ],
    );
  }
}
