#!/usr/bin/env bash
# usage: ios-compare.sh <swiftlint> <swift-format> <outdir>; run from repo root
set -u
SL="$1"; SF="$2"; OUT="$3"; mkdir -p "$OUT"
IOS=apps/ios
"$SL" version > "$OUT/version.txt" 2>&1
# enabled rules with the repo config
(cd $IOS && "$SL" rules --config .swiftlint.yml --enabled 2>&1) | sed 's/ *| */|/g' > "$OUT/rules-enabled.txt"
"$SL" rules --config $IOS/.swiftlint.yml 2>&1 | sed 's/ *| */|/g' > "$OUT/rules-all.txt"
# today's code with the repo config
"$SL" lint --strict --quiet --no-cache --config $IOS/.swiftlint.yml $IOS/Pi $IOS/PiUITests > "$OUT/lint.txt" 2>&1; echo "lint_exit=$?" >> "$OUT/exits.txt"
# every rule on, json, paths made relative
"$SL" lint --no-cache --enable-all-rules --reporter json --config $IOS/.swiftlint.yml $IOS/Pi $IOS/PiUITests 2> "$OUT/all-stderr.txt" \
 | python3 -c 'import json,sys,os; d=json.load(sys.stdin); r=sorted((os.path.relpath(v["file"]).replace(os.sep,"/"),v["line"],v.get("character"),v["rule_id"],v["severity"]) for v in d); [print(*x,sep="|") for x in r]' > "$OUT/all-violations.txt"
echo "all_exit=${PIPESTATUS[0]}" >> "$OUT/exits.txt"
# bad swift fixture
T=$(mktemp -d); mkdir -p $T/Pi $T/PiUITests; cp $IOS/.swiftlint.yml $IOS/.swift-format $T/
printf 'struct   Bad{let value:Int=1}\n' > $T/Pi/Bad.swift; printf 'struct Good {}\n' > $T/PiUITests/Good.swift
"$SL" lint --strict --quiet --no-cache --config $T/.swiftlint.yml $T/Pi $T/PiUITests 2>&1 | sed "s#$T/##" > "$OUT/bad-swiftlint.txt"; echo "bad_swiftlint_exit=${PIPESTATUS[0]}" >> "$OUT/exits.txt"
"$SF" --version > "$OUT/sf-version.txt" 2>&1
"$SF" lint --strict --recursive --configuration $IOS/.swift-format $IOS/Pi $IOS/PiUITests > "$OUT/sf-lint.txt" 2>&1; echo "sf_lint_exit=$?" >> "$OUT/exits.txt"
"$SF" lint --strict --recursive --configuration $T/.swift-format $T/Pi $T/PiUITests 2>&1 | sed "s#$T/##; s#/private##" > "$OUT/bad-sf.txt"; echo "bad_sf_exit=${PIPESTATUS[0]}" >> "$OUT/exits.txt"
# format a real file both ways and hash (same formatter output?)
for f in $(find $IOS/Pi $IOS/PiUITests -name "*.swift" | LC_ALL=C sort); do "$SF" format --configuration $IOS/.swift-format "$f"; done | python3 -c "import hashlib,sys;print(hashlib.sha256(sys.stdin.buffer.read()).hexdigest())" > "$OUT/sf-format-hash.txt"
wc -l "$OUT"/*.txt
