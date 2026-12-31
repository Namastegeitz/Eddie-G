# **CANOPY CROSSING: Google Play kit**

Everything needed to put Canopy Crossing on the Google Play Store, in one
folder. Rules checked against Google's own help pages on **14 December 2026**.

The game itself (Godot 4.7 project, source, tests, tools) lives in
[`apps/CANOPY-CROSSING/`](../apps/CANOPY-CROSSING/). The Play bundle (`.aab`)
is built by GitHub Actions from that folder; it's too big for git.

| | |
|---|---|
| ▶ **Start here** | [`google-play/STEP-BY-STEP.md`](google-play/STEP-BY-STEP.md): account to live store, 12 steps |
| 📝 Store listing text | [`google-play/store-listing.md`](google-play/store-listing.md): name, short and full description, release notes (lengths checked) |
| 🖼️ Store graphics | [`google-play/graphics/`](google-play/graphics/): icon 512, feature graphic 1024x500, phone and tablet screenshots |
| 📋 Form answers | [`google-play/app-content-answers.md`](google-play/app-content-answers.md): privacy, ads, content rating, target audience, Data safety, declarations |
| 🛒 In-app products | [`google-play/in-app-products.md`](google-play/in-app-products.md) and [`.csv`](google-play/in-app-products.csv): the 35 products with exact IDs and prices |
| 🔏 Signing and builds | [`google-play/signing-and-builds.md`](google-play/signing-and-builds.md): upload key, GitHub secrets, the build workflow |
| 🧪 Testing | [`google-play/testing.md`](google-play/testing.md): internal test, the 12-tester closed test, invite message, production-application answers |
| 📄 Privacy policy and terms | Online: [privacy policy](https://namastegeitz.github.io/Eddie-G/canopy-crossing/privacy-policy.html) · [terms of use](https://namastegeitz.github.io/Eddie-G/canopy-crossing/terms-of-use.html). Source pages in [`google-play/policy/`](google-play/policy/) (same text as in the game's Settings) |
| 🚀 After launch | [`google-play/after-launch.md`](google-play/after-launch.md): updates, seasons, deadlines |
| 🔗 Sources | [`google-play/sources.md`](google-play/sources.md) |
| ✅ Live launch checklist and bug log | https://claude.ai/artifact/W8GbYN7jifz6X6fRE4QSNR |
| 🎮 Play the beta in a browser | https://claude.ai/artifact/NHzAQ2w4jCjWjLkoxLSdB3 |

## Decided

- **Publisher:** a personal Google Play developer account.
- **Money:** free to download, **no ads**, optional purchases through **Google Play**.
- **Audience:** everyone, **children included** (Google's Families policy applies).

## Ready (done by Claude)

- ✅ The game buys through Google Play (Godot Google Play Billing 3.3.0, Play Billing Library 9.1.0): Google's prices in the player's currency, purchases that wait for payment, consumable Diamonds, Restore purchases, a new pass product per season, and no "free sandbox" in the store build.
- ✅ Ads switched off for good: no Remove Ads item, no video buttons, no ad setting, no advertising ID.
- ✅ Privacy policy and terms of use inside the game (Settings), and online on GitHub Pages.
- ✅ Version 1.0.0, target Android 16 (API 36), 16 KB memory pages; a test bundle built and passed every Play pre-check on 14 Dec 2026.
- ✅ Listing text, icon, feature graphic, screenshots, every form answer, the product list, the tester invite and the production-application answers.

## Your part (👤)

1. Create the developer account (US$25, ID check) and declare trader status. *(step 1)*
2. Set up the payments profile and bank account. *(step 2)*
3. Make the upload key and add 3 GitHub secrets. *(step 3)*
4. Tell Claude your **developer name** and **support email** for the policy pages and the game. The pages are already online on GitHub Pages; the links stay the same when they're updated. *(step 5)*
5. Run the release workflow, upload to internal testing, create the 35 products, test purchases. *(steps 4, 9)*
6. Find 12+ testers for a 14-day closed test, then apply for production. *(steps 10, 11)*
7. Decide the Expedition seasons after 31 Jan 2027 (each needs its own product). *(in-app-products.md)*
8. Check which Meshy plan made the 3D animals (credit needed if free plan). *(app-content-answers.md)*

Nothing is uploaded to any store without your go.
