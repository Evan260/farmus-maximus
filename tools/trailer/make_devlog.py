"""Make a narrated dev log short for YouTube Shorts, Reels and TikTok: the narration is spoken by ElevenLabs, the
estate shots are recorded in movie mode like the trailer's, and game/tools/trailer/devlog.gd cuts them together with
captions that follow the words.

Usage:
  python tools/trailer/make_devlog.py lead_wine          voices and records whatever is missing, then renders
  python tools/trailer/make_devlog.py lead_wine voice    speaks the narration again
  python tools/trailer/make_devlog.py lead_wine shots    records the shots again
  python tools/trailer/make_devlog.py lead_wine render   renders from the voice and shots already made

The narration needs ELEVENLABS_API_KEY in the environment. Each episode renders into its own folder in
marketing/recordings/videos/dev_logs/, with the game's music.
"""
import base64
import json
import os
import random
import subprocess
import sys
import time
import urllib.error
import urllib.request
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import make_trailer as trailer  # noqa: E402

VOICE_ID = "iP95p4xoKVk53GoZ742B"
MODEL = "eleven_v4"
VOICE_LUFS = -22.0
DEV_LOGS = trailer.VIDEOS / "dev_logs"
LINK = "https://slowsundaygames.com/farmus-maximus/"
EPISODES = {
    "lead_wine": {
        "folder": "dev_day_4",
        # Each take is spoken in one go, so its sentences keep their natural rhythm; the edit cuts between takes.
        "takes": [
            "Day 4 of making a cozy Roman farming game. Today, I made the wine historically accurate. Romans boiled "
            "their grape juice in lead pots. The lead made it sweeter. Lead. The poison. They put it in their wine. "
            "They put it in their food. So now your wine is sweeter, it sells for more, and...",
            "Anyway. The wine is normal again. Follow for day 5.",
        ],
        "shots": ["dev_hills", "dev_press", "dev_cellar", "dev_bakery", "dev_cart", "dev_dusk"],
        "title": "Day 4 of making a cozy Roman farming game",
        "description": "Today I made the wine historically accurate. Romans really did boil grape juice in lead pots to "
                       "sweeten it. Farmus Maximus is a cozy Roman farming game, out now and free to try at "
                       "slowsundaygames.com. Follow for day 5.",
    },
    "day_1": {
        "folder": "dev_day_1",
        "takes": [
            "Day 1 of making a cozy Roman farming game. Here's everything I have so far... Today I added a sky. Some "
            "hills. A farmhouse. It's a ruin, on purpose. And a donkey. Then I read that a Roman empress kept five "
            "hundred donkeys, just to bathe in their milk. Every day. So I added five hundred donkeys.",
            "The game ran at three frames a second. So I deleted four hundred and ninety-nine.",
            "Follow for day 2.",
        ],
        "shots": ["dev_day1"],
        # Its shot acts on the narrator's words, so it is recorded again whenever the narration is.
        "timed": True,
        "title": "Day 1 of making a cozy Roman farming game",
        "description": "A Roman empress really did keep 500 donkeys so she could bathe in their milk every day. Farmus "
                       "Maximus is a cozy Roman farming game, out now and free to try at slowsundaygames.com. Follow "
                       "for day 2.",
    },
    "roof": {
        "folder": "dev_day_2",
        "takes": [
            "Day 2 of making a cozy Roman farming game. Today I added a roof. Three tiles. Then I read archaeologists keep "
            "finding Roman roof tiles with dog paw prints in them. Dogs walked on the clay while it dried. Nobody stopped "
            "them.",
            "So the dog is now in charge of quality control.",
            "Follow for day 3.",
        ],
        "shots": ["dev_roof", "dev_roof_dog", "dev_roof_pet"],
        "title": "Day 2 of making a cozy Roman farming game",
        "description": "Archaeologists really do keep finding Roman roof tiles with dog paw prints in them. Farmus Maximus is "
                       "a cozy Roman farming game, out now and free to try at slowsundaygames.com. Follow for day 3.",
    },
    "northern_lights": {
        "folder": "dev_day_3",
        "takes": [
            "Day 3 of making a cozy Roman farming game. Today I added the northern lights. They almost never reach "
            "Italy. But once, in Roman times, they did. People thought their port town was on fire. The fire brigade "
            "rushed over to put it out.",
            "It was the sky. So now they're rare. Seven percent of nights.",
            "Follow for day 4.",
        ],
        "shots": ["dev_aurora"],
        "title": "Day 3 of making a cozy Roman farming game",
        "description": "A Roman writer recorded the night the sky glowed and the fire brigade rushed to save Rome's port from "
                       "a fire that wasn't there. Farmus Maximus is a cozy Roman farming game, out now and free to try "
                       "at slowsundaygames.com. Follow for day 4.",
    },
    "sundial": {
        "folder": "dev_day_5",
        "takes": [
            "Day 5 of making a cozy Roman farming game. Today I added a sundial. Then I read Rome once got a sundial "
            "from Sicily. It was set for Sicily, so in Rome it was wrong. Everyone used it anyway. For ninety-nine years.",
            "So mine is wrong too. A fix is coming. In ninety-nine years.",
            "Follow for day 6.",
        ],
        "shots": ["dev_sundial", "dev_sundial_day"],
        "title": "Day 5 of making a cozy Roman farming game",
        "description": "Rome really did tell the time by a sundial made for Sicily, wrong, for 99 years. Farmus Maximus is a "
                       "cozy Roman farming game, out now and free to try at slowsundaygames.com. Follow for day 6.",
    },
    # The ads below are voiced by the studio's local voice, Chatterbox cloning a blend of Kokoro's Puck and Fenrir, whose
    # takes and word timings are written straight into marketing/recordings/content/devlog/<name>, so `voice` is never run
    # for them. Each renders into its own folder among the ads rather than the dev logs.
    "gonna_flop": {
        "ad": "short_gonna_flop",
        "takes": [
            "My farming game is gonna flop. Nobody needs another farming game. You already have one. And you never have "
            "time to play it.",
            "Fair. So I made one you don't have to play. It lives on your taskbar, on top of everything. While you work, "
            "it farms. While you play something else, it bakes bread. The dog does nothing. You can pet him anyway. Close "
            "it, and it keeps farming while you're gone. And slowly, a ruined Roman farmhouse turns into this.",
            "So maybe... it won't flop?",
        ],
        "shots": ["helper", "pasture", "vineyard", "desk", "staff_farmhand", "bakery", "pet", "timelapse", "stages"],
        "title": "My Farming Game Is Gonna Flop",
        "description": "Free to try at slowsundaygames.com (link in bio)\n\n"
                       "Nobody needs another farming game, so I made one you don't have to play. It sits on your taskbar "
                       "and farms while you work. Farmus Maximus is a cozy Roman farming game.\n\n"
                       "Music: \"Bard's Tales: Peaceful Harp Music Pack\" by Amos Cháb (Mythago Music)\n"
                       "Stork bill clattering by dobroide (freesound.org), CC BY 4.0\n"
                       "Hoopoe call from 20070407.morning.hoopoe by dobroide (freesound.org), CC BY 4.0\n"
                       "Licence: https://creativecommons.org/licenses/by/4.0/\n\n"
                       "#cozygames #indiegame #pixelart #farmingsim #shorts",
    },
    "roman_bread": {
        "ad": "short_roman_bread",
        "takes": [
            "This bread sat in a Roman oven for almost eighteen hundred years. A volcano buried a whole Roman town, bakery "
            "and all. When diggers finally opened the oven, eighty-one loaves were still inside. Burnt black. But you can "
            "still see where the baker scored each loaf into slices, so it was easy to share.",
            "So my Roman farm has a bakery with the same kind of oven. It bakes all night.",
            "And unlike his bread, mine actually makes it to market.",
        ],
        "shots": ["dev_bakery", "dev_hills", "bread_night", "bakery", "bread_cart"],
        "title": "This Bread Sat in a Roman Oven for 1,800 Years",
        "description": "Free to try at slowsundaygames.com (link in bio)\n\n"
                       "When a volcano buried the Roman town of Pompeii in AD 79, a bakery's oven was sealed with its "
                       "bread inside. Diggers opened it in 1862 and found 81 loaves, charred black and still scored into "
                       "slices. Farmus Maximus is a cozy Roman farming game with a bakery of its own.\n\n"
                       "Music: \"Bard's Tales: Peaceful Harp Music Pack\" by Amos Cháb (Mythago Music)\n"
                       "Stork bill clattering by dobroide (freesound.org), CC BY 4.0\n"
                       "Hoopoe call from 20070407.morning.hoopoe by dobroide (freesound.org), CC BY 4.0\n"
                       "Licence: https://creativecommons.org/licenses/by/4.0/\n\n"
                       "#cozygames #indiegame #pixelart #farmingsim #shorts",
    },
}
# The ads' sound is brought to this loudness, in LUFS.
AD_LUFS = -16.0


