# The Last Light — 29-second death cutscene

A lethal hit starts this movie before the existing checkpoint choices. It uses
`Assets/Audio/ending_over.mp3` throughout and keeps the score playing quietly under
the final game-over menu.

| Time | Picture |
| --- | --- |
| 0–7 s | Pull back from Kalaya as the sky, world lighting, and remaining moons fade into abyssal darkness. The Moonblade remains lit. |
| 7–11 s | Fade through black, revealing Kalaya alone in a black void. |
| 11–16 s | Slowly orbit toward Kalaya, standing with the Moonblade in hand. |
| 16–22 s | Push closer as the blue blade light reveals the lonely silhouette. |
| 22–27.5 s | Pull away. The blade emission, its light, and the last rim light fade completely. |
| 27.5–29 s | Hold on total blackness, then show Game Over, Checkpoint, and Return to Lobby. |

Dialogue uses the same readable yellow Montserrat SemiBold font as the restored ending,
with English and Tagalog text and space for wrapped lines on mobile screens.
Skip Cinematic or Escape becomes available after 1.5 seconds.

Gameplay and quest timers pause immediately on death. The director, idle pose,
audio, and death choices continue processing while paused. Pending attacks are
cancelled. The darkness is a death presentation: it does not overwrite completed
quests, rescue statistics, inventory, or the saved campaign ending. Checkpoint and
lobby choices retain their existing save behavior. Temporary lighting, blade
material, camera, and environment changes are cleaned up when leaving the scene.
