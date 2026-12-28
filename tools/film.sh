# Shared by film_walk.sh and film_flythrough.sh: film WIDTHxHEIGHT FPS OUTPUT.mp4 [Godot options] -- [game options]
# Set GODOT if it is not in /Applications or on the path.
if [ -z "$GODOT" ]; then GODOT=/Applications/Godot.app/Contents/MacOS/Godot; [ -x "$GODOT" ] || GODOT=godot; fi

film() {
	local size=$1 fps=$2 out=$3 raw log skip awake=
	shift 3
	out=${out%.*}.mp4
	raw=${out%.*}.avi
	# Godot films at the project's own window size and ignores --resolution, so override that for the moment
	if [ -e override.cfg ]; then echo "override.cfg already exists; move it away first"; exit 1; fi
	log=$(mktemp)
	trap 'rm -f override.cfg "$log"' EXIT
	printf '[display]\n\nwindow/size/viewport_width=%s\nwindow/size/viewport_height=%s\nwindow/size/window_width_override=0\nwindow/size/window_height_override=0\n\n[editor]\n\nmovie_writer/video_quality=0.95\n' "${size%x*}" "${size#*x}" > override.cfg
	# A Mac that goes to sleep stops filming
	if command -v caffeinate > /dev/null; then awake="caffeinate -di"; fi
	$awake "$GODOT" --path . --fixed-fps "$fps" --write-movie "$raw" "$@" 2>&1 | tee "$log"
	if [ "${PIPESTATUS[0]}" -ne 0 ] || [ ! -s "$raw" ]; then echo "Filming failed; see above"; exit 1; fi
	if ! command -v ffmpeg > /dev/null; then
		echo "Saved $raw. It is large and QuickTime can't open it: run 'brew install ffmpeg' and film again to get an MP4."
		return
	fi
	# Leave out the pictures from before the walk began
	skip=$(sed -n 's/^WALK BEGINS AT PICTURE \([0-9]*\).*/\1/p' "$log" | tail -1)
	skip=$(awk -v n="${skip:-0}" -v f="$fps" 'BEGIN { printf "%.4f", n / f }')
	ffmpeg -hide_banner -loglevel error -stats -y -ss "$skip" -i "$raw" \
		-vf scale=in_range=full:out_range=tv:in_color_matrix=bt601:out_color_matrix=bt709,format=yuv420p \
		-c:v libx264 -preset slow -crf 16 -color_range tv -colorspace bt709 -color_primaries bt709 -color_trc bt709 \
		-c:a aac -b:a 256k -movflags +faststart "$out"
	rm -f "$raw"
	echo "Saved $out"
}
