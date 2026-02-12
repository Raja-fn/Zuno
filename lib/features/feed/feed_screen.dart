import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:zuno/services/post_service.dart';
import 'package:zuno/shared/post_card.dart';
import 'package:zuno/features/post/post_compose_screen.dart';
import 'package:zuno/features/feed/models/post_model.dart';
import 'package:zuno/features/navigation/jaipur_updates_banner.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;
import 'package:flutter_tts/flutter_tts.dart';

class FeedScreen extends StatefulWidget {
  const FeedScreen({Key? key}) : super(key: key);

  @override
  State<FeedScreen> createState() => _FeedScreenState();
}

class _FeedScreenState extends State<FeedScreen> {
  // Post Stream
  late Stream<List<PostModel>> _postsStream;
  List<PostModel> _posts = [];
  bool _loading = false;
  int _offset = 0;
  final int _pageSize = 20;
  final ScrollController _scrollController = ScrollController();
  bool _showBanner = true;

  // Accessibility States
  bool _isDeafMode = false;
  late stt.SpeechToText _speech;
  bool _isListening = false;
  String _liveText = "Press microphone to start listening...";
  
  // Mute Mode States
  bool _isMuteMode = false;
  late FlutterTts _flutterTts;
  final TextEditingController _ttsController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _postsStream = PostService().streamPosts();
    _loadPosts(); // Initial load for pagination if needed, though stream handles realtime
    _scrollController.addListener(_onScroll);
    _speech = stt.SpeechToText();
    _flutterTts = FlutterTts();
    _initializeTts();
  }

  Future<void> _initializeTts() async {
    await _flutterTts.setLanguage("en-US");
    await _flutterTts.setSpeechRate(0.5);
    await _flutterTts.setVolume(1.0);
    await _flutterTts.setPitch(1.0);
  }

  @override
  void dispose() {
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    _ttsController.dispose();
    _speech.stop();
    super.dispose();
  }

  void _onScroll() {
    final currentOffset = _scrollController.offset;
    
    // Show banner when at top, hide when scrolled down
    if (currentOffset <= 50 && !_showBanner) {
      setState(() {
        _showBanner = true;
      });
    } else if (currentOffset > 100 && _showBanner) {
      setState(() {
        _showBanner = false;
      });
    }
  }

  Future<void> _loadPosts() async {
    // Pagination logic remains if needed for fetching older posts
    // But StreamBuilder handles the primary feed
    if (_loading) return;
    setState(() => _loading = true);
    
    try {
      final posts = await PostService().fetchPostsPaged(limit: _pageSize, offset: _offset);
      if (!mounted) return;
      
      // We don't necessarily update _posts here if we rely on stream
      // But if we're mixing stream and pagination, we need a strategy.
      // For now, let's let the stream be the source of truth for the latest
      // and this method effectively pre-fetches or back-fills if designed.
      // However, current PostService.streamPosts() likely just returns real-time list.
      
      setState(() {
        _posts = posts; // This might conflict with stream if not careful
        _offset += posts.length;
        _loading = false;
      });
    } catch (e) {
      debugPrint('Error loading posts: $e');
      if (!mounted) return;
      setState(() {
        _loading = false;
      });
    }
  }

  Future<void> _refresh() async {
    setState(() {
      _posts.clear();
      _offset = 0;
      // Re-initialize stream if necessary, though usually not needed for Supabase streams
      _postsStream = PostService().streamPosts(); 
    });
    await _loadPosts();
  }

  void _listen() async {
    if (!_isListening) {
      bool available = await _speech.initialize(
        onStatus: (val) {
          if (mounted) {
             print('onStatus: $val');
             if (val == 'done' || val == 'notListening') {
               setState(() => _isListening = false);
             }
          }
        },
        onError: (val) {
           if (mounted) print('onError: $val');
        },
      );
      if (available) {
        setState(() => _isListening = true);
        _speech.listen(
          onResult: (val) => setState(() {
            _liveText = val.recognizedWords;
          }),
        );
      }
    } else {
      setState(() => _isListening = false);
      _speech.stop();
    }
  }

  void _showAccessibilityOptions(BuildContext context) {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(16.0),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 40,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: 20),
                  decoration: BoxDecoration(
                    color: Colors.grey[300],
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                Text(
                  'Accessibility Features',
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 24),
                ListTile(
                  leading: Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: _isDeafMode ? Colors.green.withOpacity(0.1) : Theme.of(context).primaryColor.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Icon(Icons.hearing_disabled, color: _isDeafMode ? Colors.green : Theme.of(context).primaryColor),
                  ),
                  title: const Text('For Deaf People'),
                  subtitle: Text(_isDeafMode ? 'Deaf Mode Active' : 'Visual cues and captioning assistance'),
                  trailing: _isDeafMode ? const Icon(Icons.check_circle, color: Colors.green) : null,
                  onTap: () {
                    Navigator.pop(context);
                    setState(() {
                      _isDeafMode = !_isDeafMode;
                      if (!_isDeafMode) {
                        _speech.stop();
                        _isListening = false;
                      }
                    });
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text(_isDeafMode ? 'Deaf Mode Activated' : 'Deaf Mode Deactivated')),
                    );
                  },
                ),
                const SizedBox(height: 12),
                ListTile(
                  leading: Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: _isMuteMode ? Colors.blue.withOpacity(0.1) : Theme.of(context).primaryColor.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Icon(Icons.mic_off, color: _isMuteMode ? Colors.blue : Theme.of(context).primaryColor),
                  ),
                  title: const Text('For Mute People'),
                  subtitle: Text(_isMuteMode ? 'Mute Mode Active' : 'Text-to-speech and quick responses'),
                  trailing: _isMuteMode ? const Icon(Icons.check_circle, color: Colors.blue) : null,
                  onTap: () {
                    Navigator.pop(context);
                    setState(() {
                      _isMuteMode = !_isMuteMode;
                      if (!_isMuteMode) {
                        _flutterTts.stop();
                      }
                    });
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text(_isMuteMode ? 'Mute Mode Activated' : 'Mute Mode Deactivated')),
                    );
                  },
                ),
                const SizedBox(height: 16),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        toolbarHeight: 50, // Reduced height to move header up
        leading: IconButton(
          icon: Icon(
            _isMuteMode 
              ? Icons.mic_off 
              : _isDeafMode 
                ? Icons.hearing_disabled 
                : Icons.accessibility_new_rounded,
            color: _isMuteMode 
              ? Colors.blue 
              : _isDeafMode 
                ? Colors.green 
                : null,
          ),
          tooltip: 'Accessibility',
          onPressed: () => _showAccessibilityOptions(context),
        ),
        title: Text(
          'Zuno',
          style: GoogleFonts.pacifico(
            fontSize: 28,
            // Removed color to use default theme color
          ),
        ),
        centerTitle: true,
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        elevation: 0,
      ),
      body: Stack(
        children: [
          StreamBuilder<List<PostModel>>(
            stream: _postsStream, // Use initialized stream
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting && _posts.isEmpty) {
                return const Center(child: CircularProgressIndicator());
              }
              
              if (snapshot.hasError) {
                return Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(Icons.error_outline, size: 48, color: Colors.red),
                      const SizedBox(height: 16),
                      Text('Error loading posts: ${snapshot.error}'),
                      TextButton(
                        onPressed: () => setState(() {
                           _postsStream = PostService().streamPosts();
                        }),
                        child: const Text('Retry'),
                      ),
                    ],
                  ),
                );
              }

              final posts = snapshot.data ?? _posts; // Fallback to loaded posts if stream empty? Or just data.
              
              return RefreshIndicator(
                onRefresh: _refresh,
                child: CustomScrollView(
                  controller: _scrollController,
                  slivers: [
                    SliverToBoxAdapter(
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 300),
                        curve: Curves.easeInOut,
                        height: _showBanner ? 220 : 0,
                        child: _showBanner
                            ? const JaipurUpdatesBanner()
                            : const SizedBox.shrink(),
                      ),
                    ),
                    if (posts.isEmpty && snapshot.connectionState != ConnectionState.waiting)
                      SliverFillRemaining(
                        child: Center(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(Icons.feed_outlined, size: 64, color: Colors.grey.shade300),
                              const SizedBox(height: 16),
                              Text(
                                'No posts yet',
                                style: TextStyle(color: Colors.grey.shade600, fontSize: 16),
                              ),
                            ],
                          ),
                        ),
                      )
                    else
                      SliverPadding(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        sliver: SliverList(
                          delegate: SliverChildBuilderDelegate(
                            (context, index) => PostCard(post: posts[index]),
                            childCount: posts.length,
                          ),
                        ),
                      ),
                    const SliverToBoxAdapter(child: SizedBox(height: 80)),
                  ],
                ),
              );
            }
          ),
          
          // Live Caption Overlay
          if (_isDeafMode)
            Positioned(
              bottom: 20,
              left: 20,
              right: 20,
              child: Card(
                elevation: 8,
                color: Colors.black87,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                child: Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Row(
                        children: [
                          Icon(
                            _isListening ? Icons.mic : Icons.mic_none,
                            color: _isListening ? Colors.redAccent : Colors.grey,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            "Live Captions",
                            style: GoogleFonts.inter(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const Spacer(),
                          IconButton(
                            icon: Icon(_isListening ? Icons.stop : Icons.play_arrow),
                            color: Colors.white,
                            onPressed: _listen,
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Container(
                        width: double.infinity,
                        constraints: const BoxConstraints(minHeight: 50, maxHeight: 150),
                        child: SingleChildScrollView(
                          reverse: true,
                          child: Text(
                            _liveText,
                            style: GoogleFonts.inter(
                              color: Colors.white70,
                              fontSize: 16,
                            ),
                            textAlign: TextAlign.center,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          
          // Text-to-Speech Overlay for Mute Mode
          if (_isMuteMode)
            Positioned(
              bottom: 20,
              left: 20,
              right: 20,
              child: Card(
                elevation: 8,
                color: Colors.blue.shade900,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                child: Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Row(
                        children: [
                          const Icon(Icons.volume_up, color: Colors.white),
                          const SizedBox(width: 8),
                          Text(
                            "Text-to-Speech",
                            style: GoogleFonts.inter(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      // Quick Response Buttons
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          _buildQuickResponseButton("Hello"),
                          _buildQuickResponseButton("Thank you"),
                          _buildQuickResponseButton("Yes"),
                          _buildQuickResponseButton("No"),
                          _buildQuickResponseButton("Help me"),
                          _buildQuickResponseButton("Excuse me"),
                        ],
                      ),
                      const SizedBox(height: 12),
                      // Custom Text Input
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: _ttsController,
                              style: const TextStyle(color: Colors.white),
                              decoration: InputDecoration(
                                hintText: "Type to speak...",
                                hintStyle: TextStyle(color: Colors.white.withOpacity(0.5)),
                                filled: true,
                                fillColor: Colors.white.withOpacity(0.1),
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(8),
                                  borderSide: BorderSide.none,
                                ),
                                contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          IconButton(
                            icon: const Icon(Icons.play_arrow, color: Colors.white),
                            onPressed: () {
                              if (_ttsController.text.isNotEmpty) {
                                _speak(_ttsController.text);
                              }
                            },
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildQuickResponseButton(String text) {
    return ElevatedButton(
      onPressed: () => _speak(text),
      style: ElevatedButton.styleFrom(
        backgroundColor: Colors.white.withOpacity(0.2),
        foregroundColor: Colors.white,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      ),
      child: Text(text, style: const TextStyle(fontSize: 12)),
    );
  }

  Future<void> _speak(String text) async {
    await _flutterTts.speak(text);
  }
}
