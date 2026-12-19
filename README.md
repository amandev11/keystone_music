Keystone (package aurora_music) is a Flutter music player for Android, iOS, macOS, Windows, Linux and web. It plays YouTube Music, JioSaavn, Deezer, Audius and local files.

https://github.com/user-attachments/assets/9a4ec863-2408-4833-b216-6b1f90005d08



Features
- Six UI styles: Glass, Orbit, Sleeve, Sky Glass, Verdant Glass, Editorial. Switch any time in Settings.
- Five player layouts: Classic, Vinyl, Orbit, Poster, Editorial. Plus Big Vinyl, Retro CD and cassette decks.
- Playback engines: Android Media3 (Kotlin), iOS AVAudioEngine (Swift), media_kit/mpv (desktop), just_audio, YouTube IFrame (web).
- YouTube Music: InnerTube WEB_REMIX search, per-client stream resolution, PO tokens, VISIONOS-first fallback, embedded player last resort.
- JioSaavn: search, 96/160/320 kbps, DES-encrypted CDN URLs decrypted with a compile-time 3DES key.
- Deezer, MusicBrainz, Cover Art Archive, Discogs, TheAudioDb, Last.fm for artist pages, albums and catalog metadata.
- Local files: picked folders/files, Android MediaStore library, offline index.
- Downloads: up to three retries, fresh links, Wi-Fi-only mode, offline-first playback, cover art saved.
- Automix/DJ: beat-matched, bar-aligned crossfades, Camelot key detection (Krumhansl chroma), BPM comb search, loudness trim, DJ styles, per-song custom transitions.
[let-it-happen-x-superman-eminem-mix_Tf4j7O5v.mp3](https://github.com/user-attachments/files/36597478/let-it-happen-x-superman-eminem-mix_Tf4j7O5v.mp3)

- Equalizer: 10 bands, presets, per-platform DSP (mpv filters, AVAudioEngine, ONNX native).
- Spatial audio: system spatializer on Android, binaural/HRTF on iOS, widening filter on desktop.
- Speaker protection: 30 Hz high-pass, limiter, headroom.
- Lyrics: timed word-by-word kinetic styles (stack, slide, zoom, letters, graph, flow, branch), lyrics disk cache.
- Visualizer: live 32-band FFT, five GPU shader scenes (voxel wall, tunnel, aurora, terrain, velour voxel), waveform progress bar.
https://github.com/user-attachments/assets/d0399606-0439-4e8a-82c8-bae668e5c40c
- Sleep timer: 15–90 minutes with fade, or end of song.
- Taste model: on-device affinity from plays, skips, likes, 21-day half-life. Powers Made for you, Shuffle, Autoplay.
- Profile: name, photo, listening hours, streak, top artists and songs, shortcuts.
<img width="1206" height="2622" alt="WhatsApp Image 2026-12-20 at 1 47 29 AM" src="https://github.com/user-attachments/assets/9f9bad31-4bb8-48a6-ad2a-4c53a0e00335" />

- Playlist import: Spotify, Apple Music, YouTube, Deezer links, CSV or pasted lists.
<img width="1206" height="2622" alt="image" src="https://github.com/user-attachments/assets/5a15b5a5-eca8-454e-9d05-3a6a8b9268d1" />
<img width="1206" height="2622" alt="image" src="https://github.com/user-attachments/assets/0ef03ed0-b346-4cc2-aea3-feca7d9b4ec7" />

- Home: charts, trending playlists, new albums, top picks, recently played, shelves, time-of-day greeting.
- Siri and Shortcuts (iOS): play song, artist, playlist, liked songs, pause, next, previous, like, what's playing.
- Android Auto, Google Assistant, CarPlay audio, media notification, lock-screen controls.
- Widgets: Android resizable 1x1 and 4x1 plus lock-screen hosts; iOS home and lock-screen widgets; five widget themes.
- App icons: 24 icons, alternate per-platform icons, launcher name on Android.
- Controls: keyboard shortcuts (Space, arrows), art gestures (swipe next/previous, double-tap seek 10 s, play/pause, scroll volume), haptics.
- Settings > YouTube diagnostics with bracketed failure traces. Last crash report.
- Keystone Lite: no blur or particles, visualizer off by default. Android 7+, iOS 13+, macOS 10.15+, Windows 10+.

Sources used
- Flutter (Google), Dart SDK.
- Packages: just_audio, media_kit, audio_service, youtube_explode_dart, pointycastle, shared_preferences, path_provider, google_fonts, connectivity_plus, file_picker, audio_metadata_reader, home_widget, webview_flutter, webview_flutter_wkwebview, cupertino_icons, collection, http, path, web.
- Local plugin: packages/aurora_pcm (AVFoundation PCM decoder, iOS/macOS).
- Shaders: shaders/velour_voxel_engine.frag, voxel_wall.frag, tunnel.frag, aurora.frag, terrain.frag.
- APIs: YouTube Music InnerTube, JioSaavn web API, Deezer, MusicBrainz, Cover Art Archive, Discogs, TheAudioDb, Last.fm, Audius, Invidious/Piped instances.
- Fonts: Playfair Display via google_fonts.
