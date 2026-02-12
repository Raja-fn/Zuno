import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:zuno/services/post_service.dart';
import 'package:zuno/services/storage_service.dart';
import 'package:geolocator/geolocator.dart';
import 'package:geocoding/geocoding.dart';
import 'package:image_cropper/image_cropper.dart';
import 'package:video_player/video_player.dart';
import 'package:zuno/features/post/music_selection_screen.dart';
class PostComposeScreen extends StatefulWidget {
  const PostComposeScreen({Key? key}) : super(key: key);

  @override
  State<PostComposeScreen> createState() => _PostComposeScreenState();
}

class _PostComposeScreenState extends State<PostComposeScreen> with SingleTickerProviderStateMixin {
  late TabController _tabController;
  final _captionCtrl = TextEditingController();
  final _storageService = StorageService();
  final _picker = ImagePicker();
  
  // State for new features
  String? _locationName;
  bool _gettingLocation = false;
  MusicTrack? _selectedMusic;

  // Restore previous variables that were lost
  bool _publishing = false;
  File? _selectedImage;
  File? _selectedVideo;
  VideoPlayerController? _videoPreviewController;
  bool _isReel = false;
  String? _selectedMood;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _isReel = _tabController.index == 0; // Correctly initialize based on starting tab
    _tabController.addListener(() {
      if (!mounted) return;
      setState(() {
        _isReel = _tabController.index == 0;
        debugPrint('Tab switched. isReel: $_isReel');
        // Clear selection when switching tabs to avoid confusion
        if (_isReel) {
          _selectedImage = null;
        } else {
          _selectedVideo = null;
          _disposeVideoPreview();
        }
      });
    });
  }

  void _disposeVideoPreview() {
    _videoPreviewController?.dispose();
    _videoPreviewController = null;
  }

  Future<void> _cropImage() async {
    if (_selectedImage == null) return;
    
    try {
      final croppedFile = await ImageCropper().cropImage(
        sourcePath: _selectedImage!.path,
        uiSettings: [
           AndroidUiSettings(
            toolbarTitle: 'Crop Image',
            toolbarColor: Colors.black,
            toolbarWidgetColor: Colors.white,
            initAspectRatio: CropAspectRatioPreset.original,
            lockAspectRatio: false,
          ),
          IOSUiSettings(
            title: 'Crop Image',
          ),
        ],
      );
      
      if (croppedFile != null) {
        setState(() {
          _selectedImage = File(croppedFile.path);
        });
      }
    } catch (e) {
      debugPrint('Error cropping image: $e');
    }
  }

  Future<void> _getCurrentLocation() async {
    setState(() => _gettingLocation = true);
    try {
      // Check permission
      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
        if (permission == LocationPermission.denied) {
           throw 'Location permission denied';
        }
      }
      
      if (permission == LocationPermission.deniedForever) {
        throw 'Location permission disabled forever';
      }

      final position = await Geolocator.getCurrentPosition();
      final placemarks = await placemarkFromCoordinates(position.latitude, position.longitude);
      
      if (placemarks.isNotEmpty) {
        final place = placemarks.first;
        setState(() {
          _locationName = '${place.locality}, ${place.country}';
        });
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not get location: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _gettingLocation = false);
    }
  }

  @override
  void dispose() {
    _tabController.dispose();
    _captionCtrl.dispose();
    _disposeVideoPreview();
    super.dispose();
  }

  Future<void> _pickFromGallery() async {
    try {
      if (_isReel) {
        debugPrint('Picking video for reel...');
        // Pick video for reel
        final video = await _picker.pickVideo(source: ImageSource.gallery);
        if (video != null) {
          _disposeVideoPreview();
          final videoFile = File(video.path);
          _videoPreviewController = VideoPlayerController.file(videoFile);
          await _videoPreviewController!.initialize();
          await _videoPreviewController!.setLooping(true);
          await _videoPreviewController!.play();
          
          setState(() {
            _selectedVideo = videoFile;
          });
          debugPrint('Video picked and preview started: ${video.path}');
        }
      } else {
        debugPrint('Picking image for post...');
        // Pick image for photo
        final image = await _picker.pickImage(source: ImageSource.gallery);
        if (image != null) {
          setState(() {
            _selectedImage = File(image.path);
          });
          debugPrint('Image picked: ${image.path}');
        }
      }
    } catch (e) {
      debugPrint('Error picking file: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error picking file: $e')),
        );
      }
    }
  }

  Future<void> _publish() async {
    debugPrint('Starting publish process. isReel: $_isReel');
    // Validate selection
    if (_isReel && _selectedVideo == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please select a video for your reel')),
      );
      return;
    }
    
    if (!_isReel && _selectedImage == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please select a photo')),
      );
      return;
    }

    setState(() => _publishing = true);
    
    try {
      String? imageUrl;
      String? videoUrl;

      if (_isReel && _selectedVideo != null) {
        debugPrint('Uploading reel video: ${_selectedVideo!.path}');
        // Upload video
        videoUrl = await _storageService.uploadPostVideo(_selectedVideo!);
        debugPrint('Video uploaded successfully: $videoUrl');
      } else if (!_isReel && _selectedImage != null) {
        debugPrint('Uploading image: ${_selectedImage!.path}');
        // Upload image
        imageUrl = await _storageService.uploadPostImage(_selectedImage!);
        debugPrint('Image uploaded successfully: $imageUrl');
      }

      debugPrint('Creating post in database...');
      await PostService().createPostSimple(
        caption: _captionCtrl.text.trim(),
        imageUrl: imageUrl,
        videoUrl: videoUrl,
        mood: _isReel ? _selectedMood : null,
      );
      debugPrint('Post created successfully!');

      if (!mounted) return;
      
      Navigator.pop(context, true); // Return true to indicate success
      
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Post published successfully!')),
        );
      }
    } catch (e) {
      debugPrint('Publish failed with error: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Publish failed: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _publishing = false);
    }
  }

  Future<void> _selectMusic() async {
    final result = await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const MusicSelectionScreen()),
    );
    
    if (result != null && result is MusicTrack) {
      setState(() {
        _selectedMusic = result;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    // ... (app bar code remains same) ...
    // Determine primary color based on mood if selected, else default
    Color accentColor = Colors.blueAccent;
    if (_selectedMood != null) {
      if (_selectedMood == 'Happy') accentColor = const Color(0xFFFFB300);
      else if (_selectedMood == 'Crazy') accentColor = const Color(0xFFFF1744);
      else if (_selectedMood == 'Calm') accentColor = const Color(0xFF43A047);
      else if (_selectedMood == 'Focused') accentColor = const Color(0xFF1E88E5);
    }

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        // ... (app bar properties) ...
        backgroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.close, color: Colors.black87),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text(
          'New Post',
          style: TextStyle(
            color: Colors.black,
            fontWeight: FontWeight.bold,
            fontSize: 18,
          ),
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            child: ElevatedButton(
              onPressed: _publishing ? null : _publish,
              style: ElevatedButton.styleFrom(
                backgroundColor: accentColor,
                elevation: 0,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                padding: const EdgeInsets.symmetric(horizontal: 20),
              ),
              child: _publishing
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                    )
                  : const Text(
                      'Share',
                      style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                    ),
            ),
          ),
        ],
        bottom: TabBar(
          controller: _tabController,
          labelColor: Colors.black,
          unselectedLabelColor: Colors.grey,
          indicatorColor: accentColor,
          indicatorWeight: 3,
          labelStyle: const TextStyle(fontWeight: FontWeight.bold),
          tabs: const [
            Tab(text: 'REEL'),
            Tab(text: 'POST'),
          ],
        ),
      ),
      body: SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        child: Column(
          children: [
            // Media Selection Area
            GestureDetector(
              onTap: _pickFromGallery,
              child: AspectRatio(
                aspectRatio: _isReel ? 9 / 16 : 1,
                child: Container(
                  width: double.infinity,
                  color: Colors.grey.shade50,
                  child: _isReel
                      ? _selectedVideo == null
                          ? _buildEmptyState('Tap to select video', Icons.movie_creation_outlined, accentColor)
                          : _buildVideoPreview()
                      : _selectedImage == null
                          ? _buildEmptyState('Tap to select photo', Icons.add_photo_alternate_outlined, accentColor)
                          : _buildImagePreviewWithCrop(),
                ),
              ),
            ),
            
            Padding(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Caption Input
                  // ... (caption input code) ...
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const CircleAvatar(
                        radius: 16,
                        backgroundColor: Colors.grey,
                        child: Icon(Icons.person, color: Colors.white, size: 20),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: TextField(
                          controller: _captionCtrl,
                          maxLines: null,
                          keyboardType: TextInputType.multiline,
                          decoration: const InputDecoration(
                            hintText: 'Write a caption...',
                            border: InputBorder.none,
                            hintStyle: TextStyle(color: Colors.grey),
                          ),
                          style: const TextStyle(fontSize: 16),
                        ),
                      ),
                    ],
                  ),

                  const Divider(height: 32),
                  
                  // Mood Selector (Only for Reels)
                  if (_isReel) ...[
                    Row(
                      children: [
                        Icon(Icons.mood, color: Colors.grey.shade700, size: 20),
                        const SizedBox(width: 8),
                        const Text(
                          'Vibe',
                          style: TextStyle(fontWeight: FontWeight.w600, fontSize: 16),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: ['Happy', 'Crazy', 'Calm', 'Focused'].map((mood) {
                          // ... (mood chip code) ...
                          final isSelected = _selectedMood == mood;
                          Color moodColor = Colors.grey;
                          if (mood == 'Happy') moodColor = const Color(0xFFFFB300);
                          else if (mood == 'Crazy') moodColor = const Color(0xFFFF1744);
                          else if (mood == 'Calm') moodColor = const Color(0xFF43A047);
                          else if (mood == 'Focused') moodColor = const Color(0xFF1E88E5);
                          
                          return Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: FilterChip(
                              label: Text(mood),
                              selected: isSelected,
                              onSelected: (selected) {
                                setState(() {
                                  _selectedMood = selected ? mood : null;
                                });
                              },
                              backgroundColor: Colors.white,
                              selectedColor: moodColor.withValues(alpha: 0.2),
                              checkmarkColor: moodColor,
                              labelStyle: TextStyle(
                                color: isSelected ? moodColor : Colors.black87,
                                fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(20),
                                side: BorderSide(
                                  color: isSelected ? moodColor : Colors.grey.shade300,
                                ),
                              ),
                              elevation: 0,
                              pressElevation: 0,
                            ),
                          );
                        }).toList(),
                      ),
                    ),
                    const Divider(height: 32),
                  ],

                  // Functional Options
                  _buildOptionTile(
                    icon: Icons.location_on_outlined, 
                    label: _locationName ?? 'Add Location',
                    color: _locationName != null ? Colors.blue : null,
                    isLoading: _gettingLocation,
                    onTap: _getCurrentLocation,
                  ),
                  _buildOptionTile(
                    icon: Icons.music_note_outlined, 
                    label: _selectedMusic != null ? '${_selectedMusic!.title} • ${_selectedMusic!.artist}' : 'Add Music',
                    color: _selectedMusic != null ? Colors.pink : null,
                    onTap: _selectMusic,
                  ),
                  _buildOptionTile(icon: Icons.person_add_outlined, label: 'Tag People', onTap: () {}),
                  _buildOptionTile(icon: Icons.settings, label: 'Advanced Settings', onTap: () {}),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
  
  // Updated option tile builder
  Widget _buildOptionTile({
    required IconData icon, 
    required String label, 
    VoidCallback? onTap,
    Color? color,
    bool isLoading = false,
  }) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Row(
          children: [
            if (isLoading)
              const SizedBox(width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 2))
            else
              Icon(icon, color: color ?? Colors.black87, size: 24),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                label,
                style: TextStyle(
                  fontSize: 16, 
                  fontWeight: color != null ? FontWeight.w600 : FontWeight.w400,
                  color: color ?? Colors.black87,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            if (color != null)
              IconButton(
                icon: const Icon(Icons.close, size: 18, color: Colors.grey),
                onPressed: () {
                  // Clear selection
                  if (icon == Icons.location_on_outlined) setState(() => _locationName = null);
                  if (icon == Icons.music_note_outlined) setState(() => _selectedMusic = null);
                },
              )
            else
              const Icon(Icons.chevron_right, color: Colors.grey),
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyState(String text, IconData icon, Color accentColor) {
    // ... (same as before) ...
    return Center(
      child: DottedBorderContainer(
        color: Colors.grey.shade300,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: accentColor.withValues(alpha: 0.1),
              ),
              child: Icon(icon, size: 40, color: accentColor),
            ),
            const SizedBox(height: 16),
            Text(
              text,
              style: TextStyle(
                color: Colors.grey.shade600,
                fontSize: 16,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildImagePreviewWithCrop() {
    return Stack(
      fit: StackFit.expand,
      children: [
        Image.file(
          _selectedImage!,
          fit: BoxFit.cover,
        ),
        // Overlay controls
         Positioned(
          bottom: 12,
          right: 12,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Crop Button
               GestureDetector(
                onTap: _cropImage,
                child: Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.7),
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white, width: 1.5),
                  ),
                  child: const Icon(Icons.crop, color: Colors.white, size: 18),
                ),
              ),
              const SizedBox(width: 12),
              // Change Button
              GestureDetector(
                onTap: _pickFromGallery,
                child: Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.7),
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white, width: 1.5),
                  ),
                  child: const Icon(Icons.edit, color: Colors.white, size: 18),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildVideoPreview() {
    if (_videoPreviewController == null || !_videoPreviewController!.value.isInitialized) {
       return Container(
        color: Colors.black,
        child: const Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              CircularProgressIndicator(color: Colors.white),
              SizedBox(height: 12),
              Text('Loading video...', style: TextStyle(color: Colors.white)),
            ],
          ),
        ),
      );
    }

    return Stack(
      fit: StackFit.expand,
      children: [
        Center(
          child: AspectRatio(
            aspectRatio: _videoPreviewController!.value.aspectRatio,
            child: VideoPlayer(_videoPreviewController!),
          ),
        ),
        // Gradient overlay for buttons
        Positioned.fill(
          child: Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Colors.black.withOpacity(0.3),
                  Colors.transparent,
                  Colors.transparent,
                  Colors.black.withOpacity(0.3),
                ],
              ),
            ),
          ),
        ),
        Positioned(
          bottom: 12,
          right: 12,
          child: GestureDetector(
            onTap: _pickFromGallery,
            child: Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.2),
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white.withOpacity(0.5)),
              ),
              child: const Icon(Icons.edit, color: Colors.white, size: 24),
            ),
          ),
        ),
        // Play/Pause indicator
        Center(
           child: IconButton(
             icon: Icon(
               _videoPreviewController!.value.isPlaying ? Icons.pause_circle_outline : Icons.play_circle_outline,
               size: 64,
               color: Colors.white.withOpacity(0.5),
             ),
             onPressed: () {
               setState(() {
                 _videoPreviewController!.value.isPlaying ? _videoPreviewController!.pause() : _videoPreviewController!.play();
               });
             },
           ),
        ),
      ],
    );
  }
}

