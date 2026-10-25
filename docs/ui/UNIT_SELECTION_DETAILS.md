# Selection inspector

The selected-unit panel now shows current/max HP and an actual state for one owned worker. Hover reveals its equipment and cargo. Groups show total HP, injured members, carrying members and workers approaching equipment. Facts refresh on the existing 0.25 second controller poll and on selection changes. No simulation commands, actor serialization, path searches or item-ID allocation occur during capture.

Foreign, dead, freed and duplicate actors are omitted. Clearing selection clears prior data. The panel relayouts on minimum-size changes, preserving the gap above task cards in UI scales 0.75/1/1.25/1.5.

`output/m8-selection-details-verified.json`: five CPU/GPU profiles PASS, including 13 value checks and 15 live HUD checks, automatic targeting input, unit order input and UI scaling. First GPU attempt caught the missing relayout at scale 0.75 and remains in `output/m8-selection-details-first.json`. Actual D3D12 capture: `output/unit-selection-details.png`, visually checked.
