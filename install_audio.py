"""Install only the three CSS head-impact sounds from a local donor."""
import argparse
from io import BytesIO
from pathlib import Path
import wave

from source_vpk import VPK

NAMES = ("headshot1.wav", "headshot2.wav", "bhit_helmet-1.wav")
LAYER = "0 - Headshot Feedback Audio"


def install(game, donor):
    custom = game / "custom"
    if not (game / "gameinfo.txt").is_file() or not custom.is_dir():
        raise ValueError("Choose the CSS cstrike directory containing gameinfo.txt and custom.")
    archive = VPK(donor) if donor.is_file() else None
    files = {}
    for name in NAMES:
        relative = Path("sound/player") / name
        data = archive.read(relative.as_posix()) if archive else (donor / relative).read_bytes()
        with wave.open(BytesIO(data), "rb") as sound:
            if sound.getnchannels() != 1 or sound.getsampwidth() != 2 or not sound.getnframes():
                raise ValueError(f"{name} must be a nonempty 16-bit mono PCM WAV.")
        files[relative] = data
    target = custom / LAYER
    for relative, data in files.items():
        path = target / relative
        if path.exists() and path.read_bytes() != data:
            raise FileExistsError(f"Move the existing layer before installing another sound set: {path}")
    for relative, data in files.items():
        path = target / relative
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_bytes(data)
        if path.read_bytes() != data:
            raise OSError(f"Verification failed: {path}")
        print(path)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("cstrike", type=Path)
    parser.add_argument("donor", type=Path, help="Local VPK or folder with sound/player")
    args = parser.parse_args()
    install(args.cstrike, args.donor)
