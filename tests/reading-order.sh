#!/bin/sh
# Usage: reading-order.sh PDF MARKERS
# Fails unless every line of MARKERS appears, in order, as a line of the
# PDF's text extracted in content order (-raw). Whitespace is ignored, as raw
# extraction drops some word gaps. Catches layouts whose text Typst emits out
# of logical order.
set -eu

pdftotext -raw "$1" - | awk -v markers="$2" '
  function squash(s) { gsub(/[ \t\r\f\v]/, "", s); return s }
  BEGIN {
    i = n = 0
    while ((getline line < markers) > 0) {
      if (squash(line) != "") { shown[n] = line; expected[n++] = squash(line) }
    }
  }
  i < n && squash($0) == expected[i] { i++ }
  END {
    if (i < n) {
      printf "reading order broken: expected \"%s\" after \"%s\"\n",
        shown[i], (i > 0 ? shown[i - 1] : "start of document") > "/dev/stderr"
      exit 1
    }
  }
'
