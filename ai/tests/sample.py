"""Generate a tiny text PDF with different facts on each page."""
import sys
from pathlib import Path

import pymupdf


def sample():
    sections = [
        ("The field team", "The Cedar research team studies coastal birds.\nIts field station is in Harbor Bay."),
        ("Expedition schedule", "The Cedar expedition departs on 17 April 2031.\nThe ship is named Silver Finch.\nThe voyage lasts nine days."),
        ("Equipment", "The crew will carry four solar cameras and a\nweatherproof notebook for each researcher."),
    ]
    with pymupdf.open() as pdf:
        for n, (title, text) in enumerate(sections, 1):
            page = pdf.new_page(width=480, height=520)
            page.draw_rect(page.rect, color=None, fill=(.95, .97, 1))
            page.insert_text((40, 56), f"CEDAR   /   FIELD NOTES                                     0{n}", fontname="hebo", fontsize=12, color=(.29, .32, .68))
            page.draw_line((40, 78), (440, 78), color=(.71, .76, .94))
            page.insert_text((40, 175), title, fontname="hebo", fontsize=29, color=(.09, .12, .26))
            page.insert_text((40, 222), text, fontsize=16, lineheight=1.6, color=(.19, .25, .41))
        return pdf.tobytes()


if __name__ == "__main__":
    Path(sys.argv[1]).write_bytes(sample())
