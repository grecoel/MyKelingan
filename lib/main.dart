import 'dart:io';
import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:path/path.dart' as path;
import 'package:flutter/services.dart';

// Variabel global kamera
late List<CameraDescription> _cameras;

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    _cameras = await availableCameras();
  } on CameraException catch (e) {
    debugPrint('Error: $e');
  }
  
  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: Brightness.light,
  ));

  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Kelingan', // Nama Baru
      theme: ThemeData(
        brightness: Brightness.dark,
        scaffoldBackgroundColor: const Color(0xFF121212),
        primaryColor: const Color(0xFFFFC107),
        useMaterial3: true,
        fontFamily: 'Roboto',
      ),
      debugShowCheckedModeBanner: false,
      home: const HomeScreen(),
    );
  }
}

// === 1. HALAMAN UTAMA (KELINGAN FEED) ===
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  List<Map<String, dynamic>> galleryData = [];

  void _addNewMemory(Map<String, dynamic> newMemory) {
    setState(() {
      galleryData.insert(0, newMemory);
    });
  }

  Future<void> _goToCamera() async {
    if (_cameras.isEmpty) return;

    final result = await Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => SquareCameraScreen(cameras: _cameras)),
    );

    if (result != null && result is XFile) {
      if (!mounted) return;
      
      final finalData = await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => PreviewScreen(imageFile: result),
        ),
      );

      if (finalData != null) {
        _addNewMemory(finalData);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Kelingan', style: TextStyle(fontWeight: FontWeight.w900, letterSpacing: 1.5)),
        centerTitle: true,
        backgroundColor: Colors.transparent,
        elevation: 0,
      ),
      body: galleryData.isEmpty
          ? Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.camera_alt_outlined, size: 80, color: Colors.grey[800]),
                  const SizedBox(height: 16),
                  Text(
                    'Simpan momen di Kelingan.',
                    style: TextStyle(color: Colors.grey[600], fontSize: 16),
                  ),
                ],
              ),
            )
          : ListView.builder(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 100),
              itemCount: galleryData.length,
              itemBuilder: (context, index) {
                final item = galleryData[index];
                return MemoryCard(
                  imageFile: item['file'],
                  caption: item['caption'],
                  timestamp: item['timestamp'],
                );
              },
            ),
      floatingActionButton: SizedBox(
        width: 70,
        height: 70,
        child: FloatingActionButton(
          onPressed: _goToCamera,
          backgroundColor: const Color(0xFFFFC107),
          elevation: 0,
          shape: const CircleBorder(),
          child: const Icon(Icons.camera_alt, color: Colors.black, size: 32),
        ),
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.centerFloat,
    );
  }
}

class MemoryCard extends StatelessWidget {
  final File imageFile;
  final String caption;
  final String timestamp;

