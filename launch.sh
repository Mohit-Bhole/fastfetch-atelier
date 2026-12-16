
#!/usr/bin/env bash

IMG_DIR="$HOME/.config/fastfetch/images"
STATE_DIR="${XDG_STATE_HOME:-$HOME/.local/state}/fastfetch"
STATE_FILE="$STATE_DIR/image_index"
CONFIG="$HOME/.config/fastfetch/startup.jsonc"

mkdir -p "$STATE_DIR"

# Collect images in alphabetical order
mapfile -d '' images < <(
    find "$IMG_DIR" -maxdepth 1 -type f \
        \( -iname '*.png' -o \
           -iname '*.jpg' -o \
           -iname '*.jpeg' -o \
           -iname '*.webp' -o \
           -iname '*.gif' \) \
        -print0 | sort -z
)

# Check for images
if ((${#images[@]} == 0)); then
    echo "Error: No images found in $IMG_DIR"
    exit 1
fi

# Read previous index
index=0
if [[ -f "$STATE_FILE" ]]; then
    read -r index < "$STATE_FILE"
fi

# Validate index
if ! [[ "$index" =~ ^[0-9]+$ ]] || ((index >= ${#images[@]})); then
    index=0
fi

# Select current image
random_img="${images[$index]}"

# Calculate next index (loop back to zero)
next_index=$(((index + 1) % ${#images[@]}))

# Save next index
printf '%s\n' "$next_index" > "$STATE_FILE"

# Launch Fastfetch
fastfetch \
    --config "$CONFIG" \
    --logo-type kitty \
    --logo "$random_img" \
    --logo-height 17 \
    --logo-width 32 \
    --logo-preserve-aspect-ratio \
    --logo-padding-left 1 \
    --logo-padding-right 2 \
    --key-padding-left 5

