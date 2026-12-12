rm -f gamedata.*
rm -f _test.json
export MUD_WIZPWD=JE0PPA
perl ../cli.pl 13 'ready; wizpwd JE0PPA; load test.txt'
perl ../cli.pl 13 'load test-u.txt'
