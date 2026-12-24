"""Make the Steam trailer, the Google Play listing's video and the vertical shorts for YouTube Shorts, Reels and TikTok:
record each scripted shot in movie mode, then cut them together with the captions, the end card and the music, all in
Godot.

Usage:
  python tools/trailer/make_trailer.py              records any shot not yet recorded, then renders the trailer
  python tools/trailer/make_trailer.py shots ruin   records just those shots again
  python tools/trailer/make_trailer.py render       renders from the shots already recorded
  python tools/trailer/make_trailer.py render 70    renders a preview from 70 seconds in, into recordings/work/
  Add --cut=NAME to any of these for one of the shorts: ruin_to_life, day_1_vs_day_120, pet_the_dog, cozy_sounds,
  on_my_desktop, meet_the_staff or one_day, or for play_store, the video for the Google Play listing, or for
  app_store, the App Store listing's preview, or for website, the trailer with an end card for slowsundaygames.com.
  The shorts share their shots, recorded close up at 1080x1920. The play_store cut is recorded at 1920x1080 with the
  phone's interface (--phone), taps shown as a fingertip, and shows nothing a phone does not have.

Finished videos go to their own folders in marketing/recordings/videos/, named in NAMES below, each with an .mp4 copy for
the sites that take no .avi, beside its title, description and thumbnail; the shot frames they are cut from are kept in
marketing/recordings/content/ so a change to the edit renders again in a minute or two. The farm along the bottom of a
desktop is laid over marketing/desktop.png, a screenshot of a real desktop; without it that shot is left out. The shots are scripted in
game/tools/trailer/shots.gd and the edits, with their captions and music, in game/tools/trailer/edit.gd. Every shot
plays a demo farm, so the real save is never touched.
"""
import os
import shutil
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
VIDEOS = ROOT / "marketing" / "recordings" / "videos"
WORK = ROOT / "marketing" / "recordings" / "content"
DESKTOP = ROOT / "marketing" / "desktop.png"
# Each cut's finished file.
NAMES = {
    "trailer": "steam_trailer/steam_trailer.avi",
    # The trailer again for slowsundaygames.com, whose end card sends people to the website instead of Steam.
    "website": "website_trailer/website_trailer.avi",
    "ruin_to_life": "ads/short_ruin_to_life/short_ruin_to_life.avi",
    "day_1_vs_day_120": "ads/short_day_1_vs_day_120/short_day_1_vs_day_120.avi",
    "pet_the_dog": "ads/short_you_can_pet_the_dog/short_you_can_pet_the_dog.avi",
    "cozy_sounds": "ads/short_cozy_sounds/short_cozy_sounds.avi",
    "on_my_desktop": "ads/short_on_my_desktop/short_on_my_desktop.avi",
    "meet_the_staff": "ads/short_meet_the_staff/short_meet_the_staff.avi",
    "one_day": "ads/short_one_day/short_one_day.avi",
    "did_you_know": "ads/short_did_you_know/short_did_you_know.avi",
    "play_store": "play_store_trailer/play_store_trailer.avi",
    # The App Store preview is kept as the frames Godot wrote rather than an .avi, so the one encode it is given is the
    # H.264 Apple takes; pixel art loses something to every encode it passes through.
    "app_store": "app_store_preview/app_store_preview.png",
}

FPS = 30
# Evan's Mac renders these too, where Godot and ffmpeg live elsewhere; $GODOT and $FFMPEG name them there.
GODOT = Path(os.environ["GODOT"]) if os.environ.get("GODOT") else (
    Path.home() / "AppData/Local/Microsoft/WinGet/Packages/GodotEngine.GodotEngine_Microsoft.Winget.Source_8wekyb3d8bbwe"
    / "Godot_v4.7.2-stable_win64_console.exe")
FFMPEG = Path(os.environ["FFMPEG"]) if os.environ.get("FFMPEG") else (
    Path.home() / "AppData/Local/Microsoft/WinGet/Packages/Gyan.FFmpeg_Microsoft.Winget.Source_8wekyb3d8bbwe"
    / "ffmpeg-9.0.2-full_build/bin/ffmpeg.exe")
