lang="pl"
if [ "$1" != '' ]; then
  lang=$1
fi

output=$(ez-code kernel.ez -$lang)
if [ $? != "0" ]; then
    echo "ERROR: $output"
    exit 1;
fi

if [ $lang = 'js' ]; then
    echo "$output" > client/kernel.js
    exit 0;
fi

stub=$(cat kernel_stub.pl)
result=$stub$'\n'$output
echo "$result"> kernel.pl
echo "DONE"
