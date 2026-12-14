# Sources (Google's own pages, read on 14 December 2026)

Re-checked for this kit on 14 Dec 2026. Three things had changed since the
17 Nov research in `apps/CANOPY-CROSSING/LAUNCH/google-play/requirements.md`:
Play Billing Library 8 is now the minimum (7 was retired 1 Nov 2026); crash
reports go under the **Analytics** purpose in Data safety; Play Console no
longer imports products from CSV (since May 2025).

| Topic | What it says (short) | Page |
|---|---|---|
| Testing before production | Personal accounts made after 13 Nov 2023: closed test, 12+ testers opted in for the last 14 days; then Apply for production; review usually 7 days or less | https://support.google.com/googleplay/android-developer/answer/14151465 |
| Creating a personal account | 18+, US$25, ID check, contact verification, device verification in the Play Console app | https://support.google.com/googleplay/android-developer/answer/6112435 · /answer/13628312 · /answer/14316361 · /answer/14177239 |
| Developer verification | Apps registered automatically in most cases; check the verification page | https://support.google.com/googleplay/android-developer/answer/16984799 · https://developer.android.com/developer-verification |
| Trader status (EU DSA) | Declare at sign-up (new accounts); selling items makes you a trader; details shown from 1 Mar 2027; terms link per app | https://support.google.com/googleplay/android-developer/answer/17594752 |
| Payments profile, merchant account | Legal name, physical address, bank in the same country; verification up to 5 days | https://support.google.com/googleplay/android-developer/answer/3092739 · /answer/7161426 |
| Service fees | 10% + 5% billing fee (EEA, UK, US, AU, JP) on the first US$1M; 15% elsewhere with the 15% tier | https://support.google.com/googleplay/android-developer/answer/112622 |
| Target API level | API 36 for new apps and updates since 31 Aug 2026 | https://support.google.com/googleplay/android-developer/answer/11926878 |
| Play Billing Library deadlines | 7 retired (1 Nov 2026); 8 accepted until 31 Aug 2027; 9 until 31 Aug 2028 | https://developer.android.com/google/play/billing/deprecation-faq |
| Godot Google Play Billing plugin | v3.3.0 (27 Jul 2026), billing-ktx 9.1.0, Godot 4.2+ | https://github.com/godot-sdk-integrations/godot-google-play-billing |
| One-time products | Product IDs: lowercase letters, numbers, `_` and `.`; can't change or reuse; purchase options; CSV import ended May 2025 | https://support.google.com/googleplay/android-developer/answer/16430488 · /answer/1153481 |
| Data safety | Data collected by Google Play's billing needn't be declared; crash logs and diagnostics are "App info and performance"; purpose Analytics covers "monitor app health, diagnose and fix bugs or crashes" | https://support.google.com/googleplay/android-developer/answer/10787469 |
| Families policy | Privacy policy; no AAID or device identifiers from children; non-ad SDKs must be approved for child-directed use or collect nothing; no manipulative purchase tactics | https://support.google.com/googleplay/android-developer/answer/9893335 · /answer/11043825 |
| Privacy policy | Link in Play Console and inside the app; public, not a PDF | https://support.google.com/googleplay/android-developer/answer/10144311 |
| Content ratings (IARC) | Required; questionnaire inside Play Console | https://support.google.com/googleplay/android-developer/answer/188189 |
| Store graphics | Icon 512x512 32-bit PNG ≤1 MB; feature graphic 1024x500 no alpha; 2-8 phone screenshots; 1080x1920+ for game recommendations | https://support.google.com/googleplay/android-developer/answer/9866151 |
| AI labels for store graphics | Per-asset self-declaration | https://support.google.com/googleplay/android-developer/answer/17262077 |
| 16 KB memory pages | Required for updates from 1 Feb 2027 | https://developer.android.com/guide/practices/page-sizes |
| Memory limits for games | Announced 9 Dec 2026, from 15 Feb 2027 | https://support.google.com/googleplay/android-developer/answer/19029379 |
| Policy deadlines | All upcoming dates | https://support.google.com/googleplay/android-developer/table/12921780 |
| Age-rated products (US state laws) | Optional per-product ratings where a state requires | https://support.google.com/googleplay/android-developer/answer/16569691 |
