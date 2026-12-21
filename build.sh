lang="pl"
if [ "$1" != '' ]; then
  lang=$1
fi

sources=(kernel.ez lang-spec.ez)
rm -f _building.ez
for src in "${sources[@]}"; do
    echo "CMPL: $src"
    output=$(ez-code $src -$lang)
    if [ $? != "0" ]; then
        echo "ERR: $output"
        exit 1;
    fi
    cat $src >> _building.ez
    echo >> _building.ez
done

output=$(ez-code _building.ez -$lang)
if [ $? != "0" ]; then
    echo "ERR when building combined: $output"
    exit 1;
fi
rm -f _building.ez

if [ $lang = 'js' ]; then
    echo "$output" > client/kernel.js
else
    cat kernel_stub.pl > kernel.pl
    echo "$output" >> kernel.pl
    echo "1;" >> kernel.pl
fi

echo "DONE"
