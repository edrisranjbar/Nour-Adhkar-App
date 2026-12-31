# Quran reader appearance and focus mode

Tapping the reading surface toggles focus mode. The toolbar slides up and the active audio controls slide down. They slide back in on the next tap. The toolbar overlays the surah selector in a shared 58 dp row. Sliding it away reveals the surah name without moving the verses or leaving a blank strip. The selected page color continues behind the status bar in focus mode. Recitation continues, and Back exits focus mode first.

A long press on verse text opens translation and verse actions. Swiping remains page navigation. Tap the revealed surah name to open the picker in focus mode. With the toolbar visible, use its menu instead. The page number stays available in either mode. Gesture callbacks use updated state so tapping repeatedly can restore the controls.

The toolbar and audio card move on graphics layers. Their layout heights stay stable, including when recitation starts while the controls are hidden. The Android accessibility tree hides the controls in focus mode.

See [the Madani reader layout](quran-madani-migration.md) for line fitting, typography, and surah heading behavior.
