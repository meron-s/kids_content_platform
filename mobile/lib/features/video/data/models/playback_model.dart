class PlaybackModel {
  final String playbackUrl;
  final int expiresIn;
  final String videoId;
  final String title;

  PlaybackModel({
    required this.playbackUrl,
    required this.expiresIn,
    required this.videoId,
    required this.title,
  });

  factory PlaybackModel.fromJson(Map<String, dynamic> json, String videoId, String title) {
    return PlaybackModel(
      playbackUrl: json['playbackUrl'] as String? ?? '',
      expiresIn: (json['expiresIn'] as num?)?.toInt() ?? 3600,
      videoId: videoId,
      title: title,
    );
  }
}
