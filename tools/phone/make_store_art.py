"""Make the phone app stores' pictures: the Google Play icon, feature graphic and phone and tablet screenshots, and
the App Store icon and iPhone and iPad screenshots, all rendered by the game itself so the pixel art stays exact.

Screenshots are taken with the phone interface (--phone) at each store's exact size, so the game picks its own whole
number scale for that screen's shape, as it would on the device. The feature graphic is the estate rendered at one
screen pixel to the game pixel and enlarged twice, with the logo laid over the sky at the same pixel size, as the Steam
capsules are. The icons are tools/art/icon_square.png enlarged a whole number of times. Every render plays the maxed
farm or the demo farm, so the real save is never touched.

The Google Play screenshots each carry a caption in the game's own panel and 10-pixel font, drawn by the game over the
sky in the room --phone-insets keeps clear above the interface, at a whole number scale so every pixel stays square.

Usage: python tools/phone/make_store_art.py [play] [apple] [art] [--only=NAME]
With no parts named it makes all three: the Play screenshots, the App Store screenshots, and the icons and feature
graphic. --only takes just one Play screenshot again. Writes store/google_play/ and store/app_store/ (see README.txt
in each for which file goes where).
"""
import ctypes
import shutil
import subprocess
import sys
import tempfile
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
PLAY = ROOT / "store" / "google_play"
APPLE = ROOT / "store" / "app_store"
GODOT = (Path.home() / "AppData/Local/Microsoft/WinGet/Packages/GodotEngine.GodotEngine_Microsoft.Winget.Source_8wekyb3d8bbwe"
         / "Godot_v4.7.2-stable_win64_console.exe")
LOGO = ROOT / "game" / "tools" / "trailer" / "logo.png"
ICON = ROOT / "tools" / "art" / "icon_square.png"
QUIET = ["--max-state", "--quiet-start", "--no-music", "--no-ambience"]
# A farm some weeks in: a believable purse, and a few of the rare gold coins.
EARNED = ["--coins=48250", "--aureus=12"]
# name: flags. Each is one scene, taken at every size that lists it.
SCENES = {
    "estate_golden_hour": ["--zone=home", "--hour=17.6", *EARNED],
    "grape_harvest": ["--zone=vineyard", "--hour=16.8", "--day=8", *EARNED],
    "market_town": ["--town", "--hour=11", *EARNED],
    "farmhouse_by_night": ["--furnish=all", "--inside", "--hour=21", *EARNED],
    # The night button and the money panel would sit over the northern lights, so this one scene leaves them out.
    "northern_lights": ["--zone=home", "--hour=23", "--weather=sun", "--aurora=horizontal", "--no-hud", "--shot-at=3"],
    "rainbow_over_the_pasture": ["--zone=pasture", "--hour=16", "--weather=cloudy", "--rainbow", "--shot-at=3", *EARNED],
    "journal": ["--zone=home", "--hour=10", "--panel=journal:animal:bees", *EARNED],
}
# An iPad's 4:3 screen crops the sides of the estate, so there the trailer's villa shot frames the farmhouse.
ON_VILLA = ["--trailer-shot=profile"]
# The Play screenshots in upload order: name, flags, caption. The first three show the farm's loop of grow, make, sell.
# Each seed was chosen so nobody stands behind a window or bunches up with another walker.
PLAY_SHOTS = [
    ("01_lavender_farm", ["--seed=4", "--zone=home", "--hour=17.6", *EARNED], "Grow lavender on a Roman farm"),
    ("02_bakery", ["--seed=1", "--zone=yard", "--hour=9", "--panel=bakery", *EARNED], "Make bread, oil and wine"),
    ("03_market_town", ["--seed=5", "--town", "--hour=11", *EARNED], "Sell your goods in town"),
    ("04_time_away", ["--seed=1", "--for-sale", "--zone=grove", "--hour=8", "--weather=sun", "--away=8", *EARNED], "Your farm grows while you're away"),
    ("05_ruined_villa", ["--seed=1", "--demo-state", "--villa=1", "--zone=home", "--hour=9", "--coins=1240", "--aureus=0"],
     "Restore a ruined villa"),
    ("06_pasture", ["--seed=5", "--zone=pasture", "--hour=16", "--weather=cloudy", "--rainbow", "--shot-at=3", *EARNED],
     "Raise goats and chickens"),
    ("07_farmhouse", ["--seed=1", "--furnish=all", "--inside", "--hour=21", *EARNED], "Furnish a cozy farmhouse"),
    # The clouds drift clear of the Milky Way after a minute, while the moon has set beyond the right edge.
    ("08_milky_way", ["--seed=1", "--zone=vineyard", "--hour=3", "--weather=sun", "--galaxy", "--no-hud", "--shot-at=70"],
     "Find rare sights for your journal"),
]
# A tablet's town is cropped, so its row of place buttons stands over the townsfolk's feet; there the stalls' window is
# open instead, which puts the row away. --for-sale marks three goods for sale, as many as the stalls show unscrolled.
TABLET_TOWN = {"03_market_town": ["--seed=3", "--for-sale=bath_oil,truffle,lavender_oil", "--town=Stalls", "--hour=11",
                                  *EARNED]}
