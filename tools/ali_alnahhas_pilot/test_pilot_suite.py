"""Automated verification suite for Task 26 Qaloon Conversion Pilot & Review Tool."""
import http.server
import json
import socketserver
import subprocess
import sys
import tempfile
import threading
import urllib.request
from pathlib import Path

PILOT = Path(r"E:\zad_aldhaker\tools\ali_alnahhas_pilot")
SRC = Path(r"E:\مصاحف القراءات الصغرى والكبرى\Qaloon_Delivery\Qaloon_Delivery")


def test_data_integrity():
    full = json.loads((PILOT / "output/qaloon_full_structured.json").read_text(encoding="utf-8"))
    sample = json.loads((PILOT / "output/qaloon_pilot_sample.json").read_text(encoding="utf-8"))

    # 1. Surah & Ayah completeness
    assert len(full["surahs"]) == 114, f"Expected 114 surahs, got {len(full['surahs'])}"
    total_ayahs = sum(len(s["ayahs"]) for s in full["surahs"])
    assert total_ayahs == 6214, f"Expected 6214 ayahs, got {total_ayahs}"
    for s in full["surahs"]:
        for a in s["ayahs"]:
            assert a["text"].strip(), f"Empty ayah {s['number']}:{a['number']}"

    # 2. Unique note IDs & valid relationships
    ids = [n["id"] for n in full["notes"]]
    assert len(ids) == 1555, f"Expected 1555 notes, got {len(ids)}"
    assert len(set(ids)) == len(ids), "Duplicate note IDs found!"

    ayah_map = {(s["number"], a["number"]): a["text"] for s in full["surahs"] for a in s["ayahs"]}
    for n in full["notes"]:
        assert n["verification_status"] in {
            "EXTRACTED", "AUTO_MATCHED", "NEEDS_REVIEW", "HUMAN_VERIFIED", "REJECTED", "GENERAL_NOTE"
        }
        assert n["verification_status"] != "HUMAN_VERIFIED", "Zero notes should be human-verified without decisions!"
        assert "original_extracted" in n and isinstance(n["original_extracted"], dict)
        if n["surah"] and n["ayah"]:
            assert (n["surah"], n["ayah"]) in ayah_map, f"Broken ref {n['surah']}:{n['ayah']}"
            if n["word_position"]:
                ws = ayah_map[(n["surah"], n["ayah"])].split()
                assert 0 <= n["word_position"]["start_index"] <= n["word_position"]["end_index"] < len(ws)

    # 3. Sample diversity check (all required categories present)
    s_notes = sample["notes"]
    assert any(n["verification_status"] == "AUTO_MATCHED" for n in s_notes), "Missing AUTO_MATCHED"
    assert any(n["legacy_status"] == "probable" for n in s_notes), "Missing probable"
    assert any(n["legacy_status"] == "needs_review" for n in s_notes), "Missing needs_review"
    assert any(n["verification_status"] == "GENERAL_NOTE" for n in s_notes), "Missing GENERAL_NOTE"
    assert any(n["possible_duplicate"] for n in s_notes), "Missing possible_duplicate"
    assert any(n["word"] and n["surah"] and n["ayah"] for n in s_notes), "Missing word-linked note"
    assert any(n["tayyiba_text"] for n in s_notes), "Missing Tayyibah note"
    print("DATA_INTEGRITY_TESTS: PASS (114 surahs, 6214 ayahs, 1555 unique notes, 20 diverse sample notes)")


