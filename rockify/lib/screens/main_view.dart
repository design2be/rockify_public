import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../config/app_config.dart';
import '../services/openai_api_client.dart';
import '../widgets/app_background.dart';
import 'settings_screen.dart';

enum _MainViewTab { scanner, collection }

class MainView extends StatefulWidget {
  const MainView({super.key});

  static const routeName = '/main';

  @override
  State<MainView> createState() => _MainViewState();
}

class _MainViewState extends State<MainView>
    with SingleTickerProviderStateMixin {
  static const _collectionStorageKey = 'rock_collection';

  final _openAiClient = OpenAiApiClient();
  final _imagePicker = ImagePicker();
  late final AnimationController _analysisController;

  bool _isAnalyzing = false;
  bool _isSaving = false;
  bool _hasCurrentScanSaved = false;
  Uint8List? _selectedImageBytes;
  Uint8List? _sampleImageBytes;
  RockAnalysis? _analysis;
  String? _analysisError;
  List<RockCollectionItem> _collection = const [];
  _MainViewTab _activeTab = _MainViewTab.collection;

  @override
  void initState() {
    super.initState();
    _analysisController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1600),
    );
    _loadCollection();
  }

  @override
  void dispose() {
    _analysisController.dispose();
    _openAiClient.close();
    super.dispose();
  }

  Future<void> _loadCollection() async {
    final prefs = await SharedPreferences.getInstance();
    final storedItems = prefs.getStringList(_collectionStorageKey) ?? const [];
    final loadedItems = storedItems
        .map((item) => RockCollectionItem.fromJson(jsonDecode(item)))
        .toList();

    if (mounted) {
      setState(() => _collection = loadedItems);
    }
  }

  Future<void> _pickAndAnalyze(ImageSource source) async {
    if (_isAnalyzing) {
      return;
    }

    if (_activeTab != _MainViewTab.scanner) {
      setState(() => _activeTab = _MainViewTab.scanner);
    }

    final image = await _imagePicker.pickImage(
      source: source,
      imageQuality: 85,
      maxWidth: 1600,
    );
    if (image == null) {
      return;
    }

    final imageBytes = await image.readAsBytes();
    final mimeType = _mimeTypeForImage(image);

    setState(() {
      _selectedImageBytes = imageBytes;
      _sampleImageBytes = null;
      _analysis = null;
      _analysisError = null;
      _hasCurrentScanSaved = false;
      _isAnalyzing = true;
    });
    _analysisController.repeat();

    try {
      final analysis = await _openAiClient.analyzeRockImage(
        imageBytes: imageBytes,
        mimeType: mimeType,
      );
      final sampleImage = await _openAiClient.createRockSampleImage(
        prompt: analysis.sampleImagePrompt,
      );

      if (!mounted) {
        return;
      }
      setState(() {
        _analysis = analysis;
        _sampleImageBytes = sampleImage;
      });
    } on Exception catch (error) {
      if (mounted) {
        setState(() => _analysisError = error.toString());
      }
    } finally {
      if (mounted) {
        setState(() => _isAnalyzing = false);
      }
      _analysisController.stop();
      _analysisController.reset();
    }
  }

  String _mimeTypeForImage(XFile image) {
    if (image.mimeType != null) {
      return image.mimeType!;
    }

    final lowerPath = image.path.toLowerCase();
    if (lowerPath.endsWith('.png')) {
      return 'image/png';
    }
    if (lowerPath.endsWith('.webp')) {
      return 'image/webp';
    }
    return 'image/jpeg';
  }

  Future<void> _saveCurrentRock() async {
    final imageBytes = _selectedImageBytes;
    final analysis = _analysis;
    if (imageBytes == null || analysis == null || _isSaving) {
      return;
    }

    setState(() => _isSaving = true);

    final item = RockCollectionItem(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      scannedAt: DateTime.now(),
      imageBase64: base64Encode(imageBytes),
      sampleImageBase64: _sampleImageBytes == null
          ? null
          : base64Encode(_sampleImageBytes!),
      analysis: analysis,
    );
    final nextCollection = [item, ..._collection];
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(
      _collectionStorageKey,
      nextCollection.map((rock) => jsonEncode(rock.toJson())).toList(),
    );

    if (!mounted) {
      return;
    }
    setState(() {
      _collection = nextCollection;
      _hasCurrentScanSaved = true;
      _isSaving = false;
    });

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Rock saved to your collection.')),
    );
  }

  void _showCollection() {
    setState(() => _activeTab = _MainViewTab.collection);
  }

  Future<void> _confirmRemoveRock(
    RockCollectionItem item, {
    bool closeDetail = false,
  }) async {
    final shouldRemove = await showDialog<bool>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('Remove rock?'),
          content: Text(
            'Remove ${item.analysis.professionalName} from your collection?',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: const Text('Remove'),
            ),
          ],
        );
      },
    );

    if (shouldRemove != true) {
      return;
    }

    final nextCollection = _collection
        .where((collectionItem) => collectionItem.id != item.id)
        .toList();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(
      _collectionStorageKey,
      nextCollection.map((rock) => jsonEncode(rock.toJson())).toList(),
    );

    if (!mounted) {
      return;
    }

    setState(() => _collection = nextCollection);
    if (closeDetail && Navigator.of(context).canPop()) {
      Navigator.of(context).pop();
    }
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Rock removed from your collection.')),
    );
  }

  void _openSavedRock(RockCollectionItem item) {
    Navigator.of(context).push(
      PageRouteBuilder<void>(
        pageBuilder: (context, animation, secondaryAnimation) {
          return RockDetailScreen(
            item: item,
            onDelete: () => _confirmRemoveRock(item, closeDetail: true),
          );
        },
        transitionsBuilder: (context, animation, secondaryAnimation, child) {
          final offsetAnimation =
              Tween<Offset>(
                begin: const Offset(1, 0),
                end: Offset.zero,
              ).animate(
                CurvedAnimation(parent: animation, curve: Curves.easeOutCubic),
              );

          return SlideTransition(position: offsetAnimation, child: child);
        },
      ),
    );
  }

  Widget _buildScannerView(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    const backgroundColor = Color(0xFFF2EDE9);
    final visibleAnalysisError = _analysisError;
    final selectedImageBytes = _selectedImageBytes;
    final analysis = _analysis;

    if (selectedImageBytes != null && analysis != null) {
      return RockDetailContent(
        uploadedImageBytes: selectedImageBytes,
        sampleImageBytes: _sampleImageBytes,
        analysis: analysis,
        bottomPadding: 120,
        action: _buildSaveToCollectionButton(),
      );
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 100, 20, 120),
      children: [
        selectedImageBytes == null
            ? AspectRatio(
                aspectRatio: 1,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: backgroundColor,
                    borderRadius: BorderRadius.circular(28),
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(28),
                    child: _EmptyScannerState(
                      onCameraTap: () => _pickAndAnalyze(ImageSource.camera),
                    ),
                  ),
                ),
              )
            : RockImageComparison(
                uploadedImageBytes: selectedImageBytes,
                sampleImageBytes: _sampleImageBytes,
                overlay: _isAnalyzing
                    ? _AnalyzingOverlay(animation: _analysisController)
                    : null,
              ),
        if (visibleAnalysisError != null) ...[
          const SizedBox(height: 16),
          Card(
            color: colorScheme.errorContainer,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Text(
                visibleAnalysisError,
                style: TextStyle(color: colorScheme.onErrorContainer),
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildSaveToCollectionButton() {
    return FilledButton.icon(
      onPressed: _hasCurrentScanSaved || _isSaving ? null : _saveCurrentRock,
      icon: _isSaving
          ? const SizedBox.square(
              dimension: 18,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : Icon(
              _hasCurrentScanSaved
                  ? Icons.check_circle_outline
                  : Icons.bookmark_add_outlined,
            ),
      label: Text(
        _hasCurrentScanSaved
            ? 'Saved to collection'
            : 'Save rock to collection',
      ),
    );
  }

  Widget _buildCollectionView(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return ListView(
      padding: const EdgeInsets.fromLTRB(15, 12, 15, 120),
      children: [
        Row(
          children: [
            Image.asset(
              'assets/bookmark.png',
              width: 28,
              height: 28,
              fit: BoxFit.contain,
            ),
            const SizedBox(width: 10),
            Text(
              'Your Collection',
              style: textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        if (_collection.isEmpty)
          const SizedBox(
            height: 320,
            child: Center(
              child: Text(
                'Saved rocks will appear here after a scan.',
                textAlign: TextAlign.center,
              ),
            ),
          )
        else
          for (final item in _collection) ...[
            RockCard(item: item, onTap: () => _openSavedRock(item)),
            const SizedBox(height: 12),
          ],
      ],
    );
  }

  void _openSettings() {
    Navigator.of(context).pushNamed(SettingsScreen.routeName);
  }

  @override
  Widget build(BuildContext context) {
    final isCollectionTab = _activeTab == _MainViewTab.collection;

    return AppBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          title: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: Image.asset(
                  'ios/Runner/Assets.xcassets/AppIcon.appiconset/Icon-App-1024x1024@1x.png',
                  width: 30,
                  height: 30,
                  fit: BoxFit.cover,
                ),
              ),
              const SizedBox(width: 10),
              Text(
                AppConfig.appName,
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          actions: [
            IconButton(
              tooltip: 'Settings',
              onPressed: _openSettings,
              icon: const Icon(Icons.settings_outlined),
            ),
          ],
        ),
        body: SafeArea(
          child: isCollectionTab
              ? _buildCollectionView(context)
              : _buildScannerView(context),
        ),
        bottomNavigationBar: DecoratedBox(
          decoration: const BoxDecoration(
            border: Border(top: BorderSide(color: Colors.white, width: 2)),
          ),
          child: SafeArea(
            minimum: const EdgeInsets.fromLTRB(24, 14, 24, 8),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                _RoundActionButton(
                  tooltip: 'Choose from gallery',
                  icon: Icons.photo_library_outlined,
                  onPressed: _isAnalyzing
                      ? null
                      : () => _pickAndAnalyze(ImageSource.gallery),
                ),
                SizedBox(
                  width: 82,
                  height: 82,
                  child: FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFF4A2F25),
                      foregroundColor: const Color(0xFFFFF7F1),
                      shape: const CircleBorder(),
                      padding: EdgeInsets.zero,
                    ),
                    onPressed: _isAnalyzing
                        ? null
                        : () => _pickAndAnalyze(ImageSource.camera),
                    child: const Icon(Icons.camera_alt_outlined, size: 34),
                  ),
                ),
                _RoundActionButton(
                  tooltip: 'Open local collection',
                  icon: Icons.collections_bookmark_outlined,
                  onPressed: _showCollection,
                  badgeText: _collection.isEmpty
                      ? null
                      : '${_collection.length}',
                  selected: isCollectionTab,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _EmptyScannerState extends StatelessWidget {
  const _EmptyScannerState({required this.onCameraTap});

  final VoidCallback onCameraTap;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onCameraTap,
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Flexible(
                child: Image.asset(
                  'assets/snap.png',
                  width: 280,
                  fit: BoxFit.contain,
                ),
              ),
              const SizedBox(height: 14),
              Text(
                'Scan your first rock',
                style: textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Take or choose a photo to identify the rock, compare it to a reference image, and save it locally.',
                textAlign: TextAlign.center,
                style: textTheme.bodyMedium?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AnalyzingOverlay extends StatelessWidget {
  const _AnalyzingOverlay({required this.animation});

  final Animation<double> animation;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return ColoredBox(
      color: Colors.black38,
      child: AnimatedBuilder(
        animation: animation,
        builder: (context, child) {
          return Stack(
            children: [
              Positioned(
                left: 0,
                right: 0,
                top: animation.value * MediaQuery.sizeOf(context).width,
                child: Container(
                  height: 3,
                  decoration: BoxDecoration(
                    color: colorScheme.secondary,
                    boxShadow: [
                      BoxShadow(
                        color: colorScheme.secondary.withValues(alpha: 0.7),
                        blurRadius: 18,
                      ),
                    ],
                  ),
                ),
              ),
              Center(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: colorScheme.surface.withValues(alpha: 0.92),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 18, vertical: 14),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        SizedBox.square(
                          dimension: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        ),
                        SizedBox(width: 12),
                        Text('Analyzing rock...'),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class RockDetailScreen extends StatelessWidget {
  const RockDetailScreen({
    super.key,
    required this.item,
    required this.onDelete,
  });

  final RockCollectionItem item;
  final Future<void> Function() onDelete;

  @override
  Widget build(BuildContext context) {
    final imageBytes = base64Decode(item.imageBase64);
    final sampleImageBytes = item.sampleImageBase64 == null
        ? null
        : base64Decode(item.sampleImageBase64!);

    return AppBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          leading: IconButton(
            tooltip: 'Back',
            onPressed: () => Navigator.of(context).pop(),
            icon: const Icon(Icons.arrow_back),
          ),
          title: Text(item.analysis.professionalName),
          actions: [
            IconButton(
              tooltip: 'Remove from collection',
              onPressed: onDelete,
              icon: const Icon(Icons.delete_outline),
            ),
          ],
        ),
        body: SafeArea(
          child: RockDetailContent(
            uploadedImageBytes: imageBytes,
            sampleImageBytes: sampleImageBytes,
            analysis: item.analysis,
          ),
        ),
      ),
    );
  }
}

class RockDetailContent extends StatelessWidget {
  const RockDetailContent({
    super.key,
    required this.uploadedImageBytes,
    required this.sampleImageBytes,
    required this.analysis,
    this.action,
    this.bottomPadding = 24,
  });

  final Uint8List uploadedImageBytes;
  final Uint8List? sampleImageBytes;
  final RockAnalysis analysis;
  final Widget? action;
  final double bottomPadding;

  @override
  Widget build(BuildContext context) {
    final action = this.action;

    return ListView(
      padding: EdgeInsets.fromLTRB(20, 12, 20, bottomPadding),
      children: [
        RockDetailPhoto(
          uploadedImageBytes: uploadedImageBytes,
          sampleImageBytes: sampleImageBytes,
        ),
        const SizedBox(height: 20),
        RockAnalysisCard(analysis: analysis),
        if (action != null) ...[const SizedBox(height: 12), action],
      ],
    );
  }
}

class RockDetailPhoto extends StatelessWidget {
  const RockDetailPhoto({
    super.key,
    required this.uploadedImageBytes,
    required this.sampleImageBytes,
  });

  final Uint8List uploadedImageBytes;
  final Uint8List? sampleImageBytes;

  @override
  Widget build(BuildContext context) {
    final sampleImageBytes = this.sampleImageBytes;

    return ClipRRect(
      borderRadius: BorderRadius.circular(28),
      child: AspectRatio(
        aspectRatio: 1,
        child: Stack(
          fit: StackFit.expand,
          children: [
            Image.memory(uploadedImageBytes, fit: BoxFit.cover),
            if (sampleImageBytes != null)
              Positioned(
                right: 14,
                bottom: 14,
                child: FilledButton.tonalIcon(
                  onPressed: () => showModalBottomSheet<void>(
                    context: context,
                    showDragHandle: true,
                    isScrollControlled: true,
                    builder: (context) => CompareSliderSheet(
                      uploadedImageBytes: uploadedImageBytes,
                      sampleImageBytes: sampleImageBytes,
                    ),
                  ),
                  icon: const Icon(Icons.compare_arrows, size: 18),
                  label: const Text('Compare'),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class RockImageComparison extends StatelessWidget {
  const RockImageComparison({
    super.key,
    required this.uploadedImageBytes,
    required this.sampleImageBytes,
    this.overlay,
  });

  final Uint8List uploadedImageBytes;
  final Uint8List? sampleImageBytes;
  final Widget? overlay;

  @override
  Widget build(BuildContext context) {
    final sampleImageBytes = this.sampleImageBytes;

    if (sampleImageBytes == null) {
      return _ComparisonImage(
        label: 'Your photo',
        imageBytes: uploadedImageBytes,
        overlay: overlay,
      );
    }

    return Stack(
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: _ComparisonImage(
                label: 'Your photo',
                imageBytes: uploadedImageBytes,
                overlay: overlay,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _ComparisonImage(
                label: 'Sample',
                imageBytes: sampleImageBytes,
              ),
            ),
          ],
        ),
        Positioned(
          right: 8,
          top: 36,
          child: FilledButton.tonalIcon(
            style: FilledButton.styleFrom(
              visualDensity: VisualDensity.compact,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            ),
            onPressed: () => showModalBottomSheet<void>(
              context: context,
              showDragHandle: true,
              isScrollControlled: true,
              builder: (context) => CompareSliderSheet(
                uploadedImageBytes: uploadedImageBytes,
                sampleImageBytes: sampleImageBytes,
              ),
            ),
            icon: const Icon(Icons.compare_arrows, size: 18),
            label: const Text('Compare'),
          ),
        ),
      ],
    );
  }
}

class CompareSliderSheet extends StatefulWidget {
  const CompareSliderSheet({
    super.key,
    required this.uploadedImageBytes,
    required this.sampleImageBytes,
  });

  final Uint8List uploadedImageBytes;
  final Uint8List sampleImageBytes;

  @override
  State<CompareSliderSheet> createState() => _CompareSliderSheetState();
}

class _CompareSliderSheetState extends State<CompareSliderSheet> {
  double _split = 0.5;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final colorScheme = Theme.of(context).colorScheme;

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Compare images',
              style: textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 12),
            ClipRRect(
              borderRadius: BorderRadius.circular(28),
              child: AspectRatio(
                aspectRatio: 1,
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final width = constraints.maxWidth;

                    return Stack(
                      fit: StackFit.expand,
                      children: [
                        Image.memory(
                          widget.sampleImageBytes,
                          fit: BoxFit.cover,
                        ),
                        ClipRect(
                          child: Align(
                            alignment: Alignment.centerLeft,
                            widthFactor: _split,
                            child: SizedBox(
                              width: width,
                              child: Image.memory(
                                widget.uploadedImageBytes,
                                fit: BoxFit.cover,
                              ),
                            ),
                          ),
                        ),
                        Positioned(
                          left: width * _split - 1,
                          top: 0,
                          bottom: 0,
                          child: ColoredBox(color: colorScheme.secondary),
                        ),
                        Positioned(
                          left: width * _split - 18,
                          top: 0,
                          bottom: 0,
                          child: Center(
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                color: colorScheme.secondary,
                                shape: BoxShape.circle,
                              ),
                              child: Padding(
                                padding: const EdgeInsets.all(8),
                                child: Icon(
                                  Icons.drag_indicator,
                                  size: 20,
                                  color: colorScheme.onSecondary,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ),
            ),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Your photo',
                  style: textTheme.labelSmall?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
                Text(
                  'Sample',
                  style: textTheme.labelSmall?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
            Slider(
              value: _split,
              onChanged: (value) => setState(() => _split = value),
            ),
          ],
        ),
      ),
    );
  }
}

class _ComparisonImage extends StatelessWidget {
  const _ComparisonImage({
    required this.label,
    required this.imageBytes,
    this.overlay,
  });

  final String label;
  final Uint8List imageBytes;
  final Widget? overlay;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          label,
          style: textTheme.labelSmall?.copyWith(
            color: colorScheme.onSurfaceVariant,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 6),
        ClipRRect(
          borderRadius: BorderRadius.circular(24),
          child: AspectRatio(
            aspectRatio: 1,
            child: ColoredBox(
              color: const Color(0xFFF2EDE9),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Image.memory(imageBytes, fit: BoxFit.cover),
                  ?overlay,
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class RockAnalysisCard extends StatelessWidget {
  const RockAnalysisCard({super.key, required this.analysis});

  final RockAnalysis analysis;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              analysis.professionalName,
              style: textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 12),
            TypePillGroup(
              label: 'Mineral type',
              values: [analysis.mineralType],
            ),
            TypePillGroup(
              label: 'Alternatives',
              values: [analysis.alternativeOne, analysis.alternativeTwo],
            ),
            const SizedBox(height: 12),
            Text(
              'Description',
              style: textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 4),
            Text(analysis.description),
          ],
        ),
      ),
    );
  }
}

class TypePillGroup extends StatelessWidget {
  const TypePillGroup({super.key, this.label, required this.values});

  static const _labelBackgroundColor = Color(0xFF504A3E);

  final String? label;
  final List<String> values;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final colorScheme = Theme.of(context).colorScheme;
    final label = this.label;

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (label != null) ...[
            Text(
              label,
              style: textTheme.labelSmall?.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 4),
          ],
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final value in values)
                DecoratedBox(
                  decoration: BoxDecoration(
                    color: _labelBackgroundColor,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                    child: Text(
                      value,
                      style: textTheme.labelSmall?.copyWith(
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class RockCard extends StatelessWidget {
  const RockCard({super.key, required this.item, required this.onTap});

  final RockCollectionItem item;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final colorScheme = Theme.of(context).colorScheme;
    final imageBytes = base64Decode(item.imageBase64);
    const borderRadius = 18.0;

    return Material(
      color: Colors.white.withValues(alpha: 0.82),
      borderRadius: BorderRadius.circular(borderRadius),
      child: InkWell(
        borderRadius: BorderRadius.circular(borderRadius),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(borderRadius),
                child: SizedBox.square(
                  dimension: 96,
                  child: Image.memory(imageBytes, fit: BoxFit.cover),
                ),
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(12, 2, 12, 2),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item.analysis.professionalName,
                        style: textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        item.analysis.description,
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
              ),
              Icon(
                Icons.chevron_right,
                color: colorScheme.onSurfaceVariant.withValues(alpha: 0.42),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RoundActionButton extends StatelessWidget {
  const _RoundActionButton({
    required this.tooltip,
    required this.icon,
    required this.onPressed,
    this.badgeText,
    this.selected = false,
  });

  final String tooltip;
  final IconData icon;
  final VoidCallback? onPressed;
  final String? badgeText;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Stack(
      clipBehavior: Clip.none,
      children: [
        IconButton.filledTonal(
          tooltip: tooltip,
          onPressed: onPressed,
          icon: Icon(icon),
          iconSize: 28,
          style: IconButton.styleFrom(
            fixedSize: const Size.square(58),
            shape: const CircleBorder(),
            backgroundColor: selected ? colorScheme.secondary : null,
            foregroundColor: selected ? colorScheme.onSecondary : null,
          ),
        ),
        if (badgeText != null)
          Positioned(
            right: -2,
            top: -2,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: colorScheme.secondary,
                shape: BoxShape.circle,
              ),
              child: Padding(
                padding: const EdgeInsets.all(6),
                child: Text(
                  badgeText!,
                  style: TextStyle(
                    color: colorScheme.onSecondary,
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class RockCollectionItem {
  const RockCollectionItem({
    required this.id,
    required this.scannedAt,
    required this.imageBase64,
    required this.sampleImageBase64,
    required this.analysis,
  });

  final String id;
  final DateTime scannedAt;
  final String imageBase64;
  final String? sampleImageBase64;
  final RockAnalysis analysis;

  factory RockCollectionItem.fromJson(Object? json) {
    final map = json as Map<String, Object?>;
    return RockCollectionItem(
      id: map['id']! as String,
      scannedAt: DateTime.parse(map['scannedAt']! as String),
      imageBase64: map['imageBase64']! as String,
      sampleImageBase64: map['sampleImageBase64'] as String?,
      analysis: RockAnalysis.fromJson(map['analysis']! as Map<String, Object?>),
    );
  }

  Map<String, Object?> toJson() {
    return {
      'id': id,
      'scannedAt': scannedAt.toIso8601String(),
      'imageBase64': imageBase64,
      'sampleImageBase64': sampleImageBase64,
      'analysis': analysis.toJson(),
    };
  }
}