# folder: (window size, whole pixel scale, flags that replace a shot's own). The game draws the caption this many estate
# pixels above the interface.
PLAY_SETS = {
    PLAY / "phone_screenshots": ((1920, 1080), 4, {}),
    PLAY / "tablet_10_inch_screenshots": ((2560, 1440), 5, TABLET_TOWN),
}
CAPTION_ROOM = 44
# A 7-inch tablet's screenshots are the phone's, the same size and framing.
SEVEN_INCH = PLAY / "tablet_7_inch_screenshots"
# folder: (window size, scenes in upload order, extra flags per scene).
SETS = {
    # On the iPhone's wide screen the journal covers the money panel's words, so the rainbow takes its place.
    APPLE / "iphone_6.9_inch_screenshots": ((2868, 1320), ["estate_golden_hour", "grape_harvest", "market_town",
                                                           "farmhouse_by_night", "northern_lights",
                                                           "rainbow_over_the_pasture"],
                                            # The townsfolk walk under the iPhone's place buttons, so the town waits for a shopper.
                                            {"market_town": ["--shot-at=10.5"]}),
    APPLE / "ipad_13_inch_screenshots": ((2752, 2064), ["estate_golden_hour", "grape_harvest", "market_town",
                                                        "farmhouse_by_night", "northern_lights", "journal"],
                                         {"estate_golden_hour": ON_VILLA, "northern_lights": ON_VILLA}),
}
# The villa's doorway and the home zone's centre, in game x.
VILLA_X = 851
HOME_X = 720
# The feature graphic's foot sits this far above the road, which leaves the sky above the stork clear for the logo.
FEATURE_LIFT = 20
FEATURE_SCENE = ((1400, 700), ["--zone=home", "--hour=18.2", "--no-hud", "--scale=1"])


def shoot(path, size, flags, phone=True):
    """Takes one picture with the game, once its scene has settled, at the given window size."""
    # A farm of its own, such as the ruined villa's, takes the place of the maxed one.
    quiet = [f for f in QUIET if f != "--max-state"] if "--demo-state" in flags else QUIET
    args = [str(GODOT), "--path", str(ROOT / "game"), "--quit-after", "10000", "--", *quiet, *(["--phone"] if phone else []),
            f"--window={size[0]}x{size[1]}", "--shot-at=2.5", *flags, f"--shot={path}", "--quit"]
    subprocess.run(args, check=True, capture_output=True, timeout=180)
    # The stores take no alpha channel in a screenshot.
    Image.open(path).convert("RGB").save(path)
    print("rendered", path.relative_to(ROOT) if ROOT in path.parents else path.name)