def voice(episode, out):
    """Speaks each take and saves it as a .wav with a list of its words and when each is said."""
    key = os.environ.get("ELEVENLABS_API_KEY")
    if not key:
        sys.exit("set ELEVENLABS_API_KEY to speak the narration")
    out.mkdir(parents=True, exist_ok=True)
    for i, text in enumerate(episode["takes"]):
        req = urllib.request.Request(
            f"https://api.elevenlabs.io/v1/text-to-speech/{VOICE_ID}/with-timestamps",
            data=json.dumps({"text": text, "model_id": MODEL}).encode(),
            headers={"xi-api-key": key, "Content-Type": "application/json"})
        result = speak(req)
        mp3 = out / f"take_{i}.mp3"
        mp3.write_bytes(base64.b64decode(result["audio_base64"]))
        to_wav(mp3, out / f"take_{i}.wav")
        (out / f"take_{i}.json").write_text(json.dumps(words(result["alignment"]), indent=1))


def speak(req):
    """Sends one take, waiting and trying again while the account is busy with other requests."""
    for attempt in range(6):
        try:
            with urllib.request.urlopen(req) as r:
                return json.load(r)
        except urllib.error.HTTPError as e:
            if e.code != 429 or attempt == 5:
                raise
            time.sleep(20 + random.random() * 40)


