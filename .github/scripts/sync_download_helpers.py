"""Embed the shared downloader into standalone NAS scripts."""

from pathlib import Path


ROOT = Path(__file__).resolve().parents[2]
HELPER = Path(__file__).with_name("github-download.sh")
SCRIPTS = ("mp-setup-choose.sh", "mp-setup.sh", "update_mp_core.sh")
START = "# BEGIN SHARED GITHUB DOWNLOADER"
END = "# END SHARED GITHUB DOWNLOADER"


def main():
    block = f"{START}\n{HELPER.read_text().rstrip()}\n{END}"
    for name in SCRIPTS:
        path = ROOT / name
        text = path.read_text()
        start = text.index(START)
        end = text.index(END) + len(END)
        path.write_text(text[:start] + block + text[end:])


if __name__ == "__main__":
    main()
