# Farmus Maximus: Phone services

Prices are in CAD.

What the phone versions' native plugins have to offer for notifications and achievements. The game's side is built: `game/scripts/autoload/phone_services.gd` (`PhoneServices`) talks to a plugin singleton named `SlowSundayPhone` for notifications whenever `Engine.has_singleton("SlowSundayPhone")` finds one, and `game/scripts/phone_achievements.gd` (`PhoneAchievements`) sends achievements to Google Play Games through the same plugin and to Game Center through `SlowSundayGameCenter` on an iPhone. Each does nothing without its plugin, so a build without one, and every computer, plays exactly as before.

## The plugin

A Godot 4 Android plugin (version 2: an `.aar` whose `GodotPlugin` subclass returns `SlowSundayPhone` from `getPluginName()`), with these methods marked `@UsedByGodot`:

| Method | What it does |
|---|---|
| `schedule(id: String, seconds: Int, title: String, text: String)` | Shows a notification in `seconds` seconds, even if the phone has closed the game meanwhile. One already waiting with the same `id` is replaced. Tapping it opens the game. |
| `cancel_all()` | Removes every notification the game has scheduled or shown. |
| `notifications_allowed(): Boolean` | Whether the phone lets the game post notifications (`NotificationManagerCompat.areNotificationsEnabled()`). |
| `request_notifications()` | Asks for `POST_NOTIFICATIONS` on Android 13 and later. Older phones allow notifications without asking. |
| `open_notification_settings()` | Opens the phone's notification settings for the game (`Settings.ACTION_APP_NOTIFICATION_SETTINGS`). |
| `unlock_achievement(id: String)` | Unlocks a Play Games achievement by its Play Console id. One asked for before sign-in has finished is kept and sent once it has. |
| `sign_in()` | Signs the player in to Play Games if they are not already. The game calls it once at every start (`PhoneAchievements.start()`, from `Awards`), so it must not ask a player again who has turned it down. |

Building it:

- The plugin's manifest declares `android.permission.POST_NOTIFICATIONS`, one notification channel for the farm, and `com.google.android.gms.games.APP_ID` holding the game's Play Games project id.
- WorkManager's `enqueueUniqueWork(id, REPLACE, ...)` with an initial delay keeps a notification through the game closing and the phone restarting. The time does not need to be exact.
- Android shows a notification's small icon as a white silhouette, so it needs its own one-colour drawable.
- Play Games Services v2: `PlayGamesSdk.initialize()` at start, `PlayGames.getGamesSignInClient()` for `isAuthenticated()` and `sign_in()`, and `PlayGames.getAchievementsClient().unlock()`.
- An Android plugin needs the Gradle build: Project > Install Android Build Template, then Use Gradle Build in the Android preset, which downloads Gradle and Google's libraries on the first export.

## When the farm sends notifications

`PhoneServices` works them out when Android pauses the game (`NOTIFICATION_APPLICATION_PAUSED`), and cancels them all when the game comes back or starts again. A game that only loses the focus (`NOTIFICATION_APPLICATION_FOCUS_OUT`), under the notification shade or beside another app, is still on screen, so it plans nothing. None is sent until the player taps Allow on Settings > Notifications, on every Android version: Android 7 to 12 allow notifications from install, so the phone's own permission is not enough. `game/scripts/game/phone_notices.gd` plans them:

| Id | Title | When |
|---|---|---|
| `cart` | The cart is home | The cart is on the road: when its trip ends, with the sestertii it brings. Trips last 7 to 20 seconds, so this only comes for a game put away just after sending the cart. |
| `full` | The storehouse is full | The storehouse and the parked cart fill up, counted as full once fewer than 3 places are left (or a twentieth of all they hold, if that is more), since a plant or batch that does not fit whole waits. A copy of the farm is played the way the catch-up plays it for one in-game day (20 minutes of farm time at most), and a farm that fills later is reckoned from how fast it filled meanwhile. A farm already full when put away is not announced. |
| `build_villa`, `build_<upgrade>`, `build_<building>` | The farmhouse stage, improvement or building | The builders finish a farmhouse stage, a farm improvement (storeroom, aqueduct channels, paved road) or a building's repair or upgrade. Builders rest at night, so the nights are counted in. |

