import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

class JaipurNewsService {
  // Using NewsAPI - you can replace with your own API key
  // Get free API key from https://newsapi.org/
  static const String _apiKey = '281b667cf9c1a76a24c04f28be35ef82'; // Replace with actual key
  static const String _baseUrl = 'https://mediastack.com/';

  Future<List<JaipurNews>> fetchJaipurNews({int limit = 5}) async {
    try {
      // Search for news about Jaipur
      final uri = Uri.parse(
        '$_baseUrl/everything?q=Jaipur&sortBy=publishedAt&language=en&pageSize=$limit&apiKey=$_apiKey',
      );

      final response = await http.get(uri);

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        final articles = data['articles'] as List?;
        
        if (articles != null && articles.isNotEmpty) {
          return articles
              .where((article) => 
                  article['title'] != null && 
                  article['title'] != '[Removed]' &&
                  article['description'] != null)
              .take(limit)
              .map((article) => JaipurNews.fromJson(article))
              .toList();
        }
      }
      
      // Fallback to mock news if API fails or no key
      return _getMockNews();
    } catch (e) {
      debugPrint('Error fetching Jaipur news: $e');
      // Return mock news on error
      return _getMockNews();
    }
  }

  List<JaipurNews> _getMockNews() {
    return [
      JaipurNews(
        title: 'Jaipur Metro Phase 2: Connecting the Old City',
        description: 'New underground lines approved to preserve heritage while improving connectivity.',
        source: 'City Infra',
        publishedAt: DateTime.now().subtract(const Duration(hours: 2)),
        imageUrl: 'https://images.unsplash.com/photo-1599661046289-e31897846e41?auto=format&fit=crop&w=800&q=80', // Jaipur/Metro vibe
      ),
      JaipurNews(
        title: 'Hawa Mahal Light Show Dazzles Tourists',
        description: 'The new night tourism initiative is a massive hit among visitors.',
        source: 'Culture Beat',
        publishedAt: DateTime.now().subtract(const Duration(hours: 5)),
        imageUrl: 'https://images.unsplash.com/photo-1477587458883-47145ed94245?auto=format&fit=crop&w=800&q=80', // Hawa Mahal
      ),
      JaipurNews(
        title: 'New Startup Hub Opens in Sitapura',
        description: 'State-of-the-art incubation center to support local tech talent.',
        source: 'Tech Rajasthan',
        publishedAt: DateTime.now().subtract(const Duration(hours: 8)),
        imageUrl: 'https://images.unsplash.com/photo-1556761175-5973dc0f32e7?auto=format&fit=crop&w=800&q=80', // Office/Startup
      ),
      JaipurNews(
        title: 'Monsoon Magic: Nahargarh Fort Views',
        description: 'Locals flock to the hills as pleasant rains wash the Pink City.',
        source: 'Weather Watch',
        publishedAt: DateTime.now().subtract(const Duration(hours: 12)),
        imageUrl: 'https://images.unsplash.com/photo-1524492412937-b28074a5d7da?auto=format&fit=crop&w=800&q=80', // Indian Fort/View
      ),
      JaipurNews(
        title: 'Jaipur Literature Festival Dates Announced',
        description: 'The world\'s great literary show returns this winter.',
        source: 'Events',
        publishedAt: DateTime.now().subtract(const Duration(days: 1)),
        imageUrl: 'https://images.unsplash.com/photo-1513475382585-d06e58bcb0e0?auto=format&fit=crop&w=800&q=80', // Books/Festival
      ),
    ];
  }
}

class JaipurNews {
  final String title;
  final String description;
  final String source;
  final DateTime publishedAt;
  final String? imageUrl;

  JaipurNews({
    required this.title,
    required this.description,
    required this.source,
    required this.publishedAt,
    this.imageUrl,
  });

  factory JaipurNews.fromJson(Map<String, dynamic> json) {
    return JaipurNews(
      title: json['title'] ?? 'News Update',
      description: json['description'] ?? json['content'] ?? 'Latest update from Jaipur',
      source: json['source']?['name'] ?? 'News Source',
      publishedAt: json['publishedAt'] != null
          ? DateTime.tryParse(json['publishedAt']) ?? DateTime.now()
          : DateTime.now(),
      imageUrl: json['urlToImage'],
    );
  }

  String get timeAgo {
    final now = DateTime.now();
    final difference = now.difference(publishedAt);

    if (difference.inDays > 0) {
      return '${difference.inDays}d ago';
    } else if (difference.inHours > 0) {
      return '${difference.inHours}h ago';
    } else if (difference.inMinutes > 0) {
      return '${difference.inMinutes}m ago';
    } else {
      return 'Just now';
    }
  }
}
