"""Skill-text contract (obs 0213): removing an artifact a tool created is unfinished
until its producer is named and stopped or watched; a removal whose producer is
unknown and unwatched is reported as "fixed once, may recur".

Pinned: the imperative trigger lives in SKILL.md within the 1500-word body budget,
the SKILL.md section links the detail reference (reachable), and the detail file
carries the producer / stop-or-watch rule plus the "fixed once, may recur" wording.
"""
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
SKILL = ROOT / "skills" / "no-hidden-changes" / "SKILL.md"
DETAIL = ROOT / "skills" / "no-hidden-changes" / "references" / "editing-files-safely.md"
BUDGET = 1500  # check-code SKILL-BUDGET default; CHECK_CODE_SKILL_BUDGET_WORDS overrides


def body(path):
    text = path.read_text(encoding="utf-8")
    m = re.match(r"^---\n.*?\n---\n", text, re.S)
    return text[m.end():] if m else text


def test_skill_md_body_within_budget():
    assert len(body(SKILL).split()) <= BUDGET


def test_tool_artifact_removal_trigger_in_skill():
    text = body(SKILL)
    assert "Tool-made artifact removed?" in text
    assert "stop or watch; record" in text  # the delivered imperative, not just the trigger
    # the section links the detail file AFTER the trigger, not via a pre-existing line
    assert text.index("references/editing-files-safely.md", text.index("Tool-made artifact removed?"))


def test_producer_rule_in_detail():
    detail = DETAIL.read_text(encoding="utf-8")
    for phrase in ("name the producer", "stop it", "notice-only watch for reappearance",
                   "fixed once, may recur", "until the producer is disabled"):
        assert phrase in detail, phrase
