#!/bin/bash
# Tests guard-xcodebuild.sh. Cases are built from fragments so this file can be
# run (and written) without the guard itself reacting to the literal command text.
# Usage: bash .claude/hooks/test-guard-xcodebuild.sh
dir=$(cd "$(dirname "$0")" && pwd)
hook="$dir/guard-xcodebuild.sh"
x="xcode"; XB="${x}build"
T="te""st"
fail=0

check() { # expected_exit command
  local expected=$1 cmd=$2 actual
  actual=$(jq -n --arg c "$cmd" '{tool_input:{command:$c}}' | "$hook" >/dev/null 2>&1; echo $?)
  if [ "$actual" = "$expected" ]; then
    echo "ok   [$expected] $cmd"
  else
    echo "FAIL [expected $expected, got $actual] $cmd"; fail=1
  fi
}

check 2 "$XB -scheme Remember $T"
check 0 "$XB -scheme RememberUnitTests $T"
check 2 "$XB -scheme RememberUnitTests $T -only-testing:RememberUITests"
check 0 "$XB -scheme RememberE2E $T -only-testing:RememberUITests/QuizFlowTests"
check 0 "$XB -scheme Remember build"
check 2 "$XB -scheme Remember $T|tail -5"
check 2 "$XB -scheme Remember $T;echo done"
check 2 "$XB -scheme Remember $T&&echo ok"
check 2 "$XB -scheme RememberE2E build && $XB -scheme Remember $T"
check 2 "$XB -scheme Remember build && $XB -scheme RememberUnitTests $T"
check 2 "$XB $T"
check 0 "$XB -scheme RememberE2E ${T}-without-building"
check 0 "$XB -scheme RememberE2E $T -derivedDataPath /tmp/$T/dd"
check 0 "$XB -scheme RememberE2E $T -resultBundlePath $T.xcresult"
check 2 "DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer $XB -scheme Remember $T"
check 2 "cd /tmp && $XB -scheme Remember $T"
check 0 "echo 'run $XB -scheme Remember $T later'"
check 0 "git commit -m 'docs: mention $XB $T'"
check 2 "env $XB -scheme Remember $T"
check 2 "time $XB -scheme Remember $T"
check 2 "env -i FOO=1 $XB -scheme Remember $T"
check 2 "bash -c '$XB -scheme Remember $T'"
check 0 "env $XB -scheme RememberE2E $T"

exit $fail