// Helper for dashed border
class DottedBorderContainer extends StatelessWidget {
  final Widget child;
  final Color color;
  
  const DottedBorderContainer({super.key, required this.child, required this.color});

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: DottedPainter(color: color),
      child: Container(
        margin: const EdgeInsets.all(20),
        width: double.infinity,
        height: double.infinity,
        alignment: Alignment.center,
        child: child,
      ),
    );
  }
}

class DottedPainter extends CustomPainter {
  final Color color;
  const DottedPainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 2
      ..style = PaintingStyle.stroke;
      
    final dashWidth = 8.0;
    final dashSpace = 6.0;
    
    // Draw rect with dashed lines
    // Top
    double startX = 0;
    while (startX < size.width) {
      canvas.drawLine(Offset(startX, 0), Offset(startX + dashWidth, 0), paint);
      startX += dashWidth + dashSpace;
    }
    // Bottom
    startX = 0;
    while (startX < size.width) {
      canvas.drawLine(Offset(startX, size.height), Offset(startX + dashWidth, size.height), paint);
      startX += dashWidth + dashSpace;
    }
    // Left
    double startY = 0;
    while (startY < size.height) {
      canvas.drawLine(Offset(0, startY), Offset(0, startY + dashWidth), paint);
      startY += dashWidth + dashSpace;
    }
    // Right
    startY = 0;
    while (startY < size.height) {
      canvas.drawLine(Offset(size.width, startY), Offset(size.width, startY + dashWidth), paint);
      startY += dashWidth + dashSpace;
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