HUD_OFF = ["--no-hud"]
# name: (seconds to record, game flags). The edit takes its part of each from edit.gd; a shot starts a moment early
# so pets and helpers have walked into place before the part that is used. A --villa= stage comes after --maxed, which
# builds the villa to the top. Shots are recorded without ambience, which the edit plays unbroken under the cuts.
SHOTS = {
    "estate": (7, ["--maxed", "--zone=home", "--hour=17.6", "--coins=48250"]),
    "ruin": (7, ["--villa=1", "--zone=home", "--hour=8.5", *HUD_OFF]),
    "plant": (7, ["--villa=2", "--zone=home", "--hour=9.5", "--coins=240"]),
    "cart": (6, ["--villa=3", "--cart=2", "--zone=home", "--hour=10", "--coins=1840"]),
    # The cart comes home after the trip to town, so its purse starts where the market's selling left it.
    "coins": (19, ["--villa=3", "--cart=2", "--zone=home", "--hour=10", "--coins=2036"]),
    "helper": (6, ["--maxed", "--villa=4", "--zone=home", "--hour=9", *HUD_OFF]),
    "bakery": (6, ["--estate", "--zone=yard", "--hour=19.3", *HUD_OFF]),
    "restore": (7, ["--villa=1", "--zone=home", "--hour=9", *HUD_OFF]),
    "rebuild": (11, ["--villa=1", "--zone=home", "--hour=8.5", *HUD_OFF]),
    "villa": (7, ["--villa=3", "--zone=home", "--hour=11", *HUD_OFF]),
    "grand": (7, ["--maxed", "--villa=6", "--zone=home", "--hour=16", *HUD_OFF]),
    "bakery_ui": (8, ["--estate", "--zone=yard", "--hour=10", "--coins=2400", "--aureus=0"]),
    "market_ui": (8, ["--villa=3", "--cart=2", "--town", "--hour=11", "--coins=1840", "--aureus=0"]),
    "shrine_ui": (7, ["--maxed", "--zone=home", "--hour=16", "--coins=48250", "--aureus=12"]),
    "stages": (16, ["--villa=1", "--zone=home", "--hour=10", "--scale=5", *HUD_OFF]),
    "cat": (5, ["--maxed", "--zone=home", "--hour=11", *HUD_OFF]),
    "donkey": (5, ["--maxed", "--zone=home", "--hour=11", *HUD_OFF]),
    "goat": (5, ["--maxed", "--zone=pasture", "--hour=10", *HUD_OFF]),
    "stork": (5, ["--maxed", "--zone=home", "--hour=11", *HUD_OFF]),
    "pasture": (6, ["--maxed", "--zone=pasture", "--hour=10", *HUD_OFF]),
    "vineyard": (6, ["--maxed", "--zone=vineyard", "--hour=16.5", *HUD_OFF]),
    "grove": (6, ["--maxed", "--zone=grove", "--hour=14", "--weather=rain", *HUD_OFF]),
    "pet": (6, ["--maxed", "--zone=home", "--hour=11", *HUD_OFF]),
    "hoopoe": (7, ["--maxed", "--zone=home", "--hour=10", *HUD_OFF]),
    "inside": (6, ["--maxed", "--furnish=all", "--inside=pet", "--hour=21"]),
    "timelapse": (8, ["--maxed", "--zone=home", "--hour=1.2", *HUD_OFF]),
    "night": (9, ["--maxed", "--zone=home", "--hour=22", "--aurora=horizontal", *HUD_OFF]),
    "endcard": (9, ["--maxed", "--zone=vineyard", "--hour=19.6", *HUD_OFF]),
    # The desktop strip, recorded on its own see-through background for the edit to lay over a made-up desktop.
    "desk": (11, ["--maxed", "--strip", "--hour=10", "--coins=48250", "--aureus=12"]),
    "staff_farmhand": (9, ["--maxed", "--zone=home", "--hour=9", *HUD_OFF]),
    "staff_beekeeper": (6, ["--maxed", "--zone=grove", "--hour=10", *HUD_OFF]),
    "staff_presser": (6, ["--maxed", "--zone=vineyard", "--hour=16.5", *HUD_OFF]),
    "staff_stablehand": (6, ["--maxed", "--zone=pasture", "--hour=10", *HUD_OFF]),
    "full_day": (22, ["--maxed", "--zone=home", "--hour=5", "--aurora=horizontal", *HUD_OFF]),
    "bread_night": (7, ["--estate", "--zone=yard", "--hour=23.5", "--weather=sun", *HUD_OFF]),
    "bread_cart": (8, ["--maxed", "--zone=home", "--hour=10", "--weather=sun", *HUD_OFF]),
    "dyk_hoopoe": (7, ["--maxed", "--zone=home", "--hour=10", "--weather=sun", *HUD_OFF]),
    "dyk_rainbow": (7, ["--maxed", "--zone=home", "--hour=11", "--weather=rain", *HUD_OFF]),
    "dyk_bedtime": (9, ["--maxed", "--zone=home", "--hour=19.6", "--weather=sun", *HUD_OFF]),
    "dyk_fox": (7, ["--maxed", "--zone=home", "--hour=20.9", "--weather=sun", *HUD_OFF]),
    # The dev log shorts' shots, made by tools/trailer/make_devlog.py.
    "dev_hills": (9, ["--maxed", "--zone=vineyard", "--hour=17.8", *HUD_OFF]),
    # Day 1 acts on the narrator's words, so it reads the narration's timings and is recorded again whenever it is voiced.
    "dev_day1": (36, ["--villa=1", "--zone=home", "--hour=9.5", *HUD_OFF, f"--voice={WORK / 'devlog' / 'day_1'}",
                      "--episode=day_1"]),
    "dev_roof": (15, ["--villa=1", "--zone=home", "--hour=9.5", *HUD_OFF]),
    "dev_roof_dog": (7, ["--villa=2", "--zone=home", "--hour=9.5", *HUD_OFF]),
    "dev_roof_pet": (12, ["--villa=2", "--zone=home", "--hour=9.5", *HUD_OFF]),
    "dev_aurora": (30, ["--maxed", "--zone=home", "--hour=22", "--aurora=vertical", *HUD_OFF]),
    "dev_sundial": (20, ["--maxed", "--zone=yard", "--hour=10.5", *HUD_OFF]),
    "dev_sundial_day": (11, ["--maxed", "--zone=yard", "--hour=8", *HUD_OFF]),
    "dev_cellar": (7, ["--maxed", "--zone=vineyard", "--hour=16.5", *HUD_OFF]),
    "dev_press": (8, ["--maxed", "--zone=vineyard", "--hour=16.5", *HUD_OFF]),
    "dev_bakery": (6, ["--estate", "--zone=yard", "--hour=19.3", *HUD_OFF]),
    "dev_cart": (8, ["--maxed", "--zone=home", "--hour=10", *HUD_OFF]),
    "dev_dusk": (12, ["--maxed", "--zone=vineyard", "--hour=19.4", *HUD_OFF]),
}
# The trailer's shots, and each vertical cut's. Vertical shots are all without the interface, since its panels are laid
# out for a wide screen.
CUT_SHOTS = {
    "trailer": ["ruin", "restore", "plant", "cart", "market_ui", "coins", "villa", "bakery_ui", "pasture", "vineyard", "grove",
                "grand", "shrine_ui", "pet", "desk", "timelapse", "inside", "night", "endcard"],
    "ruin_to_life": ["ruin", "villa", "plant", "helper", "bakery", "pasture", "vineyard", "pet", "hoopoe", "timelapse",
                     "night", "endcard"],
    "day_1_vs_day_120": ["stages", "endcard"],
    "pet_the_dog": ["pet", "cat", "donkey", "goat", "stork", "hoopoe", "endcard"],
    "cozy_sounds": ["grove", "bakery", "plant", "pasture", "night", "endcard"],
    "on_my_desktop": ["desk", "helper", "bakery", "pet", "endcard"],
    "meet_the_staff": ["staff_farmhand", "staff_beekeeper", "staff_presser", "staff_stablehand", "endcard"],
    "one_day": ["full_day", "endcard"],
    "did_you_know": ["dyk_hoopoe", "dyk_rainbow", "dyk_bedtime", "dyk_fox", "dev_aurora", "endcard"],
    "play_store": ["estate", "rebuild", "plant", "market_ui", "bakery_ui", "vineyard", "timelapse", "inside",
                   "night", "endcard"],
    "app_store": ["estate", "rebuild", "plant", "market_ui", "bakery_ui", "vineyard", "timelapse", "night", "endcard"],
    "website": None,
}
# Each format's frame, the estate's pixel scale in it, and where its shots are kept: the shorts' narrow frame shows the
# estate close up.
FORMATS = {
    # The trailer's strip runs along a 1080p screen: the full width, at the two screen pixels to the game pixel that the
    # game allows there, since the strip may take at most 40% of the screen's height.
    "trailer": {"shots": WORK / "trailer_shots", "size": (1920, 1080), "scale": 4, "strip_size": (1920, 332), "strip_scale": 2},
    # The shorts show the desktop's middle enlarged to fill the tall frame, so their strip is drawn larger to match it.
    "short": {"shots": WORK / "short_shots", "size": (1080, 1920), "scale": 6, "strip_size": (1080, 498), "strip_scale": 3},
    # The Google Play video shows the game as a phone gives it, so its shots carry the phone's interface and its taps.
    "phone": {"shots": WORK / "phone_shots", "size": (1920, 1080), "scale": 4, "flags": ["--phone"]},
    # Apple takes an app preview at 1920x886 whatever iPhone it is shown on. 886 is not a whole number of game pixels,
    # so the game renders the 1920x888 above it, at the same four screen pixels to the game pixel as the screenshots,
    # and the encode crops the two spare rows away. Nothing is ever resized by a fraction.
    "app_store": {"shots": WORK / "app_store_shots", "size": (1920, 888), "scale": 4, "flags": ["--phone"]},
}
# The cuts whose .mp4 is brought to a set loudness, in LUFS, rather than left as the edit mixed it.
LOUDNESS = {"did_you_know": -16.0}
# The cuts with a format of their own; every other cut is a short.
CUT_FORMATS = {"trailer": "trailer", "website": "trailer", "play_store": "phone", "app_store": "app_store"}


