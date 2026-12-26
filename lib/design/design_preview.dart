import 'dart:async';
import 'dart:io';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../app/legal.dart';
import '../app/library_controller.dart';
import '../app/playlist_controller.dart';
import '../app/theme_setting.dart';
import '../library/mp3_library.dart';
import '../library/playlist_store.dart';
import '../playback/audio_engine.dart';
import '../playback/playback_controller.dart';
import '../playback/playback_settings.dart';
import '../playback/system_controls.dart';
import 'screens/about_screen.dart';
import 'screens/add_songs_screen.dart';
import 'screens/empty_library_screen.dart';
import 'screens/library_screen.dart';
import 'screens/list_frame.dart';
import 'screens/now_playing_screen.dart';
import 'screens/playlist_picker_sheet.dart';
import 'screens/playlist_screen.dart';
import 'screens/playlists_view.dart';
import 'screens/soft_scaffold.dart';
import 'theme.dart';
import 'widgets/player_controls.dart';

/// Keep in step with `version` in pubspec.yaml.
const _appVersion = '1.1.0 (3)';

/// The app on the "Key screens — Soft Keys" design: a real library
/// ([LibraryController]) and real playback ([PlaybackController]). The screens
/// only take values and callbacks.
class DesignPreviewApp extends StatefulWidget {
  const DesignPreviewApp({
    super.key,
    this.library,
    this.engine,
    this.settings,
    this.playlists,
    this.connectLockScreen,
    this.openUrl,
    this.privacyPolicy,
    this.theme,
  });

  /// Defaults to the app's Documents folder and the system file picker.
  final Mp3Library? library;

  /// Defaults to just_audio.
  final AudioEngine? engine;

  /// Defaults to the app's preferences.
  final PlaybackSettings? settings;

  /// Defaults to the app's preferences.
  final PlaylistStore? playlists;

  /// F9: puts the player on the lock screen. Defaults to [SystemControls]
  /// with the real player, and to nothing with a test [engine].
  final Future<Object?> Function(PlaybackController player)? connectLockScreen;

  /// Opens a link in the browser. Defaults to url_launcher.
  final Future<bool> Function(Uri url)? openUrl;

  /// The privacy policy page. Defaults to [privacyPolicyUrl].
  final Uri? privacyPolicy;

  /// Already loaded. Defaults to the app's preferences.
  final ThemeSetting? theme;

  @override
  State<DesignPreviewApp> createState() => _DesignPreviewAppState();
}

class _DesignPreviewAppState extends State<DesignPreviewApp> with WidgetsBindingObserver {
  late final _theme = widget.theme ?? (ThemeSetting()..load());
  late final _player = PlaybackController(
    widget.engine ?? JustAudioEngine(),
    settings: widget.settings ?? PlaybackSettings(),
  );
  late final _library = LibraryController(
    widget.library ?? Mp3Library(),
    onDeleted: (paths) => _playlists.forget(paths),
    onDeleteFailed: (count) =>
        _say(count == 1 ? "Couldn't delete the file." : "Couldn't delete $count files."),
  );
  late final _playlists = PlaylistController(
    widget.playlists ?? PlaylistStore(),
    onLoadFailed: () => _say("Couldn't load your playlists. Reopen the app to try again."),
    onSaveFailed: () => _say("Couldn't save your playlists. The change will be lost."),
  );

  /// The playlist being played; null for the library.
  String? _source;
  final _messenger = GlobalKey<ScaffoldMessengerState>();
  late final StreamSubscription<SoftTrack> _failures;

  @override
  void initState() {
    super.initState();
    _library.addListener(_syncPlayer);
    _playlists.addListener(_syncPlayer);
    // Failures can come from any screen, or with the app in the background.
    _failures = _player.failures.listen((t) => _say('Couldn\'t play "${t.title}".'));
    WidgetsBinding.instance.addObserver(this);
    _library.refresh();
    final connect = widget.connectLockScreen ?? (widget.engine == null ? SystemControls.start : null);
    if (connect != null) {
      // Playback works without it, so a failure is only logged.
      unawaited(connect(_player).then<void>((_) {}, onError: (Object e, StackTrace stack) {
        FlutterError.reportError(FlutterErrorDetails(exception: e, stack: stack, library: 'playback'));
      }));
    }
  }

  void _say(String text) {
    final messenger = _messenger.currentState;
    messenger?.showSnackBar(_message(messenger, text));
  }