def to_wav(mp3, wav):
    """Saves a take at the same loudness as the others, since each is spoken separately and comes back a little louder
    or quieter."""
    probe = subprocess.run([str(trailer.FFMPEG), "-hide_banner", "-nostats", "-i", str(mp3), "-af", "ebur128", "-f", "null",
                            "-"], capture_output=True, text=True, check=True).stderr
    loudness = float(probe[probe.rindex("I:"):].split()[1])
    subprocess.run([str(trailer.FFMPEG), "-y", "-loglevel", "error", "-i", str(mp3), "-af", f"volume={VOICE_LUFS - loudness}dB",
                    "-ar", "44100", "-ac", "1", str(wav)], check=True)


def words(alignment):
    """Groups the characters ElevenLabs timed into words, each with its text, start and end in seconds."""
    found = []
    current = None
    for ch, start, end in zip(alignment["characters"], alignment["character_start_times_seconds"],
                              alignment["character_end_times_seconds"]):
        if ch.isspace():
            current = None
            continue
        if current is None:
            current = {"text": "", "start": start, "end": end}
            found.append(current)
        current["text"] += ch
        current["end"] = end
    return found


def folder_of(episode):
    return trailer.VIDEOS / "ads" / episode["ad"] if "ad" in episode else DEV_LOGS / episode["folder"]