def godot(args, size):
    """Runs Godot at the cut's size, which movie mode takes from the project's window setting when the game starts."""
    override = ROOT / "game" / "override.cfg"
    if override.exists():
        sys.exit(f"{override} already exists; move it aside first")
    override.write_text(f"[display]\n\nwindow/size/window_width_override={size[0]}\nwindow/size/window_height_override={size[1]}\n\n"
                        "[editor]\n\nmovie_writer/mjpeg_quality=0.95\n")
    try:
        subprocess.run([str(GODOT), "--path", str(ROOT / "game"), *args], check=True)
    finally:
        override.unlink()


def window(fmt):
    return [f"--window={fmt['size'][0]}x{fmt['size'][1]}", f"--scale={fmt['scale']}"]


def record(name, fmt):
    seconds, flags = SHOTS[name]
    if fmt is FORMATS["short"] and "--no-hud" not in flags:
        flags = flags + HUD_OFF
    folder = fmt["shots"] / name
    if folder.exists():
        shutil.rmtree(folder)
    folder.mkdir(parents=True)
    # A .png movie is written as numbered frames with the sound beside them in a .wav of the same name.
    strip = "--strip" in flags
    size = fmt["strip_size"] if strip else fmt["size"]
    shape = [f"--scale={fmt['strip_scale']}", f"--strip-width={size[0]}"] if strip else window(fmt)
    godot(["--write-movie", str(folder / "f.png"), "--fixed-fps", str(FPS), "--quit-after", str(seconds * FPS),
           "--", "--demo", "--no-music", "--no-ambience", *shape, *fmt.get("flags", []), f"--trailer-shot={name}",
           *flags, "--quiet-start"], size)