def play_screenshots(only=None):
    jobs = []
    for folder, (size, scale, instead) in PLAY_SETS.items():
        folder.mkdir(parents=True, exist_ok=True)
        if not only:
            for old in folder.glob("*.png"):
                old.unlink()
        for name, flags, caption in PLAY_SHOTS:
            if only and name != only:
                continue
            # The interface moves down by the caption's room, as it would under a phone's camera.
            # The numbers that rise over the estate as goods are made would be caught half faded.
            framing = ["--no-float-text", f"--scale={scale}", f"--phone-insets=0,{CAPTION_ROOM * scale},0,0", "--caption-font=fusion",
                       f"--caption={caption}"]
            jobs.append((folder / f"{name}.png", size, framing + instead.get(name, flags)))
    with ThreadPoolExecutor(3) as pool:
        list(pool.map(lambda job: shoot(*job), jobs))
    SEVEN_INCH.mkdir(parents=True, exist_ok=True)
    if not only:
        for old in SEVEN_INCH.glob("*.png"):
            old.unlink()
    for shot in (PLAY / "phone_screenshots").glob("*.png"):
        if not only or shot.stem == only:
            shutil.copyfile(shot, SEVEN_INCH / shot.name)


def screenshots():
    jobs = []
    for folder, (size, names, extra) in SETS.items():
        folder.mkdir(parents=True, exist_ok=True)
        for old in folder.glob("*.png"):
            old.unlink()
        for k, name in enumerate(names, 1):
            jobs.append((folder / f"{k:02d}_{name}.png", size, SCENES[name] + extra.get(name, [])))
    with ThreadPoolExecutor(3) as pool:
        list(pool.map(lambda job: shoot(*job), jobs))


def logo(scale):
    pic = Image.open(LOGO).convert("RGBA")
    pic = pic.crop(pic.getbbox())
    return pic.resize((pic.width * scale, pic.height * scale), Image.NEAREST)


def feature_graphic(tmp):
    """The estate at golden hour with the logo over its sky, 1024x500 at two screen pixels to the game pixel."""
    render_path = tmp / "feature_scene.png"
    shoot(render_path, *FEATURE_SCENE, phone=False)
    render = Image.open(render_path).convert("RGB")
    left = min(max(0, HOME_X - render.width // 2), 2400 - render.width)
    w, h = 512, 250
    x = VILLA_X - left - w // 2
    foot = render.height - FEATURE_LIFT
    art = render.crop((x, foot - h, x + w, foot)).resize((1024, 500), Image.NEAREST).convert("RGBA")
    mark = logo(2)
    art.alpha_composite(mark, ((art.width - mark.width) // 2, 12))
    art.convert("RGB").save(PLAY / "feature_graphic_1024x500.png")


def icons():
    icon = Image.open(ICON).convert("RGBA")
    icon.resize((512, 512), Image.NEAREST).save(PLAY / "icon_512.png")
    # Apple refuses an icon with an alpha channel, even a fully opaque one.
    icon.convert("RGB").resize((1024, 1024), Image.NEAREST).save(APPLE / "icon_1024.png")


def main():
    parts = [a for a in sys.argv[1:] if not a.startswith("--")] or ["play", "apple", "art"]
    only = next((a.split("=", 1)[1] for a in sys.argv[1:] if a.startswith("--only=")), None)
    if sys.platform == "win32":
        # A pointer resting over a game window would light up a button, so it waits in the desktop's top corner.
        user32 = ctypes.windll.user32
        user32.SetCursorPos(user32.GetSystemMetrics(76), user32.GetSystemMetrics(77))
    PLAY.mkdir(parents=True, exist_ok=True)
    APPLE.mkdir(parents=True, exist_ok=True)
    if "art" in parts:
        icons()
        with tempfile.TemporaryDirectory() as tmp:
            feature_graphic(Path(tmp))
    if "play" in parts:
        play_screenshots(only)
    if "apple" in parts:
        screenshots()
    print("laid out", PLAY, "and", APPLE)


if __name__ == "__main__":
    main()