Nothing is scheduled past `offline.max_hours` (12 hours), after which the farm stops counting time away, and nothing at all while Progress while the game is closed is off. Settings > Notifications, shown only on a phone the plugin reaches (`--phone` shows it on a computer; an iPhone, whose plugin only sells the full game, has none yet), offers Allow until the player taps it, which keeps the choice (`reminders` in the `[phone]` section of `settings.cfg`) and asks the phone for permission, opens the phone's settings when the phone has notifications off for the game, and turns each kind on or off. The numbers are under `notifications` in `game/data/balance.json`.

## Google Play Games

1. A Google Play Console developer account: about \$35 CAD (US\$25), paid once.
2. Add the game in the Play Console and set up Play Games Services for it, which gives the project id the plugin's manifest needs.
3. Create each achievement there with the names and descriptions in `docs/Steam-setup.md`. Play Games wants 512 by 512 icons, so the 64 by 64 Steam icons in `store/achievements` need larger copies. Play Games will not publish with fewer than five achievements; the game has 46.
4. The Play Console gives each achievement an id such as `CgkI...`. Put each in `play_games.achievements` in `game/data/balance.json`, beside the game's own id. Blank ids are skipped, so they can be filled in as they come, and a test checks that every achievement has an entry.

Achievements earned before then are sent the next time the game starts, as they are on Steam.

## Game Center

On an iPhone the achievements go to Game Center through a second plugin, a singleton named `SlowSundayGameCenter` with `sign_in()` and `unlock_achievement(id: String)`, being built on the Mac. Game Center knows each achievement by the game's own id, the same one Steam uses, so it needs no list of its own: create each achievement in App Store Connect with that id and the names in `docs/Steam-setup.md`. Until the plugin is in the iPhone build, nothing is sent there.

`game/scripts/phone_achievements.gd` is the same file in all four games. Fishus, Mosaicus and Legionus Maximus now send their achievements to both services the same way, each with its own `play_games` list for the Play Console ids.

## Rating card

`game/scripts/phone_review.gd` (`PhoneReview`) calls the plugin's `ask_for_review()` so Google Play can show its in-app rating card. The game asks at two happy moments, each once per player: `first_building` (the first restored building, the achievement "Back to work", about 40 minutes in) and `year_of_feasts` (the achievement "A year of feasts", several hours in). The HUD waits until the screen has been calm for a few seconds, with no window, advice, message, achievement card or thank-you card showing. Play itself decides whether the card appears and how often.

## The full game on Google Play

The phone version is free to download and plays like the Steam demo: the home farm and the olive grove, and the villa up to its third stage. One purchase, the one-time product `full_game` at the price set for the game in the Play Console, opens the whole estate in place, with the farm kept. There are no ads and nothing else to buy.

- `game/scripts/autoload/full_game.gd` (`FullGame`) asks the plugin's Google Play Billing: whether `full_game` is owned, its price as Play shows it to the player, the purchase and Restore purchase. It keeps the answer in `user://store.cfg`, so a phone without a connection stays unlocked after one good answer, and asks Play again at every start and every return to the game. A refund drops the purchase from Play's list and locks the demo's limits again; the farm itself is never touched.
- While it is not owned, `Game.is_demo()` is true, so the demo's limits apply, and the places where the Steam demo offers Wishlist on Steam (the title menu, the farmhouse window at the demo's last stage, the temple's deeds) offer Unlock the full game with the price instead. Settings > Gameplay offers Restore purchase.
- A purchase opens everything at once and shows a thank-you card. A purchase waiting for a cash payment stays locked, with a message, until Play reports it paid. A phone or emulator without the Play Store plays the free part and says the store cannot be reached when the unlock is pressed.
- The Android export is always the full game; the unlock is only ever a check at run time. `--store --phone` tries the whole thing on a computer with a pretend store, and `--store=owned` with the purchase already made.

The Play Console setup (payments profile, the `full_game` product, licence testers) and the upload key are in the SlowSunday Android Plugin's README. The bundle for Google Play comes from the `Android release` preset; raise its `version/code` by one before every upload.