# Runs at editor startup. If C:/AbyssMH/Saved/job.txt exists, runs mh_faces.py with the args in it (one line), then deletes the job file.
import os, sys, unreal
JOB = "C:/AbyssMH/Saved/job.txt"
if os.path.exists(JOB):
    with open(JOB, encoding="utf-8") as f:
        args = f.read().split()
    os.remove(JOB)
    unreal.log("[mh_faces] job args: " + " ".join(args))
    sys.argv = ["mh_faces.py"] + args
    g = {"__name__": "__mh_faces__", "__file__": "C:/AbyssMH/mh_faces.py"}
    with open("C:/AbyssMH/mh_faces.py", encoding="utf-8") as f:
        exec(compile(f.read(), "C:/AbyssMH/mh_faces.py", "exec"), g)