def render(name, episode, voice_dir, music):
    fmt = trailer.FORMATS["short"]
    folder = folder_of(episode)
    folder.mkdir(parents=True, exist_ok=True)
    stem = folder.name + ("" if music else "_no_music")
    avi = trailer.WORK / f"{stem}.avi"
    desk = trailer.desktop_frame(fmt["size"], trailer.WORK / f"desktop_{fmt['size'][0]}x{fmt['size'][1]}.png")
    desk_args = [f"--desktop={desk[0]}", f"--taskbar={desk[1]}"] if desk else []
    trailer.godot(["--write-movie", str(avi), "--fixed-fps", str(trailer.FPS), "--quit-after", str(90 * trailer.FPS),
                   "res://tools/trailer/devlog.tscn", "--", "--readonly", *trailer.window(fmt), f"--shots={fmt['shots']}",
                   f"--voice={voice_dir}", f"--episode={name}", *([] if music else ["--no-music"]), *desk_args], fmt["size"])
    mp4 = folder / f"{stem}.mp4"
    encode(avi, mp4, AD_LUFS if "ad" in episode else -14.0)
    avi.unlink()
    print(f"ready: {mp4}")


def encode(avi, mp4, lufs=-14.0):
    """H.264 in the standard HD colours for the phone apps, the sound brought to -14 LUFS, where Shorts, Reels and TikTok
    play it, or to `lufs`, in two passes so the level is set once for the whole video rather than pumped from moment to
    moment."""
    target = f"I={lufs:g}:TP=-1.5:LRA=11"
    # The first frame goes, picture and sound together, since the captions' layer is only drawn from the second.
    source = ["-ss", f"{1 / trailer.FPS:.6f}", "-i", str(avi)]
    probe = subprocess.run([str(trailer.FFMPEG), "-hide_banner", *source, "-af", f"loudnorm={target}:print_format=json",
                            "-f", "null", "-"], capture_output=True, text=True, check=True).stderr
    m = json.loads(probe[probe.rindex("{"):probe.rindex("}") + 1])
    second = (f"loudnorm={target}:measured_I={m['input_i']}:measured_TP={m['input_tp']}:measured_LRA={m['input_lra']}:"
              f"measured_thresh={m['input_thresh']}:offset={m['target_offset']}:linear=true")
    subprocess.run([str(trailer.FFMPEG), "-y", "-loglevel", "error", *source, "-af", second, "-ar", "48000",
                    # The encoder takes its colour tags from the frames, so they are set on the frames here.
                    "-vf", "zscale=rangein=full:range=limited:matrixin=470bg:matrix=709,"
                    "setparams=color_primaries=bt709:color_trc=bt709:colorspace=bt709:range=tv,format=yuv420p",
                    "-colorspace", "bt709", "-color_primaries", "bt709", "-color_trc", "bt709", "-color_range", "tv",
                    "-c:v", "libx264", "-preset", "slow", "-crf", "16", "-pix_fmt", "yuv420p", "-c:a", "aac", "-b:a", "192k",
                    "-movflags", "+faststart", str(mp4)], check=True)


def main():
    if len(sys.argv) < 2 or sys.argv[1] not in EPISODES:
        sys.exit(f"name an episode: {', '.join(EPISODES)}")
    name = sys.argv[1]
    step = sys.argv[2] if len(sys.argv) > 2 else ""
    episode = EPISODES[name]
    voice_dir = trailer.WORK / "devlog" / name
    fmt = trailer.FORMATS["short"]
    voiced = step == "voice" or (step == "" and not (voice_dir / "take_0.json").exists())
    if voiced:
        voice(episode, voice_dir)
    if step == "shots" or (voiced and episode.get("timed")):
        for shot in episode["shots"]:
            trailer.record(shot, fmt)
    elif step == "":
        for shot in episode["shots"]:
            if not (fmt["shots"] / shot / "f.wav").exists():
                trailer.record(shot, fmt)
    if step in ("", "render"):
        folder = folder_of(episode)
        folder.mkdir(parents=True, exist_ok=True)
        (folder / "title.txt").write_text(episode["title"] + "\n", encoding="utf-8")
        # An ad's description is written out whole, in the same form as the other ads'.
        tail = "\n" if "ad" in episode else "\n\n" + LINK + "\n"
        (folder / "description.txt").write_text(episode["description"] + tail, encoding="utf-8")
        render(name, episode, voice_dir, True)


if __name__ == "__main__":
    main()
