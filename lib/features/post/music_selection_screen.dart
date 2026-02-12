import 'package:flutter/material.dart';

class MusicTrack {
  final String id;
  final String title;
  final String artist;
  final String duration;
  final String coverUrl;

  MusicTrack({
    required this.id,
    required this.title,
    required this.artist,
    required this.duration,
    required this.coverUrl,
  });
}

class MusicSelectionScreen extends StatefulWidget {
  const MusicSelectionScreen({Key? key}) : super(key: key);

  @override
  State<MusicSelectionScreen> createState() => _MusicSelectionScreenState();
}

class _MusicSelectionScreenState extends State<MusicSelectionScreen> {
  final List<MusicTrack> _tracks = [
    MusicTrack(id: '1', title: 'Midnight City', artist: 'M83', duration: '4:03', coverUrl: ''),
    MusicTrack(id: '2', title: 'As It Was', artist: 'Harry Styles', duration: '2:47', coverUrl: ''),
    MusicTrack(id: '3', title: 'Levitating', artist: 'Dua Lipa', duration: '3:23', coverUrl: ''),
    MusicTrack(id: '4', title: 'Save Your Tears', artist: 'The Weeknd', duration: '3:35', coverUrl: ''),
    MusicTrack(id: '5', title: 'Stay', artist: 'Kid LAROI & Justin Bieber', duration: '2:21', coverUrl: ''),
    MusicTrack(id: '6', title: 'Heat Waves', artist: 'Glass Animals', duration: '3:58', coverUrl: ''),
  ];

  String? _playingId;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Add Music', style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold)),
        backgroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.close, color: Colors.black),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: ListView.separated(
        padding: const EdgeInsets.symmetric(vertical: 10),
        itemCount: _tracks.length,
        separatorBuilder: (c, i) => const Divider(height: 1),
        itemBuilder: (context, index) {
          final track = _tracks[index];
          final isPlaying = _playingId == track.id;
          
          return ListTile(
            leading: Container(
              width: 50,
              height: 50,
              decoration: BoxDecoration(
                color: Colors.grey.shade200,
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Icon(Icons.music_note, color: Colors.grey),
            ),
            title: Text(track.title, style: const TextStyle(fontWeight: FontWeight.w600)),
            subtitle: Text(track.artist),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  icon: Icon(isPlaying ? Icons.pause_circle_filled : Icons.play_circle_fill),
                  color: isPlaying ? Colors.blueAccent : Colors.grey,
                  onPressed: () {
                    setState(() {
                      _playingId = isPlaying ? null : track.id;
                    });
                  },
                ),
                ElevatedButton(
                  onPressed: () => Navigator.pop(context, track),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.blueAccent,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 0),
                    minimumSize: const Size(0, 32),
                  ),
                  child: const Text('Use', style: TextStyle(fontSize: 12)),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
