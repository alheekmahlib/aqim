part of '../../prayers.dart';

class PlayButton extends StatelessWidget {
  final List<AdhanData> adhanData;
  final int index;

  /// لون الرمز فوق بطاقات الأندلس؛ وبدونه يبقى الرمز بألوانه.
  final Color? color;

  PlayButton({
    super.key,
    required this.adhanData,
    required this.index,
    this.color,
  });

  Widget _icon(String path) => color == null
      ? customSvg(path, height: 26)
      : customSvgWithColor(path, height: 26, color: color);

  final notificationCtrl = PrayersNotificationsCtrl.instance;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 40,
      child: Stack(
        alignment: Alignment.center,
        children: [
          StreamBuilder<PlayerState>(
            stream: notificationCtrl.state.audioPlayer.playerStateStream,
            builder: (context, snapshot) {
              final playerState = snapshot.data;
              final isCurrentlyPlaying =
                  notificationCtrl.state.currentlyPlayingIndex.value == index;
              final isPlaying = playerState?.playing ?? false;

              if (playerState?.processingState == ProcessingState.buffering &&
                  isCurrentlyPlaying) {
                return const CircularProgressIndicator(
                  constraints: BoxConstraints(maxWidth: 20.0, maxHeight: 20.0),
                );
              } else if (isCurrentlyPlaying && isPlaying) {
                return IconButton(
                  icon: _icon(SvgPath.svgPrayerPauseArrow),
                  onPressed: () {
                    notificationCtrl.state.audioPlayer.pause();
                    notificationCtrl.state.currentlyPlayingIndex.value = null;
                  },
                );
              } else {
                return IconButton(
                  icon: _icon(SvgPath.svgPrayerPlayArrow),
                  onPressed: () async {
                    notificationCtrl.state.currentlyPlayingIndex.value = index;
                    await notificationCtrl.playButtonOnTap(adhanData, index);
                  },
                );
              }
            },
          ),
        ],
      ),
    );
  }
}
