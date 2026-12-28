#!/bin/bash
# newest phone results into the lists (one at a time)
exec 9>/tmp/refresh.lock; flock 9
cd /home/claude/gather && timeout 150 bash gather.sh >/tmp/refresh.log 2>&1
cd /home/claude/mut4 && python3 sumM.py resM2 | grep -E "fast|slow"
