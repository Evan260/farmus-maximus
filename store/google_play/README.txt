FARMUS MAXIMUS: GOOGLE PLAY STORE LISTING PICTURES

The pictures the Google Play store listing needs, ready to upload in Play Console (play.google.com/console). Open the
app, then Store presence > Main store listing > Graphics.

The pictures are made by python tools/phone/make_store_art.py, which has the game render each scene with its phone
interface (--phone) at the store's exact size, so they always match the game. Run it again after the art or the
interface changes, then look at every picture: people and animals walk about, so one can land in front of another.
Each screenshot is taken with its own --seed, which puts them in the same places on every run. The estate is drawn at
a whole number of screen pixels to the game pixel in every picture (4 on the phone and the 7-inch tablet, 5 on the
10-inch tablet), and nothing is resized with smoothing.

Each screenshot carries a short caption at its top, drawn by the game itself: the game's own panel and its 10-pixel
font, two font pixels to the estate pixel, in the room the interface leaves when it is moved down as under a phone's
camera. So the caption never covers the interface or the scene's action, and it still reads at a quarter of the size.


APP ICON

icon_512.png   512x512, 32-bit PNG, every pixel opaque.
               The farmhouse with the stork on its roof, the dog on the path and the lavender beds at golden hour:
               tools/art/icon_square.png enlarged twice, nearest neighbour. It fills the whole square, because Google
               rounds the corners and adds the shadow itself.
               Meets: 512x512 32-bit PNG, at most 1024 KB (this one is 120 KB).


FEATURE GRAPHIC

feature_graphic_1024x500.png   1024x500, 24-bit PNG, no alpha.
               The restored estate at golden hour, the farmhouse in the middle, with the game's logo over the sky. The
               estate is rendered at one screen pixel to the game pixel and enlarged twice, and the logo is enlarged by
               the same two, so the two share one pixel size. No badges and no text but the logo.
               Meets: 1024x500, JPEG or 24-bit PNG without alpha.


PHONE SCREENSHOTS (phone_screenshots/, all 1920x1080 landscape, 24-bit PNG)

Upload them in this order; the first three show first on the listing, and show the farm's loop: grow, make, sell.

01_lavender_farm.png   "Grow lavender on a Roman farm"
                       The restored estate at golden hour: the farmhouse, the lavender beds, the dog on the path, the
                       stork, and the phone interface (money panel, zone buttons, side buttons, tool button).
02_bakery.png          "Make bread, oil and wine"
                       The workshop yard on a spring morning with the bakery oven's window open: flour into bread, or
                       herb bread, with the oven, the fountain, the vine pergola and the cart behind it.
03_market_town.png     "Sell your goods in town"
                       The market town: the temple, the fountain, the stalls and the townsfolk.
04_time_away.png       "Your farm grows while you're away"
                       The olive grove on coming back after eight hours, with the summary of time away: what was
                       harvested, made in the workshops and earned.
05_ruined_villa.png    "Restore a ruined villa"
                       A new farm: the farmhouse a roofless ruin beside the cottage, the first lavender beds planted.
06_pasture.png         "Raise goats and chickens"
                       A rainbow after rain over the pasture, the goats and chickens out, the barn and the dairy behind.
07_farmhouse.png       "Furnish a cozy farmhouse"
                       Inside the furnished farmhouse at night: the fire, the lamps, the loom, the cat on the table and
                       the dog asleep on the rug.
08_milky_way.png       "Find rare sights for your journal"
                       The Milky Way rising over the vineyard on a clear night, the one picture without the interface,
                       which would sit over the sky.

Meets: 2 to 8 phone screenshots, JPEG or 24-bit PNG without alpha, each side 320 to 3,840 px, 16:9. A game needs at
least three 16:9 landscape screenshots of at least 1920x1080 to be shown in Google Play's game recommendations; all
eight qualify. Captions are short, in sentence case, with no prices, rankings or calls to action.


TABLET SCREENSHOTS

tablet_7_inch_screenshots/    1920x1080 landscape (16:9), 24-bit PNG, the phone's pictures as they are
tablet_10_inch_screenshots/   2560x1440 landscape (16:9), 24-bit PNG

Each folder holds the phone's eight scenes and captions, with the same file names and in the same order. The 10-inch
pictures are taken at that window size with the phone interface, five screen pixels to the game pixel, so the layout
is the one a tablet of that shape gets. A tablet crops the town, so its row of place buttons would stand over the
townsfolk; its 03_market_town.png shows the market stalls' window instead, with bath oil, truffles and lavender oil
brought on the cart and ready to sell at full price.

Meets: up to 8 screenshots for each tablet size, JPEG or 24-bit PNG without alpha, each side 320 to 3,840 px, the long
side at most 2.3 times the short one. They are 16:9, as Google's large-screen guidance asks for a game to be featured on tablets.


NOT MADE HERE

- The listing's text: app name (30 characters), short description (80) and full description (4,000).
  store/steam_page/about_this_game.txt is a starting point, without its Steam formatting.
- A promo video, optional, given as a YouTube link.
- Chromebook and Android XR screenshots, optional.
- The content rating questionnaire, the data safety form and a privacy policy link, which are forms in Play Console.
