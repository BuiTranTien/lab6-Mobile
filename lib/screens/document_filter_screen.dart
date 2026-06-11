import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import '../utils/shadow_remover.dart';
import '../widgets/before_after_slider.dart';

class DocumentFilterScreen extends StatefulWidget {
  const DocumentFilterScreen({super.key});

  @override
  State<DocumentFilterScreen> createState() => _DocumentFilterScreenState();
}

class _DocumentFilterScreenState extends State<DocumentFilterScreen> {
  Uint8List? _originalBytes;
  Uint8List? _processedBytes;
  bool _isProcessing = false;

  // Parameters
  String _filterMode = 'division'; // 'grayscale', 'division', 'subtraction', 'threshold'
  double _dilationRadius = 5.0; // Slider value (mapped to int)
  double _blurRadius = 15.0; // Slider value (mapped to int)
  double _thresholdValue = 135.0; // Slider value (mapped to int)

  final ImagePicker _picker = ImagePicker();

  @override
  void initState() {
    super.initState();
  }

  /// Trigger the background isolate to process the image
  Future<void> _processImage() async {
    if (_originalBytes == null) return;

    setState(() {
      _isProcessing = true;
    });

    try {
      final params = ShadowRemoverParams(
        bytes: _originalBytes!,
        mode: _filterMode,
        dilationRadius: _dilationRadius.toInt(),
        blurRadius: _blurRadius.toInt(),
        thresholdValue: _thresholdValue.toInt(),
      );

      // Execute in a background Isolate to keep UI butter smooth
      final resultBytes = await compute(ShadowRemover.process, params.toMap());

      setState(() {
        _processedBytes = resultBytes;
        _isProcessing = false;
      });
    } catch (e) {
      debugPrint("Error processing image: $e");
      setState(() {
        _isProcessing = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Error processing image: $e")),
      );
    }
  }

  /// Pick an image from gallery or camera
  Future<void> _pickImage(ImageSource source) async {
    try {
      final XFile? file = await _picker.pickImage(
        source: source,
        imageQuality: 90,
      );
      if (file == null) return;

      final bytes = await file.readAsBytes();
      setState(() {
        _originalBytes = bytes;
        _processedBytes = null; // Clear previous result
      });

      await _processImage();
    } catch (e) {
      debugPrint("Error picking image: $e");
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Failed to pick image: $e")),
      );
    }
  }

  /// Load the programmatically generated shadow-removal demo document
  void _loadDemoImage() {
    setState(() {
      _isProcessing = true;
    });

    // Run generation in isolate/background
    Future.microtask(() {
      final bytes = ShadowRemover.generateDemoImage();
      setState(() {
        _originalBytes = bytes;
        _processedBytes = null;
      });
      _processImage();
    });
  }

