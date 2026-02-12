import 'package:flutter/material.dart';
import 'package:carousel_slider/carousel_slider.dart';
import '../../models/community_model.dart';
import '../../services/community_service.dart';
import 'package:zuno/services/post_service.dart';
import 'package:zuno/features/feed/models/post_model.dart';
import 'package:zuno/shared/post_card.dart';
import 'package:zuno/core/design/zuno_colors.dart';
import 'community_feed_screen.dart';

// Mood-based UI for Community section
enum Mood {
  Happy,
  Crazy,
  Calm,
  Focused,
}

class CommunityScreen extends StatefulWidget {
  final Function(Color, Color)? onMoodChanged;
  
  const CommunityScreen({super.key, this.onMoodChanged});

  @override
  State<CommunityScreen> createState() => _CommunityScreenState();
}

class _CommunityScreenState extends State<CommunityScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  final service = CommunityService();
  final PostService _postService = PostService();

  // Mood feature
  Mood _currentMood = Mood.Happy;
  List<PostModel> _reels = [];
  bool _reelsLoading = false;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _loadReels();
    // Notify parent of initial mood colors
    WidgetsBinding.instance.addPostFrameCallback((_) {
      // Use primary color for both or just primary
      widget.onMoodChanged?.call(_moodPrimaryColor(_currentMood), _moodPrimaryColor(_currentMood));
    });
  }

  // ─────────────────────────
  // MOOD & CONTENT
  // ─────────────────────────
  String _moodLabel(Mood m) {
    switch (m) {
      case Mood.Happy:
        return 'Happy';
      case Mood.Crazy:
        return 'Crazy';
      case Mood.Calm:
        return 'Calm';
      case Mood.Focused:
        return 'Focused';
    }
  }

  LinearGradient _moodGradient(Mood m) {
    switch (m) {
      case Mood.Happy:
        return const LinearGradient(colors: [Color(0xFFFFD54F), Color(0xFFFFB300)], begin: Alignment.topLeft, end: Alignment.bottomRight);
      case Mood.Crazy:
        return const LinearGradient(colors: [Color(0xFFFF5252), Color(0xFFFF1744)], begin: Alignment.topLeft, end: Alignment.bottomRight);
      case Mood.Calm:
        return const LinearGradient(colors: [Color(0xFF81C784), Color(0xFF43A047)], begin: Alignment.topLeft, end: Alignment.bottomRight);
      case Mood.Focused:
        return const LinearGradient(colors: [Color(0xFF64B5F6), Color(0xFF1E88E5)], begin: Alignment.topLeft, end: Alignment.bottomRight);
    }
  }

  Color _moodPrimaryColor(Mood m) {
    switch (m) {
      case Mood.Happy:
        return const Color(0xFFFFB300);
      case Mood.Crazy:
        return const Color(0xFFFF1744);
      case Mood.Calm:
        return const Color(0xFF43A047);
      case Mood.Focused:
        return const Color(0xFF1E88E5);
    }
  }

  Future<void> _loadReels() async {
    setState(() { _reelsLoading = true; });
    final reels = await _postService.fetchReelsPaged(limit: 6, offset: 0, mood: _moodLabel(_currentMood));
    setState(() {
      _reels = reels;
      _reelsLoading = false;
    });
  }

  Widget _buildMoodSelector() {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(40),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.3),
          width: 1,
        ),
      ),
      child: Row(
        children: Mood.values.map((m) {
          final selected = _currentMood == m;
          return Expanded(
            child: GestureDetector(
              onTap: () {
                setState(() {
                  _currentMood = m;
                });
                // Notify parent of color change
                widget.onMoodChanged?.call(_moodPrimaryColor(m), _moodPrimaryColor(m)); // Secondary unused now for simplicity
                _loadReels(); // Reload reels for new mood
              },
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 300),
                curve: Curves.easeInOut,
                padding: const EdgeInsets.symmetric(vertical: 12),
                margin: const EdgeInsets.symmetric(horizontal: 2),
                decoration: BoxDecoration(
                  gradient: selected ? _moodGradient(m) : null,
                  color: selected ? null : Colors.transparent,
                  borderRadius: BorderRadius.circular(26),
                  boxShadow: selected
                      ? [
                          BoxShadow(
                            color: _moodPrimaryColor(m).withValues(alpha: 0.4),
                            blurRadius: 12,
                            spreadRadius: 0,
                          ),
                        ]
                      : null,
                ),
                child: Text(
                  _moodLabel(m),
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: selected ? Colors.white : Colors.white.withValues(alpha: 0.8),
                    fontWeight: selected ? FontWeight.bold : FontWeight.w500,
                    fontSize: 13,
                    letterSpacing: 0.3,
                  ),
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildReelsCarousel() {
    if (_reelsLoading) {
      return Container(
        height: 200,
        margin: const EdgeInsets.symmetric(horizontal: 16),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(20),
        ),
        child: const Center(
          child: CircularProgressIndicator(color: Colors.white),
        ),
      );
    }
    if (_reels.isEmpty) {
      return Container(
        height: 200,
        margin: const EdgeInsets.symmetric(horizontal: 16),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Center(
          child: Text(
            'No reels yet',
            style: TextStyle(color: Colors.white.withValues(alpha: 0.8)),
          ),
        ),
      );
    }
    return SizedBox(
      height: 220,
      child: CarouselSlider(
        options: CarouselOptions(
          height: 220,
          enlargeCenterPage: true,
          viewportFraction: 0.85,
          autoPlay: false,
          enableInfiniteScroll: true,
        ),
        items: _reels.map((r) {
          return Container(
            margin: const EdgeInsets.symmetric(horizontal: 6),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(20),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.2),
                  blurRadius: 15,
                  offset: const Offset(0, 5),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(20),
              child: PostCard(post: r),
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _communityListWrapper() {
    // Keeps existing structure for Explore/Joined lists
    return Expanded(
      child: TabBarView(
        controller: _tabController,
        children: [
          _communityList(service.fetchExploreCommunities(), joinable: true),
          _communityList(service.fetchJoinedCommunities()),
        ],
      ),
    );
  }

  Widget _communityList(Future<List<Community>> future, {bool joinable = false}) {
    return FutureBuilder<List<Community>>(
      future: future,
      builder: (context, snapshot) {
        if (!snapshot.hasData) {
          return Center(
            child: CircularProgressIndicator(
              color: Colors.white.withValues(alpha: 0.8),
            ),
          );
        }

        final communities = snapshot.data!;
        if (communities.isEmpty) {
          return Center(
            child: Text(
              "Nothing here yet",
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.8),
                fontSize: 16,
              ),
            ),
          );
        }

        return ListView.builder(
          padding: const EdgeInsets.all(16),
          itemCount: communities.length,
          itemBuilder: (context, index) {
            final c = communities[index];
            return Container(
              margin: const EdgeInsets.only(bottom: 12),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.2),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: Colors.white.withValues(alpha: 0.2),
                  width: 1,
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.1),
                    blurRadius: 10,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: ListTile(
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => CommunityFeedScreen(community: c),
                    ),
                  );
                },
                contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                leading: Container(
                  width: 50,
                  height: 50,
                  decoration: BoxDecoration(
                    gradient: _moodGradient(_currentMood),
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: _moodPrimaryColor(_currentMood).withValues(alpha: 0.3),
                        blurRadius: 8,
                        spreadRadius: 0,
                      ),
                    ],
                  ),
                  child: const Icon(Icons.groups, color: Colors.white, size: 24),
                ),
                title: Text(
                  c.name,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w600,
                    fontSize: 16,
                  ),
                ),
                subtitle: Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Row(
                    children: [
                      Icon(
                        Icons.people_outline,
                        size: 14,
                        color: Colors.white.withValues(alpha: 0.7),
                      ),
                      const SizedBox(width: 4),
                      Text(
                        "${c.members} members",
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.7),
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),
                ),
                trailing: joinable
                    ? Container(
                        decoration: BoxDecoration(
                          gradient: _moodGradient(_currentMood),
                          borderRadius: BorderRadius.circular(20),
                          boxShadow: [
                            BoxShadow(
                              color: _moodPrimaryColor(_currentMood).withValues(alpha: 0.4),
                              blurRadius: 8,
                              spreadRadius: 0,
                            ),
                          ],
                        ),
                        child: Material(
                          color: Colors.transparent,
                          child: InkWell(
                            onTap: () async {
                              await service.joinCommunity(c.id);
                              setState(() {});
                            },
                            borderRadius: BorderRadius.circular(20),
                            child: const Padding(
                              padding: EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                              child: Text(
                                "Join",
                                style: TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 14,
                                ),
                              ),
                            ),
                          ),
                        ),
                      )
                    : Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: Colors.green.withValues(alpha: 0.2),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.check_circle,
                          color: Colors.green,
                          size: 24,
                        ),
                      ),
              ),
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        gradient: _moodGradient(_currentMood),
      ),
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Custom header
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.25),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: const Icon(
                      Icons.groups,
                      color: Colors.white,
                      size: 24,
                    ),
                  ),
                  const SizedBox(width: 12),
                  const Text(
                    "Community",
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 24,
                      fontWeight: FontWeight.bold,
                      letterSpacing: -0.5,
                    ),
                  ),
                ],
              ),
            ),
            
            // Mood selector
            _buildMoodSelector(),
            
            const SizedBox(height: 12),
            
            // Reels carousel
            _buildReelsCarousel(),
            
            const SizedBox(height: 16),
            
            // Tab bar
            Container(
              margin: const EdgeInsets.symmetric(horizontal: 16),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.2),
                borderRadius: BorderRadius.circular(30),
                border: Border.all(
                  color: Colors.white.withValues(alpha: 0.3),
                  width: 1,
                ),
              ),
              child: TabBar(
                controller: _tabController,
                indicator: BoxDecoration(
                  gradient: _moodGradient(_currentMood),
                  borderRadius: BorderRadius.circular(30),
                  boxShadow: [
                    BoxShadow(
                      color: _moodPrimaryColor(_currentMood).withValues(alpha: 0.3),
                      blurRadius: 8,
                      spreadRadius: 0,
                    ),
                  ],
                ),
                indicatorSize: TabBarIndicatorSize.tab,
                dividerColor: Colors.transparent,
                labelColor: Colors.white,
                unselectedLabelColor: Colors.white.withValues(alpha: 0.7),
                labelStyle: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 14,
                ),
                unselectedLabelStyle: const TextStyle(
                  fontWeight: FontWeight.w500,
                  fontSize: 14,
                ),
                tabs: const [
                  Tab(text: "Explore"),
                  Tab(text: "Joined"),
                ],
              ),
            ),
            
            const SizedBox(height: 12),
            
            // Main lists
            Expanded(
              child: TabBarView(
                controller: _tabController,
                children: [
                  _communityList(service.fetchExploreCommunities(), joinable: true),
                  _communityList(service.fetchJoinedCommunities()),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
