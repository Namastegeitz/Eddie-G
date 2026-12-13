EDDIE G: GOOGLE PLAY DEVELOPER KIT
Made 2 December 2026

WHAT'S INSIDE                                   WHERE IT GOES
1-developer-icon-512x512.png                    Play developer profile > Developer icon
   512 x 512, 32-bit PNG (Google's spec)
2-header-image-4096x2304.jpg                    Play developer profile > Header image
   4096 x 2304 JPG, no transparency (Google's spec)
3-promotional-text.txt                          Play developer profile > Promotional text
   136 characters (limit 140)
4-website.txt                                   Play developer profile > Website address
5-app-for-google-play/AlienSudoku-1.3.0-play.aab
                                                Play Console > your app > Test and release >
                                                a testing track > Create new release > Upload

DO IT IN THIS ORDER
1. Upload the app (file 5) first. Google only opens the developer profile once you
   have at least one app published on Google Play. A new personal account must run
   a closed test with 12 testers for 14 days, then apply for production.
2. When Alien Protocol is live, open Play Console:
   Manage account > Account details > Play developer profile
3. Add the icon, the header image, the promotional text and the website.
   Featured app: Alien Protocol. Save.
4. Google says the page can take up to 1 hour to preview and up to 24 hours to show.

ON YOUR PHONE
- Unzip: open this zip in the Files app and tap Extract.
- Use Chrome at play.google.com/console. If a button is hidden, tap the three dots
  and turn on "Desktop site".
- When Play asks for a file, tap Browse, then Downloads (or wherever you extracted it).

THE APP FILE
- Package: com.eddieg.aliensudoku. Version 1.3.0 (version code 4). Targets Android 16 (API 36).
- Signed with your upload key (CN=Alien Protocol). Google's Play App Signing does the rest.
- Keep alien-sudoku-upload.jks and its password safe and private. Every future update
  must be signed with that same key.
- The .aab is for Google Play only. To try the game on your own phone, use the .apk
  in the extras zip.

THE ICON AND HEADER
- Icon: your pick, round 2 #8 (Planet horizon) in #6's gold and velvet.
- Header: the same saucer lifting a glyph board off a velvet planet while a small
  alien waves from a rock and two eyes peek out of a crater. No text, and the story
  sits in the middle, so phone crops keep it.

EXTRAS ZIP
- header-image-4096x2304.png: the same header as a 24-bit PNG, if you prefer PNG
- icon-preview.png: the icon in Play's circle and at small sizes
- AlienSudoku-1.3.0.apk: install on your own Android phone to try the game
- icon-round1-choices.jpg / icon-round2-choices.jpg: the 25 and 15 options you chose from

SENDING IT
In the Files app, long-press the zip > Share > Gmail (or any mail app).
Gmail attaches files up to 25 MB. This kit is about 18 MB, so it should attach as is.
The extras zip is about 24 MB, right at the limit, so Gmail may turn it into a
Google Drive link. Either way works.
