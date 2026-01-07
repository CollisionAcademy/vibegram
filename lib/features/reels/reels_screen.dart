import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:preload_page_view/preload_page_view.dart';
import 'package:video_player/video_player.dart';

import 'reel_model.dart';

enum AccessKeyLevel { none, silver, gold }

class ReelsScreen extends StatefulWidget {
  const ReelsScreen({super.key});

  @override
  State<ReelsScreen> createState() => _ReelsScreenState();
}

class _ReelsScreenState extends State<ReelsScreen> {
  bool _debug = true;

  // Stub: pretend viewer key changes (cycle in debug)
  AccessKeyLevel _viewerKey = AccessKeyLevel.none;

  final PreloadPageController _pageController = PreloadPageController();
  int _index = 0;

  bool _muted = true;
  bool _showMuteOverlay = false;
  Timer? _muteTimer;

  // controller cache for smooth scrolling
  final Map<int, VideoPlayerController> _controllers = {};
  final Set<int> _initializing = {};

  // fire state per reel
  final Map<int, bool> _fired = {};
  final Map<int, int> _fireCount = {};

  // Wrap your Reel model with lock/key stubs without touching Reel class
  late final List<_ReelVM> _items = [
    _ReelVM(
      reel: const Reel(
        id: "1",
        videoUrl: "https://flutter.github.io/assets-for-api-docs/assets/videos/bee.mp4",
        username: "vibegram",
        caption: "First reel 🔥",
        likes: 12400,
        comments: 312,
      ),
      locked: true,
      requiredKey: AccessKeyLevel.silver,
    ),
    _ReelVM(
      reel: const Reel(
        id: "2",
        videoUrl: "https://flutter.github.io/assets-for-api-docs/assets/videos/butterfly.mp4",
        username: "Vinny",
        caption: "Swipe up for more",
        likes: 8800,
        comments: 201,
      ),
      locked: false,
      requiredKey: AccessKeyLevel.none,
    ),
  ];

  @override
  void initState() {
    super.initState();

    for (int i = 0; i < _items.length; i++) {
      _fired[i] = false;
      _fireCount[i] = _items[i].reel.likes;
    }

    // preload current + next
    _ensureController(0);
    _ensureController(1);
  }

  @override
  void dispose() {
    _muteTimer?.cancel();
    _pageController.dispose();
    for (final c in _controllers.values) {
      c.dispose();
    }
    super.dispose();
  }

  bool _hasAccess(_ReelVM item) {
    if (!item.locked) return true;
    return _viewerKey.index >= item.requiredKey.index;
  }

  Future<void> _ensureController(int i) async {
    if (i < 0 || i >= _items.length) return;
    if (_controllers.containsKey(i) || _initializing.contains(i)) return;

    _initializing.add(i);

    final url = _items[i].reel.videoUrl;
    final c = VideoPlayerController.networkUrl(Uri.parse(url));
    _controllers[i] = c;

    try {
      await c.initialize();
      await c.setLooping(true);
      await c.setVolume(_muted ? 0 : 1);

      // autoplay only current
      if (mounted && i == _index && _hasAccess(_items[i])) {
        await c.play();
      }
      if (mounted) setState(() {});
    } catch (_) {
      if (mounted) setState(() {});
    } finally {
      _initializing.remove(i);
    }
  }

  void _disposeFar(int center) {
    // keep center +/- 2
    final keys = _controllers.keys.toList();
    for (final k in keys) {
      if ((k - center).abs() > 2) {
        _controllers[k]?.dispose();
        _controllers.remove(k);
        _initializing.remove(k);
      }
    }
  }

  void _pause(int i) {
    final c = _controllers[i];
    if (c != null && c.value.isInitialized) c.pause();
  }

  void _play(int i) {
    final c = _controllers[i];
    if (c != null && c.value.isInitialized) c.play();
  }

  void _onPageChanged(int newIndex) {
    _pause(_index);
    setState(() => _index = newIndex);

    _ensureController(newIndex);
    _ensureController(newIndex + 1);
    _ensureController(newIndex - 1);
    _ensureController(newIndex + 2);
    _disposeFar(newIndex);

    // autoplay if access
    if (_hasAccess(_items[newIndex])) {
      _play(newIndex);
    }
  }

