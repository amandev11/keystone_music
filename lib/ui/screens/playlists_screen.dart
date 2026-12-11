import 'package:flutter/cupertino.dart' show CupertinoPageRoute;
import 'package:flutter/material.dart';

import '../../app.dart';
import '../widgets/playlists.dart';
import 'home.dart' show kListBottomPad;
import 'playlist_screen.dart';

/// Every playlist as a list: Liked Songs first, then the rest, with a "New playlist" row on top.
class PlaylistsScreen extends StatelessWidget {
  const PlaylistsScreen({super.key});

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: AppController.I.settings,
    builder: (context, _) {
      final lists = UserPlaylists.all();
      void open(String id) => Navigator.of(
        context,
      ).push(CupertinoPageRoute(builder: (_) => PlaylistScreen(id: id)));
      final body = ListView(
        padding: const EdgeInsets.only(bottom: kListBottomPad),
        children: [
          const Padding(
            padding: EdgeInsets.fromLTRB(24, 20, 24, 8),
            child: Text(
              'Playlists',
              style: TextStyle(fontSize: 30, fontWeight: FontWeight.w800),
            ),
          ),
          ListTile(
            leading: const CircleAvatar(child: Icon(Icons.add_rounded)),
            title: const Text('New playlist'),
            subtitle: const Text('Saved on this device'),
            onTap: () async {
              final id = await newPlaylistDialog(context);
              if (id != null && context.mounted) open(id);
            },
          ),
          for (final p in lists)
            ListTile(
              leading: CircleAvatar(
                child: Icon(
                  p['id'] == UserPlaylists.likedId
                      ? Icons.favorite_rounded
                      : Icons.queue_music_rounded,
                ),
              ),
              title: Text(p['name'] as String),
              subtitle: Text('${(p['tracks'] as List).length} songs'),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if ((p['tracks'] as List).isNotEmpty)
                    IconButton(
                      tooltip: 'Play all',
                      icon: const Icon(Icons.play_circle_fill_rounded),
                      onPressed: () => AppController.I.backend.playTracks(
                        UserPlaylists.tracks(p),
                        0,
                      ),
                    ),
                  const Icon(Icons.chevron_right_rounded),
                ],
              ),
              onTap: () => open(p['id'] as String),
            ),
        ],
      );
      // Reached from Settings it needs its own scaffold; inside the shell the page already has one.
      return Navigator.of(context).canPop()
          ? Scaffold(
              backgroundColor: Colors.transparent,
              appBar: AppBar(backgroundColor: Colors.transparent),
              body: body,
            )
          : body;
    },
  );
}
