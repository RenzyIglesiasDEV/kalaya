# Island start override

Set Kalaya's **Beta Test > Start Island** in the Inspector before running the game.

- **1:** normal intro, tutorial, and saved-profile progression.
- **2–6:** start directly on that island, with only the earlier island missions
  completed and the selected island's mission active.

For **6**, missions `find_elder`, `find_book`, `find_pages`, `help_fishermen`, and
`ancestral_land` are completed. Kalaya spawns on Island 6 with the book, Moon Dash,
and Spirit Sight unlocked; five moons have been eaten, barriers 1–6 are open, and
the first `waves_of_undead` wave starts. Bakunawa still waits until those waves are
completed.

The override applies to **New Game** and **Continue**. On Continue, loaded level,
XP, and inventory are retained while campaign progress is set to the selected
start. That progress is saved to the active profile. Death/checkpoint retries
continue using their normal checkpoint rules.

Spawn lookup prefers an island's custom `spawn` Marker3D, then
`Spawn_<number>_Target`. It does not use the Area3D node origin, which can lie below
the visible island.
