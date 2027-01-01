# Read Apple's dictionaries through private Dictionary Services calls

The public `DCSCopyTextDefinition` call cannot choose a dictionary and returns flat text that we could not parse reliably. We use undocumented calls to select the Oxford Chinese–English and New Oxford American dictionaries by identifier and read their tagged XHTML, keeping the public call as a plain-text fallback.

## Considered Options

- Open data (CC-CEDICT, ECDICT): stable and documented, but clearly lower quality.
- Public call only: cannot reach Oxford's Chinese translations for English words.

## Consequences

- A macOS update can break lookup without warning.
- The app cannot ship on the Mac App Store.
- Users need both dictionaries downloaded through Dictionary.app.
- We read entries from the user's Mac and never redistribute dictionary content.
