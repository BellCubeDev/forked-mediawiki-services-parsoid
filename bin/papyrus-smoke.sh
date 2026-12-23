#!/usr/bin/env bash
# Verify standalone CLI parsing and diagnostics without contacting a wiki.
set -euo pipefail
cd "$(dirname "$0")/.."
php --version

for mode in default deprecated-setting; do
    if [[ "$mode" == default ]]; then
        html=$(printf '%s\n' "Hello '''Papyrus'''" | php bin/parse.php --mock --wt2html)
    else
        # Model PHP 8.5: argv exists even though the deprecated ini setting is off.
        html=$(printf '%s\n' "Hello '''Papyrus'''" | php -r 'ini_set("register_argc_argv", "0"); require "bin/parse.php";' -- --mock --wt2html)
    fi
    if ! grep -Eq 'Hello <b[^>]*>Papyrus</b>' <<< "$html"; then
        echo "Parsoid did not produce the expected HTML ($mode): $html" >&2
        exit 1
    fi
done

if diagnostic=$(php bin/parse.php --papyrus-invalid-option 2>&1); then
    echo 'Parsoid unexpectedly accepted an invalid CLI option.' >&2
    exit 1
fi
if [[ "$diagnostic" != *'Unexpected option papyrus-invalid-option!'* || "$diagnostic" == *'Fatal error'* ]]; then
    echo "Parsoid did not produce the expected CLI diagnostic: $diagnostic" >&2
    exit 1
fi

status=0
diagnostic=$(php -r '
require "vendor/autoload.php";
require "tools/OptsProcessor.php";
$probe = new class extends \Wikimedia\Parsoid\Tools\OptsProcessor {
    public function fail(): never { $this->fatalError("Papyrus diagnostic probe", 23); }
};
$probe->fail();
' 2>&1) || status=$?
if [[ "$status" != 23 || "$diagnostic" != *'Papyrus diagnostic probe'* || "$diagnostic" == *'Fatal error'* ]]; then
    echo "Parsoid fatalError handler failed (exit $status): $diagnostic" >&2
    exit 1
fi

echo 'Parsoid offline parsing, deprecated setting, and CLI diagnostics passed.'