  const MemoryCard({
    super.key,
    required this.imageFile,
    required this.caption,
    required this.timestamp,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 24),
      decoration: BoxDecoration(
        color: const Color(0xFF1E1E1E),
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.3),
            blurRadius: 15,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.all(12.0),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(20),
              child: AspectRatio(
                aspectRatio: 1,
                child: Image.file(imageFile, fit: BoxFit.cover),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (caption.isNotEmpty) ...[
                  Text(
                    caption,
                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600, height: 1.4),
                  ),
                  const SizedBox(height: 8),
                ],
                Row(
                  children: [
                    const Icon(Icons.access_time, size: 14, color: Colors.grey),
                    const SizedBox(width: 4),
                    Text(timestamp, style: const TextStyle(color: Colors.grey, fontSize: 12)),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// === 2. HALAMAN KAMERA DENGAN ZOOM BUTTONS ===
class SquareCameraScreen extends StatefulWidget {
  final List<CameraDescription> cameras;
  const SquareCameraScreen({super.key, required this.cameras});

  @override
  State<SquareCameraScreen> createState() => _SquareCameraScreenState();
}

class _SquareCameraScreenState extends State<SquareCameraScreen> {
  late CameraController _controller;
  late Future<void> _initFuture;
  int _selectedCameraIndex = 0;
  
  // Variabel ZOOM
  double _minAvailableZoom = 1.0;
  double _maxAvailableZoom = 1.0;
  double _currentScale = 1.0;
  double _baseScale = 1.0;

  @override
  void initState() {
    super.initState();
    _initCamera(_selectedCameraIndex);
  }

  void _initCamera(int index) {
    _controller = CameraController(
      widget.cameras[index], 
      ResolutionPreset.high,
      enableAudio: false,
    );
    
    _initFuture = _controller.initialize().then((_) async {
      // Ambil kemampuan Zoom HP
      _maxAvailableZoom = await _controller.getMaxZoomLevel();
      _minAvailableZoom = await _controller.getMinZoomLevel();
      setState(() {
        // Reset zoom ke 1.0 atau minimal yang tersedia
        _currentScale = 1.0.clamp(_minAvailableZoom, _maxAvailableZoom);
      });
    });
  }

  // Fungsi helper untuk mengatur zoom secara aman
  Future<void> _setZoom(double zoomValue) async {
    // Pastikan nilai zoom tidak melebihi batas kemampuan HP
    // Contoh: Jika HP cuma bisa 1x - 5x, maka request 0.5x akan otomatis jadi 1x
    double safeZoom = zoomValue.clamp(_minAvailableZoom, _maxAvailableZoom);
    
    await _controller.setZoomLevel(safeZoom);
    setState(() {
      _currentScale = safeZoom;
    });
  }

  void _switchCamera() {
    if (widget.cameras.length > 1) {
      setState(() {
        _selectedCameraIndex = (_selectedCameraIndex + 1) % widget.cameras.length;
        _initCamera(_selectedCameraIndex);
      });
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _snapPicture() async {
    try {
      await _initFuture;
      final image = await _controller.takePicture();
      if (!mounted) return;
      Navigator.pop(context, image);
    } catch (e) {
      debugPrint("Error snap: $e");
    }
  }

  // Widget Tombol Zoom Kecil
  Widget _zoomButton(double zoomLevel, String label) {
    // Cek apakah tombol ini sedang aktif (berdasarkan level zoom sekarang)
    bool isSelected = (_currentScale - zoomLevel).abs() < 0.1;

    return GestureDetector(
      onTap: () => _setZoom(zoomLevel),
      child: Container(
        width: 40,
        height: 40,
        margin: const EdgeInsets.symmetric(horizontal: 8),
        decoration: BoxDecoration(
          color: isSelected ? const Color(0xFFFFC107) : Colors.black54, // Kuning jika aktif
          shape: BoxShape.circle,
          border: Border.all(color: Colors.white, width: 1),
        ),
        child: Center(
          child: Text(
            label,
            style: TextStyle(
              color: isSelected ? Colors.black : Colors.white,
              fontWeight: FontWeight.bold,
              fontSize: 12,
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final double size = MediaQuery.of(context).size.width;

    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        child: Column(
          children: [
            // Header
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  IconButton(
                    icon: const Icon(Icons.close, color: Colors.white, size: 30),
                    onPressed: () => Navigator.pop(context),
                  ),
                  const Text("Kelingan Cam", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
                  const SizedBox(width: 48),
                ],
              ),
            ),
            
            const Spacer(),
            
            // AREA KAMERA + PINCH ZOOM
            Center(
              child: Container(
                width: size - 32,
                height: size - 32,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(32),
                  border: Border.all(color: Colors.white.withOpacity(0.2), width: 1),
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(30),
                  child: FutureBuilder<void>(
                    future: _initFuture,
                    builder: (context, snapshot) {
                      if (snapshot.connectionState == ConnectionState.done) {
                        return GestureDetector(
                          onScaleStart: (details) {
                            _baseScale = _currentScale;
                          },
                          onScaleUpdate: (details) {
                            double newScale = _baseScale * details.scale;
                            _setZoom(newScale); // Panggil fungsi zoom aman
                          },
                          child: OverflowBox(
                            maxHeight: double.infinity,
                            maxWidth: double.infinity,
                            alignment: Alignment.center,
                            child: FittedBox(
                              fit: BoxFit.cover,
                              child: SizedBox(
                                width: size,
                                height: size * _controller.value.aspectRatio,
                                child: CameraPreview(_controller),
                              ),
                            ),
                          ),
                        );
                      }
                      return const Center(child: CircularProgressIndicator(color: Colors.amber));
                    },
                  ),
                ),
              ),
            ),
            
            const Spacer(),

            // === TOMBOL ZOOM (0.5x, 1x, 2x) ===
            Padding(
              padding: const EdgeInsets.only(bottom: 20),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  // Tombol 0.5x
                  _zoomButton(0.5, "0.5x"),
                  // Tombol 1x
                  _zoomButton(1.0, "1x"),
                  // Tombol 2x
                  _zoomButton(2.0, "2x"),
                ],
              ),
            ),
            
            // CONTROLS (Shutter & Flip)
            Padding(
              padding: const EdgeInsets.only(bottom: 40, left: 40, right: 40),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  const SizedBox(width: 40),
                  // Shutter Button
                  GestureDetector(
                    onTap: _snapPicture,
                    child: Container(
                      width: 80,
                      height: 80,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.white, width: 4),
                      ),
                      padding: const EdgeInsets.all(4),
                      child: Container(
                        decoration: const BoxDecoration(
                          color: Colors.white,
                          shape: BoxShape.circle,
                        ),
                      ),
                    ),
                  ),
                  // Flip Camera
                  IconButton(
                    onPressed: _switchCamera,
                    icon: const Icon(Icons.flip_camera_ios, color: Colors.white, size: 30),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// === 3. HALAMAN PREVIEW ===
class PreviewScreen extends StatefulWidget {
  final XFile imageFile;
  const PreviewScreen({super.key, required this.imageFile});

  @override
  State<PreviewScreen> createState() => _PreviewScreenState();
}

class _PreviewScreenState extends State<PreviewScreen> {
  final TextEditingController _captionController = TextEditingController();

  Future<void> _saveMemory() async {
    final directory = await getApplicationDocumentsDirectory();
    final String fileName = '${DateTime.now().millisecondsSinceEpoch}.jpg';
    final String newPath = path.join(directory.path, fileName);
    
    final File savedImage = await File(widget.imageFile.path).copy(newPath);

    final DateTime now = DateTime.now();
    String timestamp = "${now.day}/${now.month}/${now.year} • ${now.hour}:${now.minute.toString().padLeft(2,'0')}";

    final Map<String, dynamic> memoryData = {
      'file': savedImage,
      'caption': _captionController.text,
      'timestamp': timestamp,
    };

    if (mounted) {
      Navigator.pop(context, memoryData);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Tulis Cerita'),
        centerTitle: true,
        backgroundColor: Colors.transparent,
        elevation: 0,
        actions: [
          TextButton(
            onPressed: _saveMemory,
            child: const Text("SIMPAN", style: TextStyle(color: Color(0xFFFFC107), fontWeight: FontWeight.bold, fontSize: 16)),
          )
        ],
      ),
      body: SingleChildScrollView(
        child: Column(
          children: [
            const SizedBox(height: 20),
            Center(
              child: Container(
                width: MediaQuery.of(context).size.width - 40,
                height: MediaQuery.of(context).size.width - 40,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(24),
                  image: DecorationImage(
                    image: FileImage(File(widget.imageFile.path)),
                    fit: BoxFit.cover,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 24),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: TextField(
                controller: _captionController,
                autofocus: true,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 18),
                decoration: InputDecoration(
                  hintText: "Ceritakan momen ini...",
                  hintStyle: TextStyle(color: Colors.grey[600]),
                  border: InputBorder.none,
                ),
                maxLines: 3,
              ),
            ),
          ],
        ),
      ),
    );
  }
}