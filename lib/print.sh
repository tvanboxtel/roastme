#
# stdio log helpers
# pretty-print stuff in color! yay!!!
#
# Vendored from plancraft/scripts/lib/print.sh so roastme is self-contained.

__ESC_SEQ="\033["
__FG_GRAY="${__ESC_SEQ}2m"
__FG_GREEN="${__ESC_SEQ}0;32m"
__FG_YELLOW="${__ESC_SEQ}1;33m"
__FG_RED="${__ESC_SEQ}0;31m"
__RESET_SEQ="${__ESC_SEQ}0m"

function __color_gray { echo -n "${__FG_GRAY}$@${__RESET_SEQ}"; }
function __color_green { echo -n "${__FG_GREEN}$@${__RESET_SEQ}"; }
function __color_yellow { echo -n "${__FG_YELLOW}$@${__RESET_SEQ}"; }
function __color_red { echo -n "${__FG_RED}$@${__RESET_SEQ}"; }

function printGray { echo -e $(__color_gray $@); }
function printGreen { echo -e $(__color_green $@); }
function printYellow { echo -e $(__color_yellow $@); }
function printRed { echo -e $(__color_red $@); }

function printLine { echo -en "$@"; }
function printError { echo -e "$@" >&2; }
function printWarning { printYellow "$@" >&2; }

function fail {
    printRed "❌ $@" >&2
    exit 1
}