def render(fmt, cut, start=0.0):
    """Renders the cut, or with a start time a preview from that moment on into the work folder."""
    out = WORK / "preview.avi" if start else VIDEOS / NAMES[cut]
    out.parent.mkdir(parents=True, exist_ok=True)
    # The edit quits when it ends; the frame limit only stops a run whose script failed to load from going on forever.
    desk = None
    if "strip_size" in fmt:
        desk = desktop_frame(fmt["size"], WORK / f"desktop_{fmt['size'][0]}x{fmt['size'][1]}.png")
    desk_args = [f"--desktop={desk[0]}", f"--taskbar={desk[1]}"] if desk else []
    godot(["--write-movie", str(out), "--fixed-fps", str(FPS), "--quit-after", str(200 * FPS), "res://tools/trailer/edit.tscn",
           "--", "--readonly", *window(fmt), f"--shots={fmt['shots']}", f"--cut={cut}", f"--from={start}", *desk_args],
          fmt["size"])
    if start:
        print(f"ready: {out}")
    elif cut in LOUDNESS:
        import make_devlog
        make_devlog.encode(out, out.with_suffix(".mp4"), LOUDNESS[cut])
        out.unlink()
        print(f"ready: {out.with_suffix('.mp4')}")
    elif out.suffix == ".avi":
        mp4_copy(out)
        print(f"ready: {out}")
    else:
        app_store_mp4(out)