  /// Share the processed image
  Future<void> _shareImage() async {
    if (_processedBytes == null) return;

    try {
      final tempDir = await getTemporaryDirectory();
      final file = await File('${tempDir.path}/filtered_document.jpg').create();
      await file.writeAsBytes(_processedBytes!);

      final xFile = XFile(file.path, mimeType: 'image/jpeg');
      await Share.shareXFiles([xFile], text: 'Cleaned Document from Flutter Document Filter');
    } catch (e) {
      debugPrint("Error sharing file: $e");
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Failed to share file: $e")),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final hasImage = _originalBytes != null;

    return Scaffold(
      backgroundColor: const Color(0xFF0F0E17), // Premium ultra-dark slate background
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: Row(
          children: [
            Icon(Icons.filter_hdr_outlined, color: Colors.purple.shade400, size: 28),
            const SizedBox(width: 12),
            const Text(
              "AndroidDocumentFilter",
              style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
                fontSize: 20,
                letterSpacing: 0.5,
              ),
            ),
          ],
        ),
        actions: [
          if (hasImage && !_isProcessing)
            IconButton(
              icon: Icon(Icons.share_rounded, color: Colors.purple.shade300),
              tooltip: "Share document",
              onPressed: _shareImage,
            ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            // Image viewport area
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 12.0),
                child: Center(
                  child: _buildImageViewport(hasImage),
                ),
              ),
            ),

            // Parameters and Controls bottom panel
            _buildControlsPanel(hasImage),
          ],
        ),
      ),
    );
  }

  /// Image Display Viewport
  Widget _buildImageViewport(bool hasImage) {
    if (!hasImage) {
      // Empty state display
      return Container(
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(24),
          color: const Color(0xFF1F1E26), // Card background
          border: Border.all(color: Colors.white.withOpacity(0.08), width: 1),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.4),
              blurRadius: 20,
              offset: const Offset(0, 10),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: Colors.indigo.withOpacity(0.1),
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.document_scanner_rounded,
                size: 64,
                color: Colors.indigo.shade300,
              ),
            ),
            const SizedBox(height: 24),
            const Text(
              "No Document Loaded",
              style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
                fontSize: 22,
              ),
            ),
            const SizedBox(height: 10),
            Text(
              "Load our diagonal shadowed demo page or select a photo from camera/gallery to test shadow removal.",
              textAlign: TextAlign.center,
              style: TextStyle(
                color: Colors.grey.shade400,
                fontSize: 14,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 28),
            ElevatedButton.icon(
              onPressed: _loadDemoImage,
              icon: const Icon(Icons.auto_awesome_rounded),
              label: const Text("Load Shadowed Book Demo"),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.indigo.shade600,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                elevation: 4,
              ),
            ),
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                OutlinedButton.icon(
                  onPressed: () => _pickImage(ImageSource.gallery),
                  icon: const Icon(Icons.photo_library_rounded),
                  label: const Text("Gallery"),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.indigo.shade300,
                    side: BorderSide(color: Colors.indigo.shade700, width: 1.5),
                    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),
                const SizedBox(width: 16),
                OutlinedButton.icon(
                  onPressed: () => _pickImage(ImageSource.camera),
                  icon: const Icon(Icons.camera_alt_rounded),
                  label: const Text("Camera"),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.indigo.shade300,
                    side: BorderSide(color: Colors.indigo.shade700, width: 1.5),
                    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      );
    }

    // Stack loaded viewport with loaders
    return Stack(
      alignment: Alignment.center,
      children: [
        if (_processedBytes != null)
          BeforeAfterSlider(
            before: Image.memory(
              _originalBytes!,
              fit: BoxFit.contain,
              gaplessPlayback: true,
            ),
            after: Image.memory(
              _processedBytes!,
              fit: BoxFit.contain,
              gaplessPlayback: true,
            ),
            height: MediaQuery.of(context).size.height * 0.45,
          )
        else
          // Fallback during initial load
          ClipRRect(
            borderRadius: BorderRadius.circular(20),
            child: Image.memory(
              _originalBytes!,
              fit: BoxFit.contain,
            ),
          ),

        if (_isProcessing)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
            decoration: BoxDecoration(
              color: Colors.black.withOpacity(0.85),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: Colors.indigo.shade900, width: 1),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                CircularProgressIndicator(
                  strokeWidth: 3,
                  valueColor: AlwaysStoppedAnimation<Color>(Colors.purple.shade400),
                ),
                const SizedBox(height: 16),
                const Text(
                  "Filtering shadows...",
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 14,
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }

  /// Bottom control panel container
  Widget _buildControlsPanel(bool hasImage) {
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: const Color(0xFF1A1924), // Slate card base
        borderRadius: const BorderRadius.only(
          topLeft: Radius.circular(28),
          topRight: Radius.circular(28),
        ),
        border: Border.all(color: Colors.white.withOpacity(0.06), width: 1),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.5),
            blurRadius: 25,
            spreadRadius: 2,
            offset: const Offset(0, -5),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Drag indicator bar
          Container(
            margin: const EdgeInsets.only(top: 10, bottom: 8),
            width: 44,
            height: 4.5,
            decoration: BoxDecoration(
              color: Colors.white24,
              borderRadius: BorderRadius.circular(3),
            ),
          ),

          if (!hasImage)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 30.0),
              child: Text(
                "Select a source above to begin filtering",
                style: TextStyle(color: Colors.grey, fontSize: 13),
              ),
            )
          else ...[
            // 1. Mode Selector Tabs
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
              child: Container(
                decoration: BoxDecoration(
                  color: Colors.black.withOpacity(0.4),
                  borderRadius: BorderRadius.circular(12),
                ),
                padding: const EdgeInsets.all(4),
                child: Row(
                  children: [
                    _buildModeTab("Color Div", "division"),
                    _buildModeTab("OpenCV Hint", "subtraction"),
                    _buildModeTab("B&W Doc", "threshold"),
                    _buildModeTab("Gray Only", "grayscale"),
                  ],
                ),
              ),
            ),

            // Divider
            Divider(color: Colors.white.withOpacity(0.04), height: 1),

            // 2. Adjusting Sliders (Height is controlled dynamically)
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
              child: Column(
                children: [
                  if (_filterMode != 'grayscale') ...[
                    // Dilation radius slider
                    _buildSliderRow(
                      label: "Shadow Grid Size",
                      value: _dilationRadius,
                      min: 1.0,
                      max: 15.0,
                      divisions: 14,
                      displayValue: "${(_dilationRadius.toInt() * 2) + 1} px", // Mapped to odd sizes e.g. 3, 5, 7, 9...
                      onChanged: (val) {
                        setState(() {
                          _dilationRadius = val;
                        });
                      },
                      onChangeEnd: (val) => _processImage(),
                    ),
                    const SizedBox(height: 16),

                    // Blur radius slider
                    _buildSliderRow(
                      label: "Filter Smoothing",
                      value: _blurRadius,
                      min: 3.0,
                      max: 61.0,
                      divisions: 29,
                      displayValue: "${_blurRadius.toInt()} px",
                      onChanged: (val) {
                        setState(() {
                          // Make sure it remains odd to simulate median/blur kernels nicely
                          _blurRadius = val.toInt() % 2 == 0 ? val + 1 : val;
                        });
                      },
                      onChangeEnd: (val) => _processImage(),
                    ),
                  ],

                  if (_filterMode == 'threshold') ...[
                    const SizedBox(height: 16),
                    // Threshold value slider
                    _buildSliderRow(
                      label: "B&W Threshold",
                      value: _thresholdValue,
                      min: 40.0,
                      max: 220.0,
                      divisions: 180,
                      displayValue: _thresholdValue.toInt().toString(),
                      onChanged: (val) {
                        setState(() {
                          _thresholdValue = val;
                        });
                      },
                      onChangeEnd: (val) => _processImage(),
                    ),
                  ],

                  if (_filterMode == 'grayscale') ...[
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 20),
                      child: Text(
                        "Grayscale conversion transforms image RGB into brightness intensities without filtering background shadows.",
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: Colors.white38,
                          fontSize: 12.5,
                          fontStyle: FontStyle.italic,
                          height: 1.4,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),

            // Divider
            Divider(color: Colors.white.withOpacity(0.04), height: 1),

            // 3. Actions bottom bar
            Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  // Reset Button
                  OutlinedButton.icon(
                    onPressed: () {
                      setState(() {
                        _originalBytes = null;
                        _processedBytes = null;
                      });
                    },
                    icon: const Icon(Icons.clear_rounded, size: 18),
                    label: const Text("Clear"),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.red.shade400,
                      side: BorderSide(color: Colors.red.shade900.withOpacity(0.5)),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                    ),
                  ),
                  const SizedBox(width: 16),

                  // Import option buttons
                  Expanded(
                    child: Row(
                      children: [
                        Expanded(
                          child: ElevatedButton.icon(
                            onPressed: () => _pickImage(ImageSource.gallery),
                            icon: const Icon(Icons.photo_library_rounded, size: 18),
                            label: const Text("Gallery"),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.white.withOpacity(0.05),
                              foregroundColor: Colors.white70,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10),
                                side: BorderSide(color: Colors.white.withOpacity(0.1)),
                              ),
                              padding: const EdgeInsets.symmetric(vertical: 14),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: ElevatedButton.icon(
                            onPressed: () => _pickImage(ImageSource.camera),
                            icon: const Icon(Icons.camera_alt_rounded, size: 18),
                            label: const Text("Camera"),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.white.withOpacity(0.05),
                              foregroundColor: Colors.white70,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10),
                                side: BorderSide(color: Colors.white.withOpacity(0.1)),
                              ),
                              padding: const EdgeInsets.symmetric(vertical: 14),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  /// Mode tab item generator
  Widget _buildModeTab(String label, String value) {
    final isSelected = _filterMode == value;

    return Expanded(
      child: GestureDetector(
        onTap: () {
          if (_filterMode != value) {
            setState(() {
              _filterMode = value;
            });
            _processImage();
          }
        },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
            color: isSelected ? Colors.indigo.shade600 : Colors.transparent,
            borderRadius: BorderRadius.circular(9),
            boxShadow: isSelected
                ? [
                    BoxShadow(
                      color: Colors.indigo.withOpacity(0.4),
                      blurRadius: 8,
                      offset: const Offset(0, 2),
                    ),
                  ]
                : null,
          ),
          child: Text(
            label,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: isSelected ? Colors.white : Colors.grey.shade400,
              fontSize: 11.5,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
      ),
    );
  }

  /// Custom slider widget builder
  Widget _buildSliderRow({
    required String label,
    required double value,
    required double min,
    required double max,
    required int divisions,
    required String displayValue,
    required ValueChanged<double> onChanged,
    required ValueChanged<double> onChangeEnd,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              label,
              style: const TextStyle(
                color: Colors.white70,
                fontSize: 13,
                fontWeight: FontWeight.bold,
              ),
            ),
            Text(
              displayValue,
              style: TextStyle(
                color: Colors.purple.shade300,
                fontSize: 13,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
        SliderTheme(
          data: SliderThemeData(
            activeTrackColor: Colors.indigo.shade500,
            inactiveTrackColor: Colors.white10,
            thumbColor: Colors.purple.shade400,
            overlayColor: Colors.purple.withOpacity(0.12),
            valueIndicatorColor: Colors.indigo.shade700,
            trackHeight: 3,
            thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 7),
            overlayShape: const RoundSliderOverlayShape(overlayRadius: 16),
          ),
          child: Slider(
            value: value,
            min: min,
            max: max,
            divisions: divisions,
            onChanged: onChanged,
            onChangeEnd: onChangeEnd,
          ),
        ),
      ],
    );
  }
}
