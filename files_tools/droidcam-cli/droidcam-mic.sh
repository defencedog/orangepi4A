#!/usr/bin/env bash
# droidcam-mic.sh - expose the DroidCam phone microphone on PipeWire as "DroidCam"
#
# How the audio path works
# ------------------------
# `droidcam-cli -a` receives the phone microphone and writes it as 16 kHz mono
# S16 into the ALSA loopback playback device hw:<card>,0,0 (card index 2 on this
# host). The ALSA loopback pairs that playback substream with the capture
# substream hw:<card>,1,0.
#
# This script reads hw:<card>,1,0 with `arecord` and feeds it into a PipeWire
# null sink. A remap source mirrors that sink's monitor as a normal microphone
# whose description is "DroidCam", so any app or browser can select it.
#
# Run it as your normal desktop user (systemd --user, or a terminal). It is safe
# to start before droidcam-cli and to leave running: when no client is sending
# audio the source is simply silent.
set -u

CARD="${DROIDCAM_ALOOP_CARD:-2}"
CAPTURE="hw:${CARD},1,0"
DEVNODE="/dev/snd/pcmC${CARD}D1c"
SINK="${DROIDCAM_SINK:-droidcam_sink}"
SOURCE="${DROIDCAM_SOURCE:-droidcam_mic}"
RATE="${DROIDCAM_AUDIO_RATE:-16000}"
CHANNELS=1
CARD_NAME="${DROIDCAM_CARD_NAME:-alsa_card.platform-snd_aloop.0}"

log() { printf '%s droidcam-mic: %s\n' "$(date '+%F %T')" "$*" >&2; }

wait_for_pipewire() {
    local i
    for i in $(seq 1 60); do
        pactl info >/dev/null 2>&1 && return 0
        sleep 1
    done
    return 1
}

# Keep PipeWire/WirePlumber from claiming the snd-aloop card. If PipeWire owns
# hw:2,0,0, droidcam-cli cannot open it ("Device or resource busy") and audio
# drops out. The persistent fix is the WirePlumber rule in
#   ~/.config/wireplumber/wireplumber.conf.d/51-droidcam-aloop.conf
# this function is a runtime fallback for setups without that rule.
release_loopback_card() {
    local i
    for i in $(seq 1 15); do
        if pactl list short cards 2>/dev/null | awk '{print $2}' | grep -qx "$CARD_NAME"; then
            pactl set-card-profile "$CARD_NAME" off >/dev/null 2>&1 && return 0
        else
            return 0
        fi
        sleep 1
    done
    return 0
}

ensure_virtual_mic() {
    if ! pactl list short sinks 2>/dev/null | awk '{print $2}' | grep -qx "$SINK"; then
        pactl load-module module-null-sink sink_name="$SINK" \
            channels="$CHANNELS" rate="$RATE" \
            sink_properties=device.description=DroidCam_Sink >/dev/null 2>&1 || return 1
    fi
    if ! pactl list short sources 2>/dev/null | awk '{print $2}' | grep -qx "$SOURCE"; then
        pactl load-module module-remap-source master="$SINK.monitor" \
            source_name="$SOURCE" channels="$CHANNELS" \
            source_properties=device.description=DroidCam >/dev/null 2>&1 || return 1
    fi
    return 0
}

trap 'exit 0' INT TERM

wait_for_pipewire || { log "PipeWire/PulseAudio not reachable"; exit 1; }
release_loopback_card

while true; do
    if ! ensure_virtual_mic; then
        sleep 2
        release_loopback_card
        continue
    fi
    if [ ! -e "$DEVNODE" ]; then
        # snd-aloop not loaded yet; wait and retry.
        sleep 2
        continue
    fi
    log "bridging $CAPTURE -> $SINK (apps see source: $SOURCE)"
    arecord -D "$CAPTURE" -f S16_LE -r "$RATE" -c "$CHANNELS" -t raw -q 2>/dev/null \
        | ffmpeg -hide_banner -loglevel error -f s16le -ar "$RATE" -ac "$CHANNELS" -i - \
              -f pulse -device "$SINK" -acodec pcm_s16le - >/dev/null 2>&1
    rc=${PIPESTATUS[1]:-?}
    log "bridge ended (ffmpeg rc=$rc), restarting in 2s"
    sleep 2
done