  /// The player plays whatever is in the library or in the playlist it was
  /// started from; a removed current track stops.
  void _syncPlayer() {
    // A deleted playlist's current track plays on, followed by the library.
    if (_playlists.byId(_source) == null) _source = null;
    final source = _source;
    _player.setTracks(
        source == null ? _library.tracks : _playlists.tracksOf(source, _library.tracks));
  }

  void _play(String? playlist, int index) {
    _source = playlist;
    _player.playFrom(
      playlist == null ? _library.tracks : _playlists.tracksOf(playlist, _library.tracks),
      index,
    );
  }

  /// F2: files copied in through the Files app show up when the app returns.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _library.refresh();
    if (state == AppLifecycleState.paused) {
      // The app may not come back, so a delete can't stay undoable.
      _messenger.currentState?.clearSnackBars();
      _library.commitDelete();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _failures.cancel();
    _library.dispose();
    _playlists.dispose();
    _player.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder(
      valueListenable: _theme,
      builder: (context, mode, home) => MaterialApp(
        title: 'pocket.mp3',
        debugShowCheckedModeBanner: false,
        scaffoldMessengerKey: _messenger,
        theme: buildSoftTheme(Brightness.light),
        darkTheme: buildSoftTheme(Brightness.dark),
        themeMode: mode,
        home: home,
      ),
      child: _Home(
        theme: _theme,
        player: _player,
        library: _library,
        playlists: _playlists,
        playingPlaylist: () => _source,
        onPlay: _play,
        privacyPolicy: widget.privacyPolicy ?? privacyPolicyUrl(),
        openUrl: widget.openUrl ?? _openInBrowser,
      ),
    );
  }
}

Future<bool> _openInBrowser(Uri url) => launchUrl(url, mode: LaunchMode.externalApplication);

/// A message above the mini player, or the bar that replaces it while
/// selecting.
SnackBar _message(ScaffoldMessengerState messenger, String text,
        {Duration? duration, SnackBarAction? action}) =>
    SnackBar(
      content: Text(text, maxLines: 2, overflow: TextOverflow.ellipsis),
      behavior: SnackBarBehavior.floating,
      margin: ListFrame.messageMargin(messenger.context),
      shape: ListFrame.messageShape,
      duration: duration ?? const Duration(seconds: 4),
      // By default Flutter keeps a message with an action until it's tapped.
      persist: false,
      action: action,
    );

class _Home extends StatelessWidget {
  const _Home({
    required this.theme,
    required this.player,
    required this.library,
    required this.playlists,
    required this.playingPlaylist,
    required this.onPlay,
    required this.privacyPolicy,
    required this.openUrl,
  });

  final ThemeSetting theme;
  final PlaybackController player;
  final LibraryController library;
  final PlaylistController playlists;

  /// Id of the playlist being played; null for the library.
  final String? Function() playingPlaylist;

  /// Plays the track at an index of a playlist, or of the library (null).
  final void Function(String? playlist, int index) onPlay;
  final Uri? privacyPolicy;
  final Future<bool> Function(Uri url) openUrl;

  Future<void> _openPrivacyPolicy(BuildContext context) async {
    final url = privacyPolicy;
    if (url == null) return;
    final messenger = ScaffoldMessenger.of(context);
    var opened = false;
    try {
      opened = await openUrl(url);
    } on PlatformException {
      // Shown below.
    }
    if (!opened) messenger.showSnackBar(const SnackBar(content: Text("Couldn't open the privacy policy.")));
  }

