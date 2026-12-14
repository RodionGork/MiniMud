lang="$1"
if [ "$lang" = "" ]; then
  echo "Please specify language code as first argument"
  exit 1
fi

rm gamedata.db
perl ../MiniMud/cli.pl uzer "load init-world-$lang.txt"
rm gamedata.db
