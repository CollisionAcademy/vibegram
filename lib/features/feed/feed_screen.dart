import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Key levels (stub now; wire later via Firestore / your access system)
enum AccessKeyLevel { none, silver, gold }

class FeedScreen extends StatefulWidget {
  const FeedScreen({super.key});

  @override
  State<FeedScreen> createState() => _FeedScreenState();
}

class _FeedScreenState extends State<FeedScreen> with TickerProviderStateMixin {
  // Debug overlay toggle (works on emulator + device)
  bool _debug = true;

  // Later: viewerKeyLevel should be resolved per creator (per person).
  // For now: global stub so you can test gold/silver UI quickly.
  AccessKeyLevel _viewerKeyLevel = AccessKeyLevel.none;

  final List<_Post> _posts = _mockPosts();

  // local "fired" state
  final Set<String> _viewerFired = {};

  // ember burst controller per-post (cheap, no packages)
  final Map<String, AnimationController> _burst = {};

  AnimationController _burstCtrl(String postId) {
    return _burst.putIfAbsent(
      postId,
      () => AnimationController(vsync: this, duration: const Duration(milliseconds: 520)),
    );
  }

  @override
  void dispose() {
    for (final c in _burst.values) {
      c.dispose();
    }
    super.dispose();
  }

  void _toggleFire(_Post post) {
    final was = _viewerFired.contains(post.id);

    setState(() {
      if (was) {
        _viewerFired.remove(post.id);
        post.fireCount = math.max(0, post.fireCount - 1);
      } else {
        _viewerFired.add(post.id);
        post.fireCount += 1;
      }
    });

    if (!kIsWeb) HapticFeedback.lightImpact();

    final c = _burstCtrl(post.id);
    c.forward(from: 0);
  }

  void _toggleLock(_Post post) {
    setState(() => post.locked = !post.locked);
  }

  // Viewer access stub: later you’ll compute this per creator/per post.
  bool _viewerHasAccess(_Post post) {
    if (!post.locked) return true;
    // If locked, require at least requiredKey
    return _viewerKeyLevel.index >= post.requiredKey.index;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF6F6F8),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        surfaceTintColor: Colors.white,
        title: GestureDetector(
          onLongPress: () => setState(() => _debug = !_debug),
          child: const Text(
            'Home',
            style: TextStyle(color: Colors.black, fontWeight: FontWeight.w600),
          ),
        ),
        actions: [
          // Quick test knob: cycle viewer key levels without backend
          IconButton(
            tooltip: 'Cycle viewer key (debug)',
            onPressed: () {
              setState(() {
                _viewerKeyLevel = switch (_viewerKeyLevel) {
                  AccessKeyLevel.none => AccessKeyLevel.silver,
                  AccessKeyLevel.silver => AccessKeyLevel.gold,
                  AccessKeyLevel.gold => AccessKeyLevel.none,
                };
              });
            },
            icon: const Icon(Icons.vpn_key_outlined, color: Colors.black),
          ),
          IconButton(
            tooltip: 'DMs',
            onPressed: () {},
            icon: const Icon(Icons.send_outlined, color: Colors.black),
          ),
        ],
      ),
      body: Stack(
        children: [
          CustomScrollView(
            slivers: [
              SliverToBoxAdapter(
                child: _StoriesRow(),
              ),
              SliverPadding(
                padding: const EdgeInsets.only(bottom: 24, top: 10),
                sliver: SliverList.separated(
                  itemCount: _posts.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 12),
                  itemBuilder: (context, i) {
                    final post = _posts[i];
                    final fired = _viewerFired.contains(post.id);
                    final hasAccess = _viewerHasAccess(post);
                    final burst = _burstCtrl(post.id);

                    return _PostCard(
                      post: post,
                      fired: fired,
                      viewerKey: _viewerKeyLevel,
                      hasAccess: hasAccess,
                      burst: burst,
                      debug: _debug,
                      onFire: () => _toggleFire(post),
                      onToggleLock: () => _toggleLock(post),
                      onRequestKey: () {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Request Key (stub) — will create request later'),
                            duration: Duration(milliseconds: 900),
                          ),
                        );
                      },
                    );
                  },
                ),
              ),
            ],
          ),

          if (_debug)
            Positioned(
              left: 12,
              bottom: 12,
              child: _DebugChip(
                text: 'DEBUG: viewerKey=${_viewerKeyLevel.name} | long-press title to hide',
              ),
            ),
        ],
      ),
    );
  }
}

