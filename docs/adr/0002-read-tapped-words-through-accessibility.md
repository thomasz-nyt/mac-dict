# Read tapped words through Accessibility, not screen capture

A three-finger tap is detected with the private MultitouchSupport framework, and the word under the pointer is read through Accessibility. We rejected screen capture with text recognition because we do not want the app to need Screen Recording permission, accepting that words in images and scanned pages cannot be read.

## Consequences

- Chrome gives word positions only after `AXEnhancedUserInterface` is set on the app, and takes a moment to build them. This changes the other app's behaviour until it quits.
- Character-at-position returned the first word every time in Chrome, so word bounds are checked instead.
- System Look up on three-finger tap must be turned off, or both react.
- The word under the pointer wins. Selected text can be left over from earlier, so it counts only when the pointer is on the selection.
- Some apps report no word positions and no selection. Only there, and only over plain text, we double-click the word, copy it and restore the clipboard. This clicks in the other app, which we otherwise avoid.
- Herdr exposes no text. There a tap copies the existing selection and never clicks, because programs inside a terminal react to clicks.
