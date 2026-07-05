import 'package:flutter/material.dart';

class DicomInteractiveViewer extends StatefulWidget {
  final String imageUrl;
  final VoidCallback? onAnnotationAdded;

  const DicomInteractiveViewer({
    super.key,
    required this.imageUrl,
    this.onAnnotationAdded,
  });

  @override
  State<DicomInteractiveViewer> createState() => _DicomInteractiveViewerState();
}

class _DicomInteractiveViewerState extends State<DicomInteractiveViewer> {
  final TransformationController _transformationController =
      TransformationController();
  double _windowLevel = 0.5;
  double _windowWidth = 1.0;

  void _resetView() {
    _transformationController.value = Matrix4.identity();
    setState(() {
      _windowLevel = 0.5;
      _windowWidth = 1.0;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Expanded(
          child: InteractiveViewer(
            transformationController: _transformationController,
            boundaryMargin: const EdgeInsets.all(20),
            minScale: 0.5,
            maxScale: 5.0,
            panEnabled: true,
            scaleEnabled: true,
            child: ColorFiltered(
              colorFilter: ColorFilter.matrix(_buildColorMatrix()),
              child: Image.network(
                widget.imageUrl,
                fit: BoxFit.contain,
                loadingBuilder: (context, child, loadingProgress) {
                  if (loadingProgress == null) return child;
                  return Center(
                    child: CircularProgressIndicator(
                      value: loadingProgress.expectedTotalBytes != null
                          ? loadingProgress.cumulativeBytesLoaded /
                              loadingProgress.expectedTotalBytes!
                          : null,
                    ),
                  );
                },
                errorBuilder: (context, error, stackTrace) {
                  return Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.broken_image, size: 64, color: Colors.grey),
                        SizedBox(height: 16),
                        Text('تعذر تحميل الصورة',
                            style: TextStyle(color: Colors.grey)),
                      ],
                    ),
                  );
                },
              ),
            ),
          ),
        ),
        Container(
          padding: const EdgeInsets.all(16),
          color: Colors.black87,
          child: SafeArea(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    _buildControlButton(
                      icon: Icons.zoom_in,
                      label: 'تكبير',
                      onTap: () => _transformationController.value *=
                          Matrix4.diagonal3Values(1.2, 1.2, 1),
                    ),
                    _buildControlButton(
                      icon: Icons.zoom_out,
                      label: 'تصغير',
                      onTap: () => _transformationController.value *=
                          Matrix4.diagonal3Values(0.8, 0.8, 1),
                    ),
                    _buildControlButton(
                      icon: Icons.refresh,
                      label: 'إعادة',
                      onTap: _resetView,
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        children: [
                          Text(
                            'السطوع',
                            style: TextStyle(color: Colors.white, fontSize: 12),
                          ),
                          Slider(
                            value: _windowLevel,
                            onChanged: (v) => setState(() => _windowLevel = v),
                            activeColor: Colors.blue,
                            inactiveColor: Colors.grey,
                          ),
                        ],
                      ),
                    ),
                    Expanded(
                      child: Column(
                        children: [
                          Text(
                            'التباين',
                            style: TextStyle(color: Colors.white, fontSize: 12),
                          ),
                          Slider(
                            value: _windowWidth,
                            onChanged: (v) => setState(() => _windowWidth = v),
                            activeColor: Colors.orange,
                            inactiveColor: Colors.grey,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildControlButton({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: Colors.white, size: 24),
          const SizedBox(height: 4),
          Text(
            label,
            style: TextStyle(color: Colors.white, fontSize: 10),
          ),
        ],
      ),
    );
  }

  List<double> _buildColorMatrix() {
    final contrast = _windowWidth;
    final brightness = (_windowLevel - 0.5) * 255;

    return [
      contrast,
      0,
      0,
      0,
      brightness,
      0,
      contrast,
      0,
      0,
      brightness,
      0,
      0,
      contrast,
      0,
      brightness,
      0,
      0,
      0,
      1,
      0,
    ];
  }
}
