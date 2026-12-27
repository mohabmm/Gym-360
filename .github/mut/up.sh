cd gym-360-web; (nohup node flows/stub/server.mjs 4610 > /tmp/stub.log 2>&1 &)
(cd apps/gym-staff && NEXTAUTH_URL=http://localhost:4611 nohup npx next start -p 4611 > /tmp/staff.log 2>&1 &)
(cd apps/admin && NEXTAUTH_URL=http://localhost:4612 nohup npx next start -p 4612 > /tmp/admin.log 2>&1 &)
for u in 4610/health 4611/login 4612/login; do for i in $(seq 60); do curl -sf -o /dev/null http://localhost:$u && break; sleep 1; done; done; echo up
