output=$(./ez-code.pl kernel.ez -pl)
if [ $? != "0" ]; then
    echo "ERROR: $output"
    exit 1;
fi
stub=$(cat kernel_stub.pl)
result=$stub$'\n'$output
echo "$result"> kernel.pl
echo "DONE"