/// ------------------------------ UI Pieces ------------------------------

class _StoriesRow extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final stories = const ['You', 'ava', 'noah', 'mila', 'leo', 'zoe', 'jay', 'lina'];
    return Container(
      color: Colors.white,
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: SizedBox(
        height: 96,
        child: ListView.separated(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          scrollDirection: Axis.horizontal,
          itemCount: stories.length,
          separatorBuilder: (_, __) => const SizedBox(width: 10),
          itemBuilder: (context, i) {
            final name = stories[i];
            final isYou = i == 0;
            return SizedBox(
              width: 70,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Stack(
                    clipBehavior: Clip.none,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(2.5),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: isYou ? Colors.grey.shade300 : const Color(0xFFFF3B7A),
                            width: 2,
                          ),
                        ),
                        child: CircleAvatar(
                          radius: 24,
                          backgroundColor: const Color(0xFFEFEFF0),
                          child: const Icon(Icons.person, color: Colors.grey),
                        ),
                      ),
                      if (isYou)
                        Positioned(
                          right: -2,
                          bottom: -2,
                          child: Container(
                            decoration: BoxDecoration(
                              color: const Color(0xFF2E7DFF),
                              shape: BoxShape.circle,
                              border: Border.all(color: Colors.white, width: 2),
                            ),
                            child: const Icon(Icons.add, size: 16, color: Colors.white),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(name, style: const TextStyle(fontSize: 12, color: Colors.black87)),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

class _PostCard extends StatelessWidget {
  final _Post post;
  final bool fired;
  final AccessKeyLevel viewerKey;
  final bool hasAccess;
  final AnimationController burst;
  final bool debug;

  final VoidCallback onFire;
  final VoidCallback onToggleLock;
  final VoidCallback onRequestKey;

  const _PostCard({
    required this.post,
    required this.fired,
    required this.viewerKey,
    required this.hasAccess,
    required this.burst,
    required this.debug,
    required this.onFire,
    required this.onToggleLock,
    required this.onRequestKey,
  });

  @override
  Widget build(BuildContext context) {
    final isWide = MediaQuery.of(context).size.width >= 800;

    // Gold viewers later can get gold fire styling in a non-emoji icon.
    final Color burstAccent = (viewerKey == AccessKeyLevel.gold)
        ? const Color(0xFFD4AF37)
        : const Color(0xFFFF6A00);

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 760),
        child: Container(
          margin: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0xFFE9E9EA)),
            boxShadow: const [
              BoxShadow(
                blurRadius: 14,
                offset: Offset(0, 6),
                color: Color(0x0A000000),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Header
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 10, 8, 10),
                child: Row(
                  children: [
                    const CircleAvatar(
                      radius: 18,
                      backgroundColor: Color(0xFFEFEFF0),
                      child: Icon(Icons.person, color: Colors.grey),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(post.username,
                              style: const TextStyle(fontWeight: FontWeight.w600)),
                          const SizedBox(height: 2),
                          Text(post.timeAgo,
                              style: const TextStyle(fontSize: 12, color: Colors.black54)),
                        ],
                      ),
                    ),
                    Text(post.locked ? '🔒' : '🔓', style: const TextStyle(fontSize: 16)),
                    IconButton(
                      onPressed: () {},
                      icon: const Icon(Icons.more_horiz, color: Colors.black54),
                    ),
                  ],
                ),
              ),

              // Media
              ClipRRect(
                borderRadius: isWide ? BorderRadius.circular(14) : BorderRadius.zero,
                child: Stack(
                  children: [
                    ConstrainedBox(
                      constraints: BoxConstraints(maxHeight: isWide ? 520 : double.infinity),
                      child: AspectRatio(
                        aspectRatio: 4 / 5,
                        child: Image.network(
                          post.mediaUrl,
                          fit: BoxFit.cover,
                          errorBuilder: (_, __, ___) => Container(
                            color: const Color(0xFFEFEFF0),
                            child: const Center(child: Icon(Icons.image_not_supported_outlined)),
                          ),
                        ),
                      ),
                    ),

                    // Lock badge (emoji included)
                    Positioned(
                      left: 10,
                      top: 10,
                      child: _LockBadge(
                        locked: post.locked,
                        requiredKey: post.requiredKey,
                        onTap: onToggleLock,
                      ),
                    ),

                    // If no access, show blur-ish overlay + request key CTA (stub)
                    if (!hasAccess)
                      Positioned.fill(
                        child: Container(
                          color: Colors.black.withOpacity(0.45),
                          alignment: Alignment.center,
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Text(
                                '🔒 This post is locked',
                                style: TextStyle(color: Colors.white, fontSize: 16),
                              ),
                              const SizedBox(height: 10),
                              ElevatedButton.icon(
                                onPressed: onRequestKey,
                                icon: const Icon(Icons.vpn_key),
                                label: const Text('Request Key'),
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              ),

              // Actions
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                child: Row(
                  children: [
                    // 🔥 with embers
                    Stack(
                      clipBehavior: Clip.none,
                      children: [
                        InkWell(
                          borderRadius: BorderRadius.circular(12),
                          onTap: onFire,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
                            child: AnimatedScale(
                              duration: const Duration(milliseconds: 140),
                              scale: fired ? 1.10 : 1.0,
                              child: const Text('🔥', style: TextStyle(fontSize: 20)),
                            ),
                          ),
                        ),
                        Positioned(
                          left: -12,
                          top: -18,
                          child: IgnorePointer(
                            child: AnimatedBuilder(
                              animation: burst,
                              builder: (_, __) {
                                if (burst.value == 0) return const SizedBox.shrink();
                                return CustomPaint(
                                  size: const Size(64, 64),
                                  painter: _EmberPainter(t: burst.value, accent: burstAccent),
                                );
                              },
                            ),
                          ),
                        ),
                      ],
                    ),

                    IconButton(
                      onPressed: () {},
                      icon: const Icon(Icons.chat_bubble_outline, color: Colors.black87),
                    ),
                    IconButton(
                      onPressed: () {},
                      icon: const Icon(Icons.send_outlined, color: Colors.black87),
                    ),
                    const Spacer(),

                    // quick lock toggle button (same state)
                    IconButton(
                      onPressed: onToggleLock,
                      icon: Icon(post.locked ? Icons.lock_outline : Icons.lock_open,
                          color: Colors.black87),
                      tooltip: post.locked ? 'Locked' : 'Unlocked',
                    ),
                    IconButton(
                      onPressed: () {},
                      icon: const Icon(Icons.bookmark_border, color: Colors.black87),
                    ),
                  ],
                ),
              ),

              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14),
                child: Text('${post.fireCount} fires',
                    style: const TextStyle(fontWeight: FontWeight.w600)),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 6, 14, 12),
                child: Text(
                  '${post.username}  ${post.caption}',
                  style: const TextStyle(color: Colors.black87),
                ),
              ),

              if (debug)
                Padding(
                  padding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
                  child: _DebugChip(
                    text:
                        'post=${post.id} locked=${post.locked} required=${post.requiredKey.name} access=$hasAccess fired=$fired',
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _LockBadge extends StatelessWidget {
  final bool locked;
  final AccessKeyLevel requiredKey;
  final VoidCallback onTap;

  const _LockBadge({
    required this.locked,
    required this.requiredKey,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final bg = locked ? const Color(0xCC000000) : const Color(0xB3FFFFFF);
    final fg = locked ? Colors.white : Colors.black87;

    final label = locked ? '🔒 Locked' : '🔓 Open';
    final keyLabel = locked ? '• ${requiredKey.name.toUpperCase()}' : '• OPEN';

    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(999),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: locked ? const Color(0x22FFFFFF) : const Color(0x22000000)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(label, style: TextStyle(color: fg, fontWeight: FontWeight.w600, fontSize: 12)),
              const SizedBox(width: 8),
              Text(keyLabel, style: TextStyle(color: fg.withOpacity(0.85), fontSize: 11)),
            ],
          ),
        ),
      ),
    );
  }
}

/// Ember burst painter
class _EmberPainter extends CustomPainter {
  final double t; // 0..1
  final Color accent;
  _EmberPainter({required this.t, required this.accent});

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width * 0.50, size.height * 0.60);
    final tt = Curves.easeOutCubic.transform(t);
    final alpha = (1.0 - Curves.easeIn.transform(t)).clamp(0.0, 1.0);

    final count = 16;
    for (int i = 0; i < count; i++) {
      final a = (i / count) * math.pi * 2;
      final r = (size.width * 0.32) * tt * (0.7 + (i % 3) * 0.12);

      final dx = math.cos(a) * r;
      final dy = math.sin(a) * r - (size.height * 0.08 * tt); // upward drift

      final p = center + Offset(dx, dy);

      final emberSize = (3.8 - 2.6 * t).clamp(0.9, 3.8);
      final paint = Paint()
        ..color = accent.withOpacity(0.75 * alpha)
        ..style = PaintingStyle.fill;

      final glow = Paint()
        ..color = accent.withOpacity(0.22 * alpha)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8);

      canvas.drawCircle(p, emberSize * 1.9, glow);
      canvas.drawCircle(p, emberSize, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _EmberPainter oldDelegate) {
    return oldDelegate.t != t || oldDelegate.accent != accent;
  }
}

