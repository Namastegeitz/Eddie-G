# Google Play graphics

Captured from the real game on 14 Dec 2026 (Medium graphics, the bot
playing), so every picture shows what players get. Upload in this order: the
first two or three screenshots are what most people see.

| File | Size | Where it goes | Shows |
|---|---|---|---|
| `icon-512.png` | 512 x 512, 32-bit PNG | App icon | The blue poison dart frog under the canopy (the game's launcher icon; Play rounds the corners itself) |
| `feature-graphic.png` | 1024 x 500, no transparency | Feature graphic (required) | Icon, title and "50 real animals. 22 rainforests." over the Amazon level |
| `phone/1-birds-eye.jpg` | 1080 x 1920 JPEG | Phone screenshot 1 | Bird's-eye view, Amazon Basin: ants, a caiman river, the Kapok Cathedral canopy ahead |
| `phone/2-first-person.jpg` | 1080 x 1920 JPEG | Phone screenshot 2 | First person in Borneo: logging trucks and a river ahead |
| `phone/3-from-behind.jpg` | 1080 x 1920 JPEG | Phone screenshot 3 | The view from behind in the Daintree |
| `phone/4-congo.jpg` | 1080 x 1920 JPEG | Phone screenshot 4 | First person under the Congo Basin's Mbau giants, with a forest elephant ahead |
| `phone/5-animals.jpg` | 1080 x 1920 JPEG | Phone screenshot 5 | The animal collection (50 animals, each with an ability) |
| `tablet/1-birds-eye.jpg`, `2-first-person.jpg`, `3-from-behind.jpg`, `4-animals.jpg` | 1440 x 2560 JPEG (9:16) | 7-inch **and** 10-inch tablet screenshots (optional; Google accepts 9:16 for both, 4 or more) | The same moments at tablet resolution (Amazon, Borneo, Daintree, animals) |

Rules checked (14 Dec 2026): icon 512 x 512 up to 1 MB; feature graphic
1024 x 500 JPEG or 24-bit PNG without transparency; 2 to 8 phone screenshots,
9:16, sides 320 to 3,840 px; 3 or more at 1080 x 1920 or larger make the game
eligible for Google's game recommendations; tablet screenshots 1,080 to 7,680
px. No prices, "free", rankings or other games' names in any picture.

**AI label:** some animals' 3D bodies (seen in the from-behind and first-person
shots) were first made with an AI text-to-3D tool and then adjusted. If Play
Console offers the AI-generated label on store graphics, tick it for those
pictures (or all of them, to be safe).

Re-make them any time: `apps/CANOPY-CROSSING/tools/capture.sh <out.png> 150 1080x1920 -- --skip-tutorial --skip-intros --graphics=medium --play=journey,amazon,4 --autoplay`
(add `--fpv` or `--chase` for the other views).
