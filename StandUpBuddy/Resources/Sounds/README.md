# Sound Files

This directory should contain audio files for phase transition alerts.

## Adding Custom Sounds

The app supports the following audio formats:
- `.aiff` (recommended for macOS)
- `.wav`
- `.mp3`
- `.caf`

### How to Add Sounds

1. Place your audio files in this directory
2. Name them descriptively (e.g., `Chime.aiff`, `Bell.wav`, `Gentle.mp3`)
3. The sound names will appear in the Preferences → Sound Selection dropdown
4. Select your preferred sounds for work end and break end notifications

### Recommended Bundled Sounds

For a good out-of-the-box experience, consider adding these sounds:

- **Chime.aiff** - Clear, pleasant chime (default for work end)
- **Soft.aiff** - Gentle, calming tone (default for break end)
- **Bell.aiff** - Classic bell sound
- **Ding.aiff** - Short, crisp notification

You can find free sound effects from:
- macOS system sounds: `/System/Library/Sounds/`
- [Freesound.org](https://freesound.org)
- [Zapsplat](https://www.zapsplat.com)

### Notes

- Keep sound files short (1-3 seconds recommended)
- Test sounds using the Preview button in Preferences
- If a selected sound is not found, the app will silently skip playback (no crash)
