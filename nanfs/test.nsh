# NANIX script-mode smoke
name=world
echo hello $name
if test -e /test.nsh; then
echo if-ok
else
echo if-bad
fi
i=0
while test $i != 3; do
echo loop $i
i=3
done
for x in aa bb; do
echo item $x
done
case $name in
world) echo case-ok ;;
*) echo case-bad ;;
esac
greet() {
echo from-func
}
greet
echo script-done
n=2
if test $n = 1; then
echo elif-one
elif test $n = 2; then
echo elif-two
elif test $n = 3; then
echo elif-three
else
echo elif-else
fi