  Future<void> _import(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context)..clearSnackBars(); // Importing ends Undo.
    String? error;
    try {
      final result = await library.import();
      if (result != null && result.failed > 0) {
        error = result.failed == 1
            ? "Couldn't import 1 file."
            : "Couldn't import ${result.failed} files.";
      }
    } on PlatformException {
      error = "Couldn't open Files.";
    } on FileSystemException {
      error = "Couldn't save the files.";
    }
    if (error != null) messenger.showSnackBar(_message(messenger, error));
  }

  void _openAbout(BuildContext context) {
    Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (context) => ValueListenableBuilder(
        valueListenable: theme,
        builder: (context, mode, _) => AboutScreen(
          version: _appVersion,
          themeMode: mode,
          onThemeMode: theme.choose,
          onBack: () => Navigator.of(context).pop(),
          onPrivacyPolicy: () => _openPrivacyPolicy(context),
          onLicenses: () => showLicensePage(
            context: context,
            applicationName: 'pocket.mp3',
            applicationVersion: _appVersion,
          ),
        ),
      ),
    ));
  }

  void _openPlayer(BuildContext context) {
    Navigator.of(context).push(MaterialPageRoute<void>(
      fullscreenDialog: true,
      builder: (context) => ListenableBuilder(
        listenable: player,
        builder: (context, _) {
          final t = player.current;
          if (t == null) {
            // The track's file went away (deleted in the Files app): close.
            WidgetsBinding.instance.addPostFrameCallback((_) {
              // Only once, and only this route, even if it rebuilds while closing.
              final route = ModalRoute.of(context);
              if (context.mounted && route != null && route.isCurrent) Navigator.of(context).pop();
            });
            return const SoftScaffold(child: SizedBox.expand());
          }
          return NowPlayingScreen(
            title: t.title,
            trackNumber: player.currentIndex! + 1,
            trackCount: player.tracks.length,
            playing: player.playing,
            position: player.position,
            duration: player.duration,
            shuffle: player.shuffle,
            repeat: player.repeat,
            onClose: () => Navigator.of(context).pop(),
            onPlayPause: player.togglePlay,
            onPrevious: player.previous,
            onNext: player.next,
            onSeek: player.seek,
            onShuffleChanged: player.setShuffle,
            onRepeatChanged: player.setRepeat,
          );
        },
      ),
    ));
  }

  /// How long a delete can be undone; longer with VoiceOver, which needs time
  /// to reach the button.
  static Duration _undoTime(BuildContext context) =>
      Duration(seconds: MediaQuery.accessibleNavigationOf(context) ? 15 : 5);

  /// F5: the tracks go at once; Undo brings them back until the message closes.
  void _delete(BuildContext context, List<SoftTrack> tracks) {
    final messenger = ScaffoldMessenger.of(context);
    final duration = _undoTime(context);
    final batch = library.hide(tracks);
    messenger.clearSnackBars();
    messenger
        .showSnackBar(_message(
          messenger,
          tracks.length == 1 ? 'Deleted "${tracks.single.title}".' : 'Deleted ${tracks.length} songs.',
          duration: duration,
          action: SnackBarAction(label: 'Undo', onPressed: () => library.undoDelete(batch)),
        ))
        .closed
        .then((_) => library.commitDelete(batch)); // Nothing left to do after an undo.
  }

  /// F15: several files at once, so this one asks first.
  Future<bool> _deleteSelected(BuildContext context, List<SoftTrack> tracks) async {
    final songs = songCount(tracks.length);
    final ok = await _confirm(
      context,
      title: 'Delete $songs?',
      message: tracks.length == 1
          ? 'The file will be deleted from this app.'
          : 'The files will be deleted from this app.',
    );
    if (ok && context.mounted) _delete(context, tracks);
    return ok;
  }

  Future<void> _deletePlaylist(BuildContext context, Playlist playlist) async {
    final ok = await _confirm(
      context,
      title: 'Delete "${playlist.name}"?',
      message: "Its songs stay in your library. This can't be undone.",
    );
    if (ok) playlists.delete(playlist.id);
  }

  /// Confirms with an iOS action sheet; tapping outside cancels.
  Future<bool> _confirm(BuildContext context, {required String title, required String message}) async {
    final ok = await showCupertinoModalPopup<bool>(
      context: context,
      builder: (context) => CupertinoActionSheet(
        title: Text(title, maxLines: 2, overflow: TextOverflow.ellipsis),
        message: Text(message),
        actions: [
          CupertinoActionSheetAction(
            isDestructiveAction: true,
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Delete'),
          ),
        ],
        cancelButton: CupertinoActionSheetAction(
          onPressed: () => Navigator.of(context).pop(false),
          child: const Text('Cancel'),
        ),
      ),
    );
    return ok ?? false;
  }

  int _count(Playlist p) => playlists.tracksOf(p.id, library.tracks).length;

  Future<void> _newPlaylist(BuildContext context) async {
    await playlists.ready;
    if (!context.mounted) return;
    final name = await askPlaylistName(context, title: 'New Playlist');
    if (name != null) playlists.create(name);
  }

  Future<void> _renamePlaylist(BuildContext context, Playlist playlist) async {
    final name =
        await askPlaylistName(context, title: 'Rename Playlist', initial: playlist.name);
    if (name != null) playlists.rename(playlist.id, name);
  }

  /// F14: asks for a playlist and adds [tracks]. False if the user cancels.
  Future<bool> _addToPlaylist(BuildContext context, List<SoftTrack> tracks, {String? except}) async {
    final messenger = ScaffoldMessenger.of(context);
    final what = tracks.length == 1 ? '"${tracks.single.title}"' : songCount(tracks.length);
    await playlists.ready;
    if (!context.mounted) return false;
    final choice = await pickPlaylist(
      context,
      message: 'Add $what to a playlist',
      playlists: [
        for (final p in playlists.playlists)
          if (p.id != except) p,
      ],
      count: _count,
    );
    if (choice == null || !context.mounted) return false;
    var id = choice.playlist?.id;
    if (id == null) {
      final name = await askPlaylistName(context, title: 'New Playlist');
      if (name == null) return false;
      id = playlists.create(name);
    }
    _add(messenger, id, tracks);
    return true;
  }

  /// Adds [tracks] to a playlist and says so.
  void _add(ScaffoldMessengerState messenger, String id, List<SoftTrack> tracks) {
    final added = playlists.addTracks(id, tracks);
    final name = playlists.byId(id)?.name;
    if (name == null) return;
    // The newest message replaces the last one, but doesn't cut Undo short.
    if (!library.canUndo) messenger.clearSnackBars();
    final what = tracks.length == 1 ? '"${tracks.single.title}"' : songCount(added);
    messenger.showSnackBar(
        _message(messenger, added == 0 ? 'Already in "$name".' : 'Added $what to "$name".'));
  }

  /// F13: picks from the library songs that aren't in the playlist yet.
  Future<void> _addSongs(BuildContext context, String id) async {
    final messenger = ScaffoldMessenger.of(context);
    final tracks = await Navigator.of(context).push(MaterialPageRoute<List<SoftTrack>>(
      fullscreenDialog: true,
      builder: (context) => ListenableBuilder(
        listenable: Listenable.merge([library, playlists]),
        builder: (context, _) {
          final inside = {for (final t in playlists.tracksOf(id, library.tracks)) t.id};
          return AddSongsScreen(
            tracks: [
              for (final t in library.tracks)
                if (!inside.contains(t.id)) t,
            ],
            onCancel: () => Navigator.of(context).pop(),
            onAdd: (tracks) => Navigator.of(context).pop(tracks),
          );
        },
      ),
    ));
    if (tracks != null) _add(messenger, id, tracks);
  }

  void _openPlaylist(BuildContext context, String id) {
    Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (context) => ListenableBuilder(
        listenable: Listenable.merge([player, library, playlists]),
        builder: (context, _) {
          final playlist = playlists.byId(id);
          if (playlist == null) return const SoftScaffold(child: SizedBox.expand());
          return PlaylistScreen(
            name: playlist.name,
            tracks: playlists.tracksOf(id, library.tracks),
            now: _now(context),
            onBack: () => Navigator.of(context).pop(),
            onTrackTap: (i) => onPlay(id, i),
            onRemove: (tracks) => playlists.removeTracks(id, tracks),
            onAdd: (track) => _addToPlaylist(context, [track], except: id),
            onAddSongs: () => _addSongs(context, id),
            onReorder: (from, to) => playlists.reorder(id, library.tracks, from, to),
            onRename: () => _renamePlaylist(context, playlist),
          );
        },
      ),
    ));
  }

  /// The mini player, while a track is loaded.
  NowBar? _now(BuildContext context) {
    final t = player.current;
    if (t == null) return null;
    final duration = player.duration;
    return NowBar(
      trackId: t.id,
      title: t.title,
      duration: duration == Duration.zero ? null : duration,
      progress: duration == Duration.zero
          ? 0
          : player.position.inMilliseconds / duration.inMilliseconds,
      playing: player.playing,
      onOpen: () => _openPlayer(context),
      onPlayPause: player.togglePlay,
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([player, library, playlists]),
      builder: (context, _) {
        // Plain ground until the first read, then the first-run screen or the list.
        if (!library.loaded) return const SoftScaffold(child: SizedBox.expand());
        if (library.tracks.isEmpty) {
          return EmptyLibraryScreen(
            onImport: () => _import(context),
            onAbout: () => _openAbout(context),
          );
        }
        final now = _now(context);
        return LibraryScreen(
          tracks: library.tracks,
          now: now,
          onTrackTap: (i) => onPlay(null, i),
          onDelete: (t) => _delete(context, [t]),
          onDeleteSelected: (tracks) => _deleteSelected(context, tracks),
          onAdd: (tracks) => _addToPlaylist(context, tracks),
          onImport: () => _import(context),
          onAbout: () => _openAbout(context),
          playlists: playlists.playlists,
          playlistCount: _count,
          playingPlaylistId: now == null ? null : playingPlaylist(),
          onNewPlaylist: () => _newPlaylist(context),
          onOpenPlaylist: (p) => _openPlaylist(context, p.id),
          onDeletePlaylist: (p) => _deletePlaylist(context, p),
        );
      },
    );
  }
}
