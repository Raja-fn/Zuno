import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:zuno/models/profile_data.dart';

import '../chat/chat_screen.dart';
import '../profile/profile_screen.dart';
import '../../services/chat_service.dart';

class UserSearchScreen extends StatefulWidget {
  const UserSearchScreen({super.key});

  @override
  State<UserSearchScreen> createState() => _UserSearchScreenState();
}

class _UserSearchScreenState extends State<UserSearchScreen> {
  final _supabase = Supabase.instance.client;
  final _searchCtrl = TextEditingController();

  List<Map<String, dynamic>> _results = [];
  bool _loading = false;

  String get currentUserId => _supabase.auth.currentUser!.id;

  // ─────────────────────────
  // SEARCH USERS
  // ─────────────────────────
  Future<void> _search(String query) async {
    if (query.isEmpty) {
      if (mounted) setState(() => _results = []);
      return;
    }

    if (mounted) setState(() => _loading = true);

    // Normalize query: remove @ and trim
    final cleanQuery = query.replaceAll('@', '').trim();
    if (cleanQuery.isEmpty) {
      if (mounted) setState(() => _loading = false);
      return;
    }

    try {
      // Try searching with OR clause for both username and handle
      final res = await _supabase
          .from('profiles')
          .select('id, username, handle, avatar_url, bio')
          .or('username.ilike.%$cleanQuery%,handle.ilike.%$cleanQuery%')
          .neq('id', currentUserId)
          .limit(20);

      debugPrint('Search query: "$cleanQuery", Results: ${res.length}');

      if (mounted) {
        setState(() {
          _results = List<Map<String, dynamic>>.from(res);
          _loading = false;
        });
      }
    } catch (e) {
      debugPrint('Error searching users with OR: $e');
      // Fallback 1: Try searching just username
      try {
        final res = await _supabase
            .from('profiles')
            .select('id, username, handle, avatar_url, bio')
            .ilike('username', '%$cleanQuery%')
            .neq('id', currentUserId)
            .limit(20);
            
        if (mounted) {
          setState(() {
            _results = List<Map<String, dynamic>>.from(res);
            _loading = false;
          });
        }
      } catch (e2) {
        debugPrint('Fallback username search failed: $e2');
        // Fallback 2: Try searching just handle
        try {
          final res = await _supabase
              .from('profiles')
              .select('id, username, handle, avatar_url, bio')
              .ilike('handle', '%$cleanQuery%')
              .neq('id', currentUserId)
              .limit(20);
              
          if (mounted) {
            setState(() {
              _results = List<Map<String, dynamic>>.from(res);
              _loading = false;
            });
          }
        } catch (e3) {
          debugPrint('All search attempts failed: $e3');
          if (mounted) {
            setState(() {
              _results = [];
              _loading = false;
            });
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Search failed. Please try again.')),
            );
          }
        }
      }
    }
  }

  // ─────────────────────────
  // START CHAT
  // ─────────────────────────
  Future<void> _startChat(String otherUserId) async {
    try {
      final chatId = await ChatService().getOrCreateChat(
        currentUserId: currentUserId,
        otherUserId: otherUserId,
      );

      if (!mounted) return;

      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => ChatScreen(
            chatId: chatId,
            otherUserId: otherUserId,
          ),
        ),
      );
    } catch (e) {
      debugPrint('Error starting chat: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to start chat')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF9F9F9),
      body: Column(
        children: [
          // ───────── Search Bar ─────────
          Container(
            color: Colors.white,
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
            child: TextField(
              controller: _searchCtrl,
              onChanged: _search,
              decoration: InputDecoration(
                hintText: "Search by username or @handle",
                filled: true,
                fillColor: Colors.grey.shade100,
                prefixIcon: const Icon(Icons.search, color: Colors.grey),
                suffixIcon: _searchCtrl.text.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear, color: Colors.grey),
                        onPressed: () {
                          _searchCtrl.clear();
                          _search('');
                        },
                      )
                    : null,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide.none,
                ),
                contentPadding: const EdgeInsets.symmetric(vertical: 12),
              ),
            ),
          ),

          // ───────── Results ─────────
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : _results.isEmpty
                    ? Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              _searchCtrl.text.isEmpty 
                                  ? Icons.search 
                                  : Icons.search_off,
                              size: 64,
                              color: Colors.grey.shade300,
                            ),
                            const SizedBox(height: 16),
                            Text(
                              _searchCtrl.text.isEmpty
                                  ? "Search for users"
                                  : "No users found",
                              style: TextStyle(
                                color: Colors.grey.shade600,
                                fontSize: 16,
                              ),
                            ),
                            if (_searchCtrl.text.isEmpty) ...[
                              const SizedBox(height: 8),
                              Text(
                                "Try searching by name or @handle",
                                style: TextStyle(
                                  color: Colors.grey.shade400,
                                  fontSize: 14,
                                ),
                              ),
                            ],
                          ],
                        ),
                      )
                    : ListView.builder(
                        padding: const EdgeInsets.all(12),
                        itemCount: _results.length,
                        itemBuilder: (context, index) {
                          final user = _results[index];
                          final handle = user['handle'] ?? '';
                          final username = user['username'] ?? 'User';
                          final userId = user['id'];
                          final bio = user['bio'] ?? '';

                          return Container(
                            margin: const EdgeInsets.only(bottom: 12),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(12),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: 0.05),
                                  blurRadius: 8,
                                  offset: const Offset(0, 2),
                                ),
                              ],
                            ),
                            child: ListTile(
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 12,
                              ),
                              leading: CircleAvatar(
                                radius: 28,
                                backgroundImage: user['avatar_url'] != null
                                    ? NetworkImage(user['avatar_url'])
                                    : null,
                                backgroundColor: Colors.grey.shade300,
                                child: user['avatar_url'] == null
                                    ? const Icon(
                                        Icons.person,
                                        size: 28,
                                        color: Colors.white,
                                      )
                                    : null,
                              ),
                              title: Text(
                                username,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                  fontSize: 16,
                                ),
                              ),
                              subtitle: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  if (handle.isNotEmpty) ...[
                                    const SizedBox(height: 2),
                                    Text(
                                      handle,
                                      style: TextStyle(
                                        color: Colors.grey.shade600,
                                        fontSize: 13,
                                      ),
                                    ),
                                  ],
                                  if (bio.isNotEmpty) ...[
                                    const SizedBox(height: 4),
                                    Text(
                                      bio,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        color: Colors.grey.shade500,
                                        fontSize: 12,
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                              trailing: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  // Message button
                                  Container(
                                    decoration: BoxDecoration(
                                      color: Colors.blue.shade50,
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: IconButton(
                                      icon: const Icon(Icons.chat_bubble_outline),
                                      color: Colors.blue,
                                      iconSize: 20,
                                      onPressed: () => _startChat(userId),
                                      tooltip: 'Message',
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  // View profile arrow
                                  Icon(
                                    Icons.arrow_forward_ios,
                                    size: 16,
                                    color: Colors.grey.shade400,
                                  ),
                                ],
                              ),
                              onTap: () {
                                // Navigate to user profile
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) => ProfileScreen(
                                      userId: userId,
                                      initialProfile: ProfileData.fromMap(user),
                                    ),
                                  ),
                                );
                              },
                            ),
                          );
                        },
                      ),
          ),
        ],
      ),
    );
  }
}
