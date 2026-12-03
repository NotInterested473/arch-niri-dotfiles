# ~/.bashrc
#

# If not running interactively, don't do anything
[[ $- != *i* ]] && return

alias ls='ls --color=auto'
alias grep='grep --color=auto'
PS1='[\u@\h \W]\$ '
fastfetch

PS1='\[\e[38;5;214m\]\u\[\e[0m\]@\[\e[1;34m\]\h\[\e[0m\]:\[\e[1;33m\]\w\[\e[0m\] \[\e[1;37m\]\$\[\e[0m\] '


update() {
    echo "========== SYSTEM UPDATE =========="

    echo "Updating Arch Linux and AUR packages..."
    yay -Syu || return 1

    if command -v flatpak >/dev/null 2>&1; then
        echo "Updating Flatpak applications..."
        flatpak update || echo "Warning: Flatpak update encountered an error."

        echo "Removing unused Flatpak runtimes..."
        flatpak uninstall --unused || echo "Warning: Flatpak cleanup encountered an error."
    fi

    echo "Cleaning Pacman package cache..."
    if command -v paccache >/dev/null 2>&1; then
        sudo paccache -r -k2 || return 1
        sudo paccache -ruk0 || return 1
    else
        echo "paccache not found. Install pacman-contrib."
    fi

    echo "Checking for orphaned packages..."
    mapfile -t orphans < <(pacman -Qtdq 2>/dev/null || true)

    if ((${#orphans[@]})); then
        printf '  %s\n' "${orphans[@]}"
        read -r -p "Remove these orphaned packages? [y/N] " answer

        if [[ "$answer" =~ ^[Yy]$ ]]; then
            sudo pacman -Rns -- "${orphans[@]}" || return 1
        fi
    else
        echo "No orphaned packages found."
    fi

    echo "Cleaning temporary system files..."
    sudo systemd-tmpfiles --clean || return 1

    echo "Cleaning system journal (keeping 14 days)..."
    sudo journalctl --vacuum-time=14d || return 1

    echo "Cleaning user cache..."
    if [[ -d "$HOME/.cache" ]]; then
        read -r -p "Delete ALL contents of ~/.cache? Close applications first. [y/N] " answer

        if [[ "$answer" =~ ^[Yy]$ ]]; then
            find "$HOME/.cache" -mindepth 1 -delete
            echo "User cache cleaned."
        else
            echo "User cache skipped."
        fi
    fi

    echo "========== MAINTENANCE COMPLETE =========="
    echo "A reboot may be needed after certain system updates."
}

# Clear terminal and display system information
clear() {
    command clear
    fastfetch
}

# Change SDDM wallpaper using filename only
wallpaper() {
    local folder="$HOME/OneDrive/Pictures/Saved Pictures/Wallpaper"
    local config="/usr/share/sddm/themes/silent/configs/default.conf"
    local filename="$1"

    if [[ -z "$filename" ]]; then
        echo "Usage: wallpaper \"name.jpg\""
        return 1
    fi

    if [[ ! -f "$folder/$filename" ]]; then
        echo "Wallpaper not found: $folder/$filename"
        return 1
    fi

    case "${filename,,}" in
        *.jpg|*.jpeg|*.png) ;;
        *)
            echo "Only JPG, JPEG and PNG files are supported."
            return 1
            ;;
    esac

    sudo install -m 644 "$folder/$filename" \
        "/usr/share/sddm/themes/silent/backgrounds/$filename" || return 1

    sudo sed -i "s|^background = .*|background = \"$filename\"|" "$config" || return 1

    echo "SDDM wallpaper changed to $filename"
}
eval "$(starship init bash)"