def mp4_copy(avi):
    """Writes an .mp4 beside the .avi: about a tenth of its size, and the format Instagram, TikTok and most upload pages
    want. Skipped without ffmpeg."""
    if not FFMPEG.exists():
        print("no ffmpeg, so no .mp4 copy")
        return
    subprocess.run([str(FFMPEG), "-y", "-loglevel", "error", "-i", str(avi), "-c:v", "libx264", "-preset", "slow", "-crf", "16",
                    "-pix_fmt", "yuv420p", "-c:a", "aac", "-b:a", "192k", "-movflags", "+faststart", str(avi.with_suffix(".mp4"))],
                   check=True)


def app_store_mp4(frames):
    """Apple's app preview, encoded from the frames Godot wrote: cropped from the 1920x888 the game renders in whole
    pixels to the 1920x886 App Store Connect takes, then H.264 at 11 Mbps with AAC stereo at 48 kHz, inside Apple's
    limits of 10 to 12 Mbps, 30 frames a second and 15 to 30 seconds. Skipped without ffmpeg, as on a Mac, where
    tools/trailer/app_store_encode.swift makes the same file from the same frames."""
    out = frames.with_suffix(".mp4")
    if not FFMPEG.exists():
        print(f"no ffmpeg, so no {out.name}; encode {frames.parent} another way")
        return
    subprocess.run([str(FFMPEG), "-y", "-loglevel", "error", "-framerate", str(FPS),
                    "-start_number", "0", "-i", str(frames.parent / f"{frames.stem}%08d.png"), "-i", str(frames.with_suffix(".wav")),
                    "-filter:v", "crop=1920:886:0:1", "-c:v", "libx264", "-profile:v", "high", "-level", "4.0",
                    "-preset", "slow", "-b:v", "11M", "-maxrate", "12M", "-bufsize", "24M", "-pix_fmt", "yuv420p",
                    "-r", str(FPS), "-c:a", "aac", "-b:a", "256k", "-ar", "48000", "-ac", "2",
                    "-movflags", "+faststart", str(out)], check=True)
    print(f"ready: {out}")


def desktop_frame(size, out):
    """The player's own desktop screenshot, marketing/desktop.png, cut to the frame's shape from its bottom, where the
    strip sits, and scaled to fit. Returns the path and how tall the taskbar is in it, or None without a screenshot."""
    if not DESKTOP.exists():
        return None
    from PIL import Image
    shot = Image.open(DESKTOP).convert("RGB")
    tall = round(shot.width * size[1] / size[0])
    if tall <= shot.height:
        shot = shot.crop((0, shot.height - tall, shot.width, shot.height))
    else:
        wide = round(shot.height * size[0] / size[1])
        shot = shot.crop(((shot.width - wide) // 2, 0, (shot.width - wide) // 2 + wide, shot.height))
    taskbar = taskbar_height(shot)
    factor = size[0] / shot.width
    shot.resize(size, Image.LANCZOS).save(out)
    return out, round(taskbar * factor)


def taskbar_height(shot):
    """How tall the taskbar along the screenshot's bottom is: the rows up from the bottom that keep the bottom row's
    dark, even colour. A row's median is used, so the app icons on the taskbar do not break it up."""
    import numpy as np
    rows = np.median(np.asarray(shot.convert("L"), dtype=float), axis=1)
    base = rows[-1]
    height = 0
    while height < len(rows) // 4 and abs(rows[-1 - height] - base) < 12:
        height += 1
    return height


def main():
    args = sys.argv[1:]
    cut = "trailer"
    for a in args:
        if a.startswith("--cut="):
            cut = a.split("=", 1)[1]
            if cut not in NAMES:
                sys.exit(f"no cut named {cut}; the cuts are {', '.join(NAMES)}")
    args = [a for a in args if not a.startswith("--cut=")]
    fmt = FORMATS[CUT_FORMATS.get(cut, "short")]
    names = CUT_SHOTS[cut] or CUT_SHOTS["trailer"]
    if args[:1] == ["shots"]:
        for name in args[1:] or names:
            record(name, fmt)
        return
    if args[:1] != ["render"]:
        for name in names:
            if not (fmt["shots"] / name / "f.wav").exists():
                record(name, fmt)
    render(fmt, cut, float(args[1]) if args[:1] == ["render"] and len(args) > 1 else 0.0)


if __name__ == "__main__":
    main()
