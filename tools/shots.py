"""Pulls the tests' pictures out of an Xcode result: shots.py Result.xcresult folder"""
import json, pathlib, re, subprocess, sys, tempfile

out = pathlib.Path(sys.argv[2]); out.mkdir(parents=True, exist_ok=True)
with tempfile.TemporaryDirectory() as raw:
    subprocess.run(["xcrun", "xcresulttool", "export", "attachments", "--path", sys.argv[1], "--output-path", raw], check=True)
    n = 0
    for test in json.loads((pathlib.Path(raw) / "manifest.json").read_text()):
        for a in test["attachments"]:
            # "today-top_0_<uuid>.png" is today-top. Xcode's own pictures of a failure keep their long name.
            name = re.sub(r"_\d+_[0-9A-F-]{36}(?=\.)", "", a["suggestedHumanReadableName"])
            if name.endswith(".png"):
                (pathlib.Path(raw) / a["exportedFileName"]).rename(out / re.sub(r"[^\w.-]", "-", name)); n += 1
            elif name.startswith("App UI hierarchy"):   # what the screen held when a test failed
                t = re.sub(r"\W", "", test.get("testIdentifier", "test").split("/")[-1])
                (pathlib.Path(raw) / a["exportedFileName"]).rename(out / ("fail-" + t + ".txt"))
print(n, "pictures")
sys.exit(0 if n else 1)
