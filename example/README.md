# spotlightr_player_example

An app to try `spotlightr_player` on its own, on iOS, Android, and macOS.

```bash
cd example
flutter run
```

The first screen has a field for any `https://<account>.spotlightr.com/watch/<id>` link,
shortcuts for a video link, a missing video (error state) and a link that is not from
Spotlightr, and a switch between the default theme and a theme that replaces every builder.
The preset links are placeholders: paste a real Spotlightr link to watch a video. Submitting
opens the player on a new screen, with a checklist of what to check (fullscreen, scrolling,
pausing when covered and in the background).

The player draws its own controls over the video: play/pause, ±10 s, time, a progress bar
split by chapter, the current chapter tag, fullscreen and playback speed. Chapters open in a
bottom sheet and, in fullscreen, in a panel beside the video.
