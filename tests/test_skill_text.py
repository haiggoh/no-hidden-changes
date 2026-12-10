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
    assert "references/editing-files-safely.md" in text  # the section links the detail file


def test_producer_rule_in_detail():
    detail = DETAIL.read_text(encoding="utf-8")
    assert "producer" in detail
    assert re.search(r"stop\b.{0,60}\bwatch\b", detail, re.S)
    assert "fixed once, may recur" in detail
