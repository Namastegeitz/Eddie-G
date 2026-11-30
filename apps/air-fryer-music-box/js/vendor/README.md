# Third-party code

| File | Library | Version | License | Source |
|---|---|---|---|---|
| `lamejs.js` | lamejs (LAME MP3 encoder in JavaScript), ESM build | 1.2.7 (`@breezystack/lamejs`) | LGPL-3.0 (`lamejs-LICENSE.txt`) | https://github.com/shijinyu/lamejs |
| `mp4-muxer.js` | mp4-muxer | 5.2.2 | MIT (`mp4-muxer-LICENSE.txt`) | https://github.com/Vanilagy/mp4-muxer |

Both files are unmodified copies of the published packages. lamejs is loaded
as its own module (`js/encode.js` imports it only when an MP3 is made), so it
can be swapped for another build of the library without changing the app.