class _DebugChip extends StatelessWidget {
  final String text;
  const _DebugChip({required this.text});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: Colors.black.withOpacity(0.55),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(text, style: const TextStyle(color: Colors.white, fontSize: 11)),
    );
  }
}

/// ------------------------------ Models + mock data ------------------------------

class _Post {
  final String id;
  final String username;
  final String timeAgo;
  final String mediaUrl;
  final String caption;

  int fireCount;

  // Lock system stubs
  bool locked; // manual revoke only later
  final AccessKeyLevel requiredKey;

  _Post({
    required this.id,
    required this.username,
    required this.timeAgo,
    required this.mediaUrl,
    required this.caption,
    required this.fireCount,
    required this.locked,
    required this.requiredKey,
  });
}

List<_Post> _mockPosts() => [
      _Post(
        id: 'p1',
        username: 'ava',
        timeAgo: '2h ago',
        mediaUrl: 'https://picsum.photos/seed/vibegram_feed_1/1200/1200',
        caption: 'Weekend vibes ☁️',
        fireCount: 12400,
        locked: true,
        requiredKey: AccessKeyLevel.silver,
      ),
      _Post(
        id: 'p2',
        username: 'Vinny',
        timeAgo: '5h ago',
        mediaUrl: 'https://picsum.photos/seed/vibegram_feed_2/1200/1200',
        caption: 'Testing Vibegram 🔥',
        fireCount: 8880,
        locked: false,
        requiredKey: AccessKeyLevel.none,
      ),
      _Post(
        id: 'p3',
        username: 'mila',
        timeAgo: '1d ago',
        mediaUrl: 'https://picsum.photos/seed/vibegram_feed_3/1200/1200',
        caption: 'Cozy morning ☕',
        fireCount: 421,
        locked: true,
        requiredKey: AccessKeyLevel.gold,
      ),
    ];