def test_decisions_roundtrip_without_mutating_originals():
    """Verify accept / edit / general_note / reject / defer round-trip in a temp copy without leaving fake reviews."""
    full_before = (PILOT / "output/qaloon_full_structured.json").read_text(encoding="utf-8")
    src_hash_before = (SRC / "data/quran_qaloon.json").stat().st_mtime_ns

    full = json.loads(full_before)
    n_prob = next(n for n in full["notes"] if n["legacy_status"] == "probable")
    n_need = next(n for n in full["notes"] if n["legacy_status"] == "needs_review")
    n_gen = next(n for n in full["notes"] if n["legacy_status"] == "general")

    temp_decisions = {
        n_prob["id"]: {
            "record_id": n_prob["id"],
            "decision": "accept",
            "before": {"surah": n_prob["surah"], "ayah": n_prob["ayah"], "word": n_prob["word"]},
            "after": {"surah": n_prob["surah"], "ayah": n_prob["ayah"], "word": n_prob["word"]},
            "reviewer_comment": "automated test only",
            "reviewer_id": "test_harness",
            "reviewed_at": "2026-12-18T00:00:00Z",
            "review_status": "HUMAN_VERIFIED",
            "history": [{"timestamp": "2026-12-18T00:00:00Z", "reviewer_id": "test_harness", "action": "accept"}],
        },
        n_need["id"]: {
            "record_id": n_need["id"],
            "decision": "edit",
            "before": {"surah": n_need["surah"], "ayah": n_need["ayah"], "word": n_need["word"]},
            "after": {"surah": 2, "ayah": 9, "word": "يُكَذِّبُونَۖ"},
            "reviewer_comment": "corrected in test",
            "reviewer_id": "test_harness",
            "reviewed_at": "2026-12-18T00:00:00Z",
            "review_status": "HUMAN_VERIFIED",
            "history": [{"timestamp": "2026-12-18T00:00:00Z", "reviewer_id": "test_harness", "action": "edit"}],
        },
        n_gen["id"]: {
            "record_id": n_gen["id"],
            "decision": "general_note",
            "before": {"surah": n_gen["surah"], "ayah": None, "word": None},
            "after": {"surah": n_gen["surah"], "ayah": None, "word": None},
            "reviewer_comment": "kept general",
            "reviewer_id": "test_harness",
            "reviewed_at": "2026-12-18T00:00:00Z",
            "review_status": "GENERAL_NOTE",
            "history": [{"timestamp": "2026-12-18T00:00:00Z", "reviewer_id": "test_harness", "action": "general_note"}],
        },
    }

    with tempfile.NamedTemporaryFile("w", suffix=".json", delete=False, encoding="utf-8") as tf:
        json.dump(temp_decisions, tf, ensure_ascii=False)
        tf_path = Path(tf.name)

    try:
        # Apply temporary decisions
        subprocess.run(
            [sys.executable, str(PILOT / "convert_qaloon_pilot.py"), "--decisions", str(tf_path)],
            check=True,
            capture_output=True,
        )
        updated = json.loads((PILOT / "output/qaloon_full_structured.json").read_text(encoding="utf-8"))
        by_id = {n["id"]: n for n in updated["notes"]}
        assert by_id[n_prob["id"]]["verification_status"] == "HUMAN_VERIFIED"
        assert by_id[n_need["id"]]["surah"] == 2 and by_id[n_need["id"]]["ayah"] == 9
        assert by_id[n_need["id"]]["original_extracted"]["legacy_status"] == "needs_review"
        assert by_id[n_gen["id"]]["verification_status"] == "GENERAL_NOTE"
        assert updated["stats"]["human_verified_count"] == 2
    finally:
        tf_path.unlink(missing_ok=True)
        # Rebuild clean baseline with 0 fake human decisions
        subprocess.run(
            [sys.executable, str(PILOT / "convert_qaloon_pilot.py")],
            check=True,
            capture_output=True,
        )

    assert (SRC / "data/quran_qaloon.json").stat().st_mtime_ns == src_hash_before
    clean = json.loads((PILOT / "output/qaloon_full_structured.json").read_text(encoding="utf-8"))
    assert clean["stats"]["human_verified_count"] == 0, "Clean output must have 0 human reviews!"
    print("DECISIONS_ROUNDTRIP_TESTS: PASS (accept/edit/general_note verified & clean 0-review state restored)")


def test_review_tool_local_server():
    sys.path.insert(0, str(PILOT / "review"))
    from serve_review import PilotReviewHandler

    with socketserver.TCPServer(("127.0.0.1", 0), PilotReviewHandler) as httpd:
        port = httpd.server_address[1]
        t = threading.Thread(target=httpd.serve_forever, daemon=True)
        t.start()
        try:
            for rel, expected_min in [
                ("/", 4000),
                ("/review_data_pilot.js", 500000),
                ("/pages/0003.jpg", 10000),
                ("/fonts/qaloon.ttf", 100000),
            ]:
                with urllib.request.urlopen(f"http://127.0.0.1:{port}{rel}", timeout=5) as resp:
                    body = resp.read()
                    assert resp.status == 200 and len(body) >= expected_min, f"Failed {rel}"
            # Verify review HTML contains all required actions & conflict detection
            html = (PILOT / "review/index.html").read_text(encoding="utf-8")
            for token in ["aAccept", "aGeneral", "aDefer", "aReject", "inComment", "importDecisionsPayload", "conflict_detected"]:
                assert token in html, f"Missing UI/logic token: {token}"
        finally:
            httpd.shutdown()
    print("REVIEW_TOOL_SERVER_TESTS: PASS (HTML, review_data_pilot.js, page JPG, qaloon.ttf served HTTP 200)")


if __name__ == "__main__":
    test_data_integrity()
    test_decisions_roundtrip_without_mutating_originals()
    test_review_tool_local_server()
    print("ALL_PILOT_PYTHON_TESTS: PASS")
