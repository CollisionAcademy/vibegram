class Reel {
  final String id;
  final String videoUrl; // can be mp4 url or asset later
  final String username;
  final String caption;
  final int likes;
  final int comments;

  const Reel({
    required this.id,
    required this.videoUrl,
    required this.username,
    required this.caption,
    required this.likes,
    required this.comments,
  });
}
