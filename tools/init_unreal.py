# Runs at editor startup. If C:/AbyssMH/Saved/job.txt exists, runs a script with the args in it (one line), then deletes the job file.
# First token may be "--script C:/path.py" (default C:/AbyssMH/mh_faces.py).
import os, sys, unreal
JOB = "C:/AbyssMH/Saved/job.txt"
if os.path.exists(JOB):
    with open(JOB, encoding="utf-8") as f:
        args = f.read().split()
    os.remove(JOB)
    script = "C:/AbyssMH/mh_faces.py"
    if args[:1] == ["--script"]:
        script, args = args[1], args[2:]
    unreal.log("[mh_faces] job: " + script + " " + " ".join(args))
    sys.argv = [os.path.basename(script)] + args
    g = {"__name__": "__mh_job__", "__file__": script}
    with open(script, encoding="utf-8-sig") as f:
        exec(compile(f.read(), script, "exec"), g)