  void _toggleMute() async {
    setState(() {
      _muted = !_muted;
      _showMuteOverlay = true;
    });

    for (final c in _controllers.values) {
      if (c.value.isInitialized) {
        await c.setVolume(_muted ? 0 : 1);
      }
    }

    _muteTimer?.cancel();
    _muteTimer = Timer(const Duration(milliseconds: 700), () {
      if (!mounted) return;
      setState(() => _showMuteOverlay = false);
    });
  }

  void _togglePlayPause() {
    final c = _controllers[_index];
    if (c == null || !c.value.isInitialized) return;
    if (c.value.isPlaying) {
      c.pause();
    } else {
      if (_hasAccess(_items[_index])) c.play();
    }
    setState(() {});
  }

  void _fire() {
    final was = _fired[_index] ?? false;
    setState(() {
      _fired[_index] = !was;
      _fireCount[_index] = (_fireCount[_index] ?? 0) + (!was ? 1 : -1);
    });
    if (!kIsWeb) HapticFeedback.lightImpact();
  }

  @override
  Widget build(BuildContext context) {
    final item = _items[_index];
    final hasAccess = _hasAccess(item);

    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        children: [
          PreloadPageView.builder(
            controller: _pageController,
            preloadPagesCount: 2,
            scrollDirection: Axis.vertical,
            onPageChanged: _onPageChanged,
            itemCount: _items.length,
            itemBuilder: (context, i) {
              final vm = _items[i];
              final c = _controllers[i];

              return _ReelPage(
                vm: vm,
                controller: c,
                muted: _muted,
                showMuteOverlay: _showMuteOverlay && i == _index,
                fired: _fired[i] ?? false,
                fireCount: _fireCount[i] ?? vm.reel.likes,
                viewerKey: _viewerKey,
                hasAccess: _hasAccess(vm),
                onToggleMute: _toggleMute,
                onTogglePlayPause: _togglePlayPause,
                onFire: () {
                  if (i == _index) _fire();
                },
                onToggleDebug: () => setState(() => _debug = !_debug),
              );
            },
          ),

          // Top bar
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 10, 14, 0),
              child: Row(
                children: [
                  GestureDetector(
                    onLongPress: () => setState(() => _debug = !_debug),
                    child: const Text(
                      'Reels',
                      style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w700),
                    ),
                  ),
                  const Spacer(),
                  // Cycle key level for testing (no backend)
                  IconButton(
                    tooltip: 'Cycle viewer key (debug)',
                    onPressed: () {
                      setState(() {
                        _viewerKey = switch (_viewerKey) {
                          AccessKeyLevel.none => AccessKeyLevel.silver,
                          AccessKeyLevel.silver => AccessKeyLevel.gold,
                          AccessKeyLevel.gold => AccessKeyLevel.none,
                        };
                      });
                    },
                    icon: const Icon(Icons.vpn_key_outlined, color: Colors.white),
                  ),
                  IconButton(
                    onPressed: _toggleMute,
                    icon: Icon(_muted ? Icons.volume_off : Icons.volume_up, color: Colors.white),
                  ),
                ],
              ),
            ),
          ),

          // Debug overlay
          if (_debug)
            Positioned(
              left: 12,
              bottom: 12,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                decoration: BoxDecoration(
                  color: Colors.black.withOpacity(0.55),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  'DEBUG: idx=$_index cached=${_controllers.keys.toList()..sort()} '
                  'muted=$_muted access=$hasAccess locked=${item.locked} required=${item.requiredKey.name} viewerKey=${_viewerKey.name}',
                  style: const TextStyle(color: Colors.white, fontSize: 11),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _ReelVM {
  final Reel reel;
  bool locked; // manual revoke later
  final AccessKeyLevel requiredKey;

  _ReelVM({
    required this.reel,
    required this.locked,
    required this.requiredKey,
  });
}

class _ReelPage extends StatelessWidget {
  final _ReelVM vm;
  final VideoPlayerController? controller;

  final bool muted;
  final bool showMuteOverlay;

  final bool fired;
  final int fireCount;

  final AccessKeyLevel viewerKey;
  final bool hasAccess;

  final VoidCallback onToggleMute;
  final VoidCallback onTogglePlayPause;
  final VoidCallback onFire;
  final VoidCallback onToggleDebug;

  const _ReelPage({
    required this.vm,
    required this.controller,
    required this.muted,
    required this.showMuteOverlay,
    required this.fired,
    required this.fireCount,
    required this.viewerKey,
    required this.hasAccess,
    required this.onToggleMute,
    required this.onTogglePlayPause,
    required this.onFire,
    required this.onToggleDebug,
  });

  @override
  Widget build(BuildContext context) {
    final c = controller;
    final initialized = c != null && c.value.isInitialized;

    // Later: gold-key viewers see a gold fire icon (switch emoji->icon then tint)
    final fireLabel = fireCount >= 1000 ? '${(fireCount / 1000).toStringAsFixed(1)}K' : '$fireCount';

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTogglePlayPause,
      onDoubleTap: onFire,
      onLongPress: onToggleDebug,
      child: Stack(
        fit: StackFit.expand,
        children: [
          // Video
          if (initialized)
            FittedBox(
              fit: BoxFit.cover,
              child: SizedBox(
                width: c!.value.size.width,
                height: c.value.size.height,
                child: VideoPlayer(c),
              ),
            )
          else
            const Center(child: CircularProgressIndicator()),

          // Dark gradient for readability
          Container(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.bottomCenter,
                end: Alignment.center,
                colors: [Color(0xAA000000), Color(0x00000000)],
              ),
            ),
          ),

          // Lock badge
          Positioned(
            top: 70,
            right: 14,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
              decoration: BoxDecoration(
                color: Colors.black.withOpacity(0.55),
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                vm.locked ? '🔒 ${vm.requiredKey.name.toUpperCase()}' : '🔓 OPEN',
                style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w600),
              ),
            ),
          ),

          // If no access, show overlay
          if (!hasAccess)
            Positioned.fill(
              child: Container(
                color: Colors.black.withOpacity(0.55),
                alignment: Alignment.center,
                child: const Text(
                  '🔒 Locked content\n(Request key next)',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w600),
                ),
              ),
            ),

          // Mute overlay
          if (showMuteOverlay)
            Center(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                decoration: BoxDecoration(
                  color: const Color(0xAA000000),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(muted ? Icons.volume_off : Icons.volume_up, color: Colors.white),
                    const SizedBox(width: 8),
                    Text(muted ? 'Muted' : 'Sound on', style: const TextStyle(color: Colors.white)),
                  ],
                ),
              ),
            ),

          // Bottom-left meta
          Positioned(
            left: 14,
            right: 84,
            bottom: 22,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '@${vm.reel.username}',
                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 16),
                ),
                const SizedBox(height: 6),
                Text(
                  vm.reel.caption,
                  style: const TextStyle(color: Colors.white, fontSize: 13),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),

          // Right-side actions
          Positioned(
            right: 12,
            bottom: 22,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                _CircleAction(
                  onTap: onToggleMute,
                  icon: muted ? Icons.volume_off : Icons.volume_up,
                  label: 'Sound',
                ),
                const SizedBox(height: 14),

                // 🔥 fire
                GestureDetector(
                  onTap: onFire,
                  child: Column(
                    children: [
                      const Text('🔥', style: TextStyle(fontSize: 28)),
                      const SizedBox(height: 6),
                      Text(fireLabel, style: const TextStyle(color: Colors.white, fontSize: 12)),
                    ],
                  ),
                ),

                const SizedBox(height: 14),
                _CircleAction(
                  onTap: () {},
                  icon: Icons.chat_bubble_outline,
                  label: '${vm.reel.comments}',
                ),
                const SizedBox(height: 14),
                _CircleAction(
                  onTap: () {},
                  icon: Icons.send_outlined,
                  label: 'Share',
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _CircleAction extends StatelessWidget {
  final VoidCallback onTap;
  final IconData icon;
  final String label;

  const _CircleAction({
    required this.onTap,
    required this.icon,
    required this.label,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        InkResponse(
          onTap: onTap,
          radius: 28,
          child: Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              color: const Color(0x22FFFFFF),
              borderRadius: BorderRadius.circular(999),
              border: Border.all(color: const Color(0x33FFFFFF)),
            ),
            child: Icon(icon, color: Colors.white),
          ),
        ),
        const SizedBox(height: 6),
        Text(label, style: const TextStyle(color: Colors.white, fontSize: 12)),
      ],
    );
  }
}
