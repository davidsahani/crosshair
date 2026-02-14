import 'package:flutter/material.dart';
import 'dart:io';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flex_color_picker/flex_color_picker.dart';
import 'package:file_picker/file_picker.dart';
import '../../models/crosshair_settings.dart';
import '../../providers/settings_provider.dart';
import '../widgets/grid_painter.dart';

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  late TextEditingController _xController;
  late TextEditingController _yController;
  late TextEditingController _sizeController;

  @override
  void initState() {
    super.initState();
    _xController = TextEditingController();
    _yController = TextEditingController();
    _sizeController = TextEditingController();
  }

  @override
  void dispose() {
    _xController.dispose();
    _yController.dispose();
    _sizeController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(settingsProvider);
    final notifier = ref.read(settingsProvider.notifier);

    // Sync controllers if text doesn't match and strictly for display update
    // Note: This might interfere with typing if not careful, but for this usecase
    // of syncing external changes (drag pad) it's needed.
    // The AutoWidthTextField listener will handle width updates.
    if (_xController.text != settings.posX.toString()) {
      // Only update if not focused? Or cursor management?
      // Simple set text resets cursor.
      // For now, assume good enough for "settings" app.
      _xController.text = settings.posX.toString();
    }
    if (_yController.text != settings.posY.toString()) {
      _yController.text = settings.posY.toString();
    }
    if (_sizeController.text != settings.size.toInt().toString()) {
      _sizeController.text = settings.size.toInt().toString();
    }

    return Scaffold(
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                _buildSectionHeader('Position'),
                const SizedBox(width: 8),
                _buildPositionInputs(settings, notifier),
                const Spacer(),
                _buildSuspendedIcon(),
                const SizedBox(width: 8),
                _buildPlayStopButton(),
              ],
            ),
            const SizedBox(height: 10),
            _buildPositionSection(settings, notifier),

            const SizedBox(height: 24),
            Row(
              children: [
                _buildSectionHeader('Size'),
                const SizedBox(width: 8),
                _buildSizeSection(settings, notifier),
              ],
            ),

            const SizedBox(height: 24),
            _buildCrosshairSection(settings, notifier),

            const SizedBox(height: 24),
            _buildColorSection(settings, notifier),
          ],
        ),
      ),
    );
  }

  Widget _buildSectionHeader(String title) {
    return Text(
      title,
      style: Theme.of(
        context,
      ).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold),
    );
  }

  Widget _buildSizeSection(
    CrosshairSettings settings,
    SettingsNotifier notifier,
  ) {
    const presets = [20, 30, 40, 50, 60, 80];
    return Row(
      children: [
        _AutoWidthTextField(
          controller: _sizeController,
          keyboardType: TextInputType.number,
          onSubmitted: (val) {
            double? s = double.tryParse(val);
            if (s != null) notifier.updateSize(s);
          },
        ),
        const SizedBox(width: 8),
        IconButton.filledTonal(
          onPressed: () => notifier.updateSize(settings.size - 1),
          icon: const Icon(Icons.remove, size: 16),
          constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
          padding: EdgeInsets.zero,
        ),
        const SizedBox(width: 4),
        IconButton.filledTonal(
          onPressed: () => notifier.updateSize(settings.size + 1),
          icon: const Icon(Icons.add, size: 16),
          constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
          padding: EdgeInsets.zero,
        ),
        const SizedBox(width: 16),
        ...presets.map((size) {
          final isSelected = settings.size == size;
          return GestureDetector(
            onTap: () => notifier.updateSize(size.toDouble()),
            child: Container(
              margin: const EdgeInsets.only(left: 8),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: isSelected
                    ? Theme.of(context).colorScheme.primaryContainer
                    : Theme.of(context).colorScheme.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                size.toString(),
                style: TextStyle(
                  fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                  color: isSelected
                      ? Theme.of(context).colorScheme.onPrimaryContainer
                      : Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
            ),
          );
        }),
      ],
    );
  }

  Widget _buildCrosshairSection(
    CrosshairSettings settings,
    SettingsNotifier notifier,
  ) {
    // List all files in the crosshairs directory next to the executable
    final exeDir = File(Platform.resolvedExecutable).parent;
    final directory = Directory('${exeDir.path}\\crosshairs');
    List<FileSystemEntity> files = [];
    try {
      if (directory.existsSync()) {
        files = directory.listSync().where((file) {
          final lowerPath = file.path.toLowerCase();
          return lowerPath.endsWith('.png') ||
              lowerPath.endsWith('.jpg') ||
              lowerPath.endsWith('.jpeg') ||
              lowerPath.endsWith('.bmp') ||
              lowerPath.endsWith('.gif') ||
              lowerPath.endsWith('.tiff') ||
              lowerPath.endsWith('.tif') ||
              lowerPath.endsWith('.emf') ||
              lowerPath.endsWith('.wmf') ||
              lowerPath.endsWith('.svg');
        }).toList();
      }
    } catch (e) {
      // Handle error or ignore
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildSectionHeader('Crosshair'),
        const SizedBox(height: 10),
        SizedBox(
          height: 50,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: files.length + 1,
            separatorBuilder: (_, _) => const SizedBox(width: 10),
            itemBuilder: (context, index) {
              if (index == files.length) {
                return GestureDetector(
                  onTap: () async {
                    FilePickerResult? result = await FilePicker.platform
                        .pickFiles(
                          type: FileType.custom,
                          allowedExtensions: [
                            'png',
                            'jpg',
                            'jpeg',
                            'bmp',
                            'gif',
                            'tiff',
                            'tif',
                            'emf',
                            'wmf',
                            'svg',
                          ],
                        );

                    if (result != null && result.files.single.path != null) {
                      final sourceFile = File(result.files.single.path!);
                      final fileName = sourceFile.uri.pathSegments.last;

                      final exeDir = File(Platform.resolvedExecutable).parent;
                      final iconsDir = Directory('${exeDir.path}\\crosshairs');
                      if (!iconsDir.existsSync()) {
                        iconsDir.createSync();
                      }

                      final destPath = '${iconsDir.path}\\$fileName';
                      try {
                        await sourceFile.copy(destPath);
                        notifier.updateCrosshair(destPath);
                        setState(() {});
                      } catch (e) {
                        if (context.mounted) {
                          ScaffoldMessenger.of(
                            context,
                          ).showSnackBar(SnackBar(content: Text('Error: $e')));
                        }
                      }
                    }
                  },
                  child: Container(
                    width: 50,
                    height: 50,
                    decoration: BoxDecoration(
                      color: Theme.of(
                        context,
                      ).colorScheme.surfaceContainerHighest,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: Theme.of(
                          context,
                        ).colorScheme.primary.withOpacity(0.5),
                        width: 1,
                      ),
                    ),
                    child: Icon(
                      Icons.add,
                      color: Theme.of(context).colorScheme.primary,
                    ),
                  ),
                );
              }

              final file = files[index];
              final isSelected = settings.path == file.path;
              return GestureDetector(
                onTap: () => notifier.updateCrosshair(file.path),
                child: Container(
                  width: 50,
                  height: 50,
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: isSelected
                        ? Theme.of(context).colorScheme.primaryContainer
                        : Theme.of(context).colorScheme.surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(12),
                    border: isSelected
                        ? Border.all(
                            color: Theme.of(context).colorScheme.primary,
                            width: 2,
                          )
                        : null,
                  ),
                  child: Image.file(
                    File(file.path),
                    fit: BoxFit.contain,
                    errorBuilder: (_, _, _) => const Icon(Icons.error),
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildColorSection(
    CrosshairSettings settings,
    SettingsNotifier notifier,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            _buildSectionHeader('Color'),
            TextButton.icon(
              onPressed: () {
                notifier.updateColor(CrosshairSettings.invalidColor);
              },
              icon: const Icon(Icons.format_color_reset, size: 18),
              label: const Text('Clear Color'),
              style: TextButton.styleFrom(
                foregroundColor: Theme.of(context).colorScheme.error,
              ),
            ),
          ],
        ),
        ColorPicker(
          color: settings.color,
          onColorChanged: (Color color) => notifier.updateColor(color),
          width: 44,
          height: 44,
          borderRadius: 22,
          spacing: 12,
          runSpacing: 12,
          wheelDiameter: 165,
          heading: Text(
            'Select color',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          subheading: Text(
            'Select color shade',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          wheelSubheading: Text(
            'Selected color and its shades',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          showMaterialName: true,
          showColorName: true,
          showColorCode: true,
          copyPasteBehavior: const ColorPickerCopyPasteBehavior(
            longPressMenu: true,
          ),
          materialNameTextStyle: Theme.of(context).textTheme.bodySmall,
          colorNameTextStyle: Theme.of(context).textTheme.bodySmall,
          colorCodeTextStyle: Theme.of(context).textTheme.bodySmall,
          pickersEnabled: const <ColorPickerType, bool>{
            ColorPickerType.both: false,
            ColorPickerType.primary: true,
            ColorPickerType.accent: true,
            ColorPickerType.bw: false,
            ColorPickerType.custom: false,
            ColorPickerType.wheel: true,
          },
        ),
      ],
    );
  }

  Widget _buildPositionInputs(
    CrosshairSettings settings,
    SettingsNotifier notifier,
  ) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      textBaseline: TextBaseline.alphabetic,
      children: [
        const Text('X: '),
        _AutoWidthTextField(
          controller: _xController,
          keyboardType: TextInputType.number,
          onSubmitted: (val) {
            int? x = int.tryParse(val);
            if (x != null) notifier.updatePosition(x, settings.posY);
          },
        ),
        const Text('Y: '),
        _AutoWidthTextField(
          controller: _yController,
          keyboardType: TextInputType.number,
          onSubmitted: (val) {
            int? y = int.tryParse(val);
            if (y != null) notifier.updatePosition(settings.posX, y);
          },
        ),
      ],
    );
  }

  void _updatePositionFromLocal(
    Offset localPosition,
    BoxConstraints constraints,
    int screenW,
    int screenH,
    SettingsNotifier notifier,
  ) {
    final normalizedX = (localPosition.dx / constraints.maxWidth).clamp(
      0.0,
      1.0,
    );
    final normalizedY = (localPosition.dy / constraints.maxHeight).clamp(
      0.0,
      1.0,
    );
    final newX = (normalizedX * screenW).round();
    final newY = (normalizedY * screenH).round();
    notifier.updatePosition(newX, newY);
  }

  Widget _buildPositionSection(
    CrosshairSettings settings,
    SettingsNotifier notifier,
  ) {
    final display = View.of(context).display;
    final screenW = display.size.width.round();
    final screenH = display.size.height.round();
    final centerX = screenW ~/ 2;
    final centerY = screenH ~/ 2;

    return AspectRatio(
      aspectRatio: screenW / screenH,
      child: Container(
        width: double.infinity,
        decoration: BoxDecoration(
          color: const Color(0xFF1E1E1E),
          border: Border.all(color: Colors.grey.shade800),
          borderRadius: BorderRadius.circular(8),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: CustomPaint(
            painter: GridPainter(),
            child: LayoutBuilder(
              builder: (context, constraints) {
                // Handle -1 as center
                final double effectiveX = settings.posX == -1
                    ? centerX.toDouble()
                    : settings.posX.toDouble();
                final double effectiveY = settings.posY == -1
                    ? centerY.toDouble()
                    : settings.posY.toDouble();

                double normalizedX = (effectiveX / screenW).clamp(0.0, 1.0);
                double normalizedY = (effectiveY / screenH).clamp(0.0, 1.0);

                return GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTapDown: (details) {
                    _updatePositionFromLocal(
                      details.localPosition,
                      constraints,
                      screenW,
                      screenH,
                      notifier,
                    );
                  },
                  onPanUpdate: (details) {
                    _updatePositionFromLocal(
                      details.localPosition,
                      constraints,
                      screenW,
                      screenH,
                      notifier,
                    );
                  },
                  child: Stack(
                    children: [
                      // Resolution labels
                      Positioned(
                        left: 8,
                        top: 8,
                        child: Text(
                          "0, 0",
                          style: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(color: Colors.white24, fontSize: 10),
                        ),
                      ),
                      Positioned(
                        right: 8,
                        bottom: 8,
                        child: Text(
                          "$screenW, $screenH",
                          style: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(color: Colors.white24, fontSize: 10),
                        ),
                      ),
                      // Center hint
                      const Center(
                        child: Text(
                          "Drag to Adjust Position",
                          style: TextStyle(color: Colors.white24, fontSize: 12),
                        ),
                      ),
                      // Crosshair indicator
                      Positioned(
                        left:
                            normalizedX * constraints.maxWidth -
                            (settings.size / 2),
                        top:
                            normalizedY * constraints.maxHeight -
                            (settings.size / 2),
                        child: Image.file(
                          File(settings.path),
                          width: settings.size,
                          height: settings.size,
                          color:
                              settings.color != CrosshairSettings.invalidColor
                              ? settings.color
                              : null,
                          colorBlendMode: BlendMode.srcIn,
                          errorBuilder: (_, _, _) => Icon(
                            Icons.my_location,
                            size: settings.size,
                            color: settings.color,
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSuspendedIcon() {
    final isSuspended = ref.watch(processSuspendedProvider);
    final isRunning = ref.watch(processRunningProvider);

    if (!isSuspended || !isRunning) {
      return const SizedBox.shrink();
    }

    return const Tooltip(
      message: 'Process Suspended (Saving Resources)',
      child: Icon(Icons.eco, color: Colors.green),
    );
  }

  Widget _buildPlayStopButton() {
    final isRunning = ref.watch(processRunningProvider);

    return IconButton.filledTonal(
      onPressed: () async {
        try {
          await ref.read(processRunningProvider.notifier).toggle();
        } catch (e) {
          if (context.mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text('Error starting process: $e'),
                backgroundColor: Theme.of(context).colorScheme.error,
              ),
            );
          }
        }
      },
      tooltip: isRunning ? 'Stop Crosshair' : 'Start Crosshair',
      icon: Icon(isRunning ? Icons.stop : Icons.play_arrow),
    );
  }
}

class _AutoWidthTextField extends StatefulWidget {
  final TextEditingController controller;
  final ValueChanged<String>? onSubmitted;
  final TextInputType keyboardType;

  const _AutoWidthTextField({
    required this.controller,
    this.onSubmitted,
    this.keyboardType = TextInputType.text,
  });

  @override
  State<_AutoWidthTextField> createState() => _AutoWidthTextFieldState();
}

class _AutoWidthTextFieldState extends State<_AutoWidthTextField> {
  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_onTextChanged);
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onTextChanged);
    super.dispose();
  }

  void _onTextChanged() {
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    // Use a placeholder if empty to prevent shrinking to 0
    final text = widget.controller.text.isEmpty ? '00' : widget.controller.text;
    final textSpan = TextSpan(
      text: text,
      style: Theme.of(context).textTheme.bodyMedium ?? const TextStyle(),
    );
    final tp = TextPainter(text: textSpan, textDirection: TextDirection.ltr);
    tp.layout();

    final width = tp.width + 10;

    return SizedBox(
      width: width,
      child: TextField(
        controller: widget.controller,
        keyboardType: widget.keyboardType,
        decoration: const InputDecoration(
          isDense: true,
          contentPadding: EdgeInsets.zero,
          border: InputBorder.none,
        ),
        onSubmitted: widget.onSubmitted,
      ),
    );
  }
}
