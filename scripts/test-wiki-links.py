#!/usr/bin/env python3
"""Check the Help index and GitHub wiki links without requiring network access."""
import re
import unittest
from pathlib import Path
from urllib.parse import unquote, urlsplit

WIKI = Path(__file__).resolve().parents[1] / "wiki"
BASE = "https://github.com/nobbbbby/Alertivity/wiki/"
PAGES = {path.stem: path.read_text(encoding="utf-8") for path in WIKI.glob("*.md")}


def links(markdown):
    return re.findall(r"\]\(([^)]+)\)", markdown)


def anchors(markdown):
    # The linked section titles use plain text. GitHub removes punctuation
    # (including parentheses) and replaces each space with a hyphen.
    for title in re.findall(r"^#+ (.+)$", markdown, re.MULTILINE):
        yield re.sub(r"[^\w -]", "", title.lower()).replace(" ", "-")


class WikiLinksTests(unittest.TestCase):
    def test_help_index_links_to_user_guides(self):
        home = links(PAGES["Home"])
        for page in ("Getting-Started", "Metrics-and-Status", "Settings",
                     "Notifications-and-Permissions", "Process-Insights", "Troubleshooting"):
            self.assertIn(BASE + page, home)

    def test_wiki_pages_and_sections_exist(self):
        for source, markdown in PAGES.items():
            for link in links(markdown):
                if not link.startswith((BASE, "#")):
                    continue
                with self.subTest(source=source, link=link):
                    target = urlsplit(link)
                    page = unquote(target.path.split("/")[-1]) or source
                    self.assertIn(page, PAGES.keys())
                    if target.fragment:
                        self.assertIn(unquote(target.fragment), set(anchors(PAGES[page])))


if __name__ == "__main__":
    unittest.main()
