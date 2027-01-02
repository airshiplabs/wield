#!/bin/zsh
ax=/private/tmp/claude-501/s/372529086735/scratchpad/ax
d=/private/tmp/claude-501/s/372529086735/scratchpad/secure
$ax/page plain &
pg=$!
sleep 3
$d/hotkey &
kw=$!
sleep 3.2
$d/secure 3 &
sc=$!
wait $kw
wait $sc
kill $pg 2>/dev/null; wait $pg 2>/dev/null
ioreg -l -w 0 | grep -c kCGSSessionSecureInputPID
