#!/usr/bin/env bash
# VR dictation: same logic as dictate-toggle.sh but types into the active field.
export DICTATION_OUTPUT=type
exec "$HOME/dictation/dictate-toggle.sh"
