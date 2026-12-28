# get.sh <run> <artifact>
cd /home/claude/art; echo "$1 $2" > want; git add -A; git commit -qm "Scratch: read results"; git push -qf https://github.com/mohabmm/Gym-360 HEAD:refs/heads/scratch/art 2>&1 | grep -v remote
sleep 25; rm -rf /home/claude/art-out; git clone -q --depth 1 -b scratch/art-results https://github.com/mohabmm/Gym-360 /home/claude/art-out; find /home/claude/art-out -type f -not -path "*/.git/*" | head -20
