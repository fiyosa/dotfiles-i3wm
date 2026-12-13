#!/usr/bin/env bash
# desktop-lib.sh — shared .desktop / icon-theme helpers for eww generators.
# Pure bash + coreutils + jq. No Python.

DOTFILES_CONFIG="${XDG_CONFIG_HOME:-$HOME/.config}/i3/config-dotfiles"
EWW_CONFIG_DIR="${XDG_CONFIG_HOME:-$HOME/.config}/eww"
EWW_CACHE_DIR="${XDG_CACHE_HOME:-$HOME/.cache}"

# ---------------------------------------------------------------- config ----

dotfiles_get() { # key [default]
    local key="$1" def="${2:-}" line val=""
    if [[ -r $DOTFILES_CONFIG ]]; then
        while IFS= read -r line || [[ -n $line ]]; do
            line="${line%$'\r'}"
            [[ $line == "$key="* ]] && val="${line#*=}"
        done < "$DOTFILES_CONFIG"
    fi
    val="${val%\"}"; val="${val#\"}"
    printf '%s' "${val:-$def}"
}

ini_get() { # file section key
    awk -v want_sec="[$2]" -v want_key="$3" '
        /^[[:space:]]*\[/ {
            sec = $0
            gsub(/^[[:space:]]+|[[:space:]]+$/, "", sec)
            next
        }
        sec == want_sec {
            line = $0
            sub(/[[:space:]]*#.*/, "", line)
            eq = index(line, "=")
            if (eq == 0) next
            k = substr(line, 1, eq - 1)
            v = substr(line, eq + 1)
            gsub(/^[[:space:]]+|[[:space:]]+$/, "", k)
            gsub(/^[[:space:]]+|[[:space:]]+$/, "", v)
            if (k == want_key) { print v; exit }
        }
    ' "$1" 2>/dev/null
}

# ------------------------------------------------------------------ icons ---

icon_base_dirs() {
    local d
    printf '%s\n' "$HOME/.local/share/icons" "$HOME/.icons"
    local -a xdg
    IFS=':' read -r -a xdg <<< "${XDG_DATA_DIRS:-/usr/local/share:/usr/share}"
    for d in "${xdg[@]}"; do
        [[ -n $d ]] && printf '%s/icons\n' "$d"
    done
    printf '%s\n' "/usr/share/pixmaps"
}

_theme_root() { # theme -> prints theme dir
    local theme="$1" base
    while IFS= read -r base; do
        if [[ -f "$base/$theme/index.theme" ]]; then
            printf '%s' "$base/$theme"
            return 0
        fi
    done < <(icon_base_dirs)
    return 1
}

_theme_apps_dirs() { # theme -> apps dirs, largest/scalable first
    local theme="$1" root raw scaled all sub key nums
    root="$(_theme_root "$theme")" || return 0
    raw="$(ini_get "$root/index.theme" "Icon Theme" "Directories")"
    scaled="$(ini_get "$root/index.theme" "Icon Theme" "ScaledDirectories")"
    all="$raw,$scaled"

    local -a subs=()
    IFS=',' read -r -a subs <<< "$all"
    for sub in "${subs[@]}"; do
        sub="${sub//[[:space:]]/}"
        [[ $sub =~ (^|/)apps(/|$) ]] || continue
        [[ -d "$root/$sub" ]] || continue
        if [[ ${sub,,} == *scalable* ]]; then
            key=9999
        else
            nums="$(printf '%s' "$sub" | grep -oE '[0-9]+' || true)"
            key="$(printf '%s\n' "$nums" | tail -n1)"
            key="${key:-0}"
        fi
        printf '%s\t%s\n' "$key" "$root/$sub"
    done | sort -t$'\t' -k1,1nr | cut -f2-
}

declare -a ICON_DIRS=()
declare -A ICON_INDEX=()

_add_theme_chain() { # theme seen_array_name
    local theme="$1"
    local -n _seen="$2"
    [[ -n ${_seen[$theme]+x} ]] && return 0
    _seen[$theme]=1

    local root d parents p
    root="$(_theme_root "$theme")" || return 0
    while IFS= read -r d; do
        [[ -n $d ]] && ICON_DIRS+=("$d")
    done < <(_theme_apps_dirs "$theme")

    parents="$(ini_get "$root/index.theme" "Icon Theme" "Inherits")"
    local -a plist=()
    IFS=',' read -r -a plist <<< "$parents"
    for p in "${plist[@]}"; do
        p="${p//[[:space:]]/}"
        [[ -n $p ]] && _add_theme_chain "$p" "$2"
    done
}

build_icon_index() { # theme
    local theme="${1:-hicolor}" d f base
    ICON_DIRS=()
    ICON_INDEX=()
    local -a seen=()
    _add_theme_chain "$theme" seen
    _add_theme_chain "hicolor" seen

    for d in "${ICON_DIRS[@]}"; do
        while IFS= read -r -d '' f; do
            base="${f##*/}"
            base="${base%.*}"
            [[ -n ${ICON_INDEX[$base]+x} ]] || ICON_INDEX[$base]="$f"
        done < <(find "$d" -maxdepth 1 \( -type f -o -type l \) \
            \( -iname '*.png' -o -iname '*.svg' -o -iname '*.xpm' \) -print0 2>/dev/null)
    done

    local pix="/usr/share/pixmaps"
    if [[ -d $pix ]]; then
        while IFS= read -r -d '' f; do
            base="${f##*/}"
            base="${base%.*}"
            [[ -n ${ICON_INDEX[$base]+x} ]] || ICON_INDEX[$base]="$f"
        done < <(find "$pix" -maxdepth 1 \( -type f -o -type l \) -print0 2>/dev/null)
    fi
}

resolve_icon() { # icon-name -> path, empty on failure
    local name="$1" cand cur
    if [[ $name == /* ]]; then
        [[ -e $name ]] && { printf '%s' "$name"; return 0; }
    fi
    [[ -z $name ]] && return 1

    local -a names=("$name")
    cur="$name"
    while [[ $cur == *.* ]]; do
        cur="${cur%.*}"
        names+=("$cur")
    done
    for cand in "${names[@]}"; do
        if [[ -n ${ICON_INDEX[$cand]+x} ]]; then
            printf '%s' "${ICON_INDEX[$cand]}"
            return 0
        fi
    done
    return 1
}

category_icon_name() { # category -> generic icon name
    case "$1" in
        Internet)    echo network-wireless ;;
        Multimedia)  echo applications-multimedia ;;
        Office)      echo applications-office ;;
        Graphics)    echo applications-graphics ;;
        Development) echo applications-development ;;
        Games)       echo applications-games ;;
        System)      echo applications-system ;;
        Settings)    echo preferences-system ;;
        Education)   echo applications-science ;;
        Utilities)   echo applications-utilities ;;
        *)           echo application-x-executable ;;
    esac
}

resolve_icon_with_category() { # icon category
    local icon="$1" cat="$2" out
    if out="$(resolve_icon "$icon")"; then
        printf '%s' "$out"
        return 0
    fi
    if out="$(resolve_icon "$(category_icon_name "$cat")")"; then
        printf '%s' "$out"
        return 0
    fi
    if out="$(resolve_icon "application-x-executable")"; then
        printf '%s' "$out"
        return 0
    fi
    printf '%s' "/usr/share/icons/Adwaita/scalable/mimetypes/application-x-executable.svg"
}

# ----------------------------------------------------------- categories -----

classify_category() { # Categories= string
    local cats=" ${1//;/ } "
    local -a keys
    keys=(Network WebBrowser Email InstantMessaging Chat)
    for k in "${keys[@]}"; do [[ $cats == *" $k "* ]] && { echo Internet; return; }; done
    keys=(AudioVideo Audio Video Music Player Recorder)
    for k in "${keys[@]}"; do [[ $cats == *" $k "* ]] && { echo Multimedia; return; }; done
    keys=(Office WordProcessor Spreadsheet Presentation Calendar ContactManagement)
    for k in "${keys[@]}"; do [[ $cats == *" $k "* ]] && { echo Office; return; }; done
    keys=(Graphics Photography Viewer 2DGraphics 3DGraphics)
    for k in "${keys[@]}"; do [[ $cats == *" $k "* ]] && { echo Graphics; return; }; done
    keys=(Development IDE Debugger RevisionControl WebDevelopment)
    for k in "${keys[@]}"; do [[ $cats == *" $k "* ]] && { echo Development; return; }; done
    keys=(Game Emulator ArcadeGame BoardGame CardGame)
    for k in "${keys[@]}"; do [[ $cats == *" $k "* ]] && { echo Games; return; }; done
    keys=(System TerminalEmulator FileManager Monitor PackageManager)
    for k in "${keys[@]}"; do [[ $cats == *" $k "* ]] && { echo System; return; }; done
    keys=(Settings Preferences DesktopSettings HardwareSettings)
    for k in "${keys[@]}"; do [[ $cats == *" $k "* ]] && { echo Settings; return; }; done
    keys=(Science Education Math Astronomy Chemistry)
    for k in "${keys[@]}"; do [[ $cats == *" $k "* ]] && { echo Education; return; }; done
    keys=(Utility Archiving Accessibility Clock Calculator)
    for k in "${keys[@]}"; do [[ $cats == *" $k "* ]] && { echo Utilities; return; }; done
    echo Other
}

# -------------------------------------------------------------- desktops ----

declare DE_NAME DE_EXEC DE_ICON DE_CATS DE_TYPE DE_NODISPLAY DE_HIDDEN

desktop_parse() { # desktop-file
    local file="$1" line key val in_sec=0
    DE_NAME=""; DE_EXEC=""; DE_ICON=""; DE_CATS=""
    DE_TYPE=""; DE_NODISPLAY="false"; DE_HIDDEN="false"
    while IFS= read -r line || [[ -n $line ]]; do
        line="${line%$'\r'}"
        if [[ $line == \[*\] ]]; then
            if [[ $line == "[Desktop Entry]" ]]; then in_sec=1; else in_sec=0; fi
            continue
        fi
        (( in_sec )) || continue
        [[ -z $line || $line == \#* || $line != *=* ]] && continue
        key="${line%%=*}"
        val="${line#*=}"
        key="${key#"${key%%[![:space:]]*}"}"
        key="${key%"${key##*[![:space:]]}"}"
        case "$key" in
            Name)        [[ -z $DE_NAME ]] && DE_NAME="$val" ;;
            Exec)        [[ -z $DE_EXEC ]] && DE_EXEC="$val" ;;
            Icon)        [[ -z $DE_ICON ]] && DE_ICON="$val" ;;
            Categories)  [[ -z $DE_CATS ]] && DE_CATS="$val" ;;
            Type)        [[ -z $DE_TYPE ]] && DE_TYPE="$val" ;;
            NoDisplay)   DE_NODISPLAY="$val" ;;
            Hidden)      DE_HIDDEN="$val" ;;
        esac
    done < "$file"
    DE_EXEC="$(printf '%s' "$DE_EXEC" | sed -E 's/[[:space:]]*%[a-zA-Z]//g')"
    DE_EXEC="${DE_EXEC#"${DE_EXEC%%[![:space:]]*}"}"
    DE_EXEC="${DE_EXEC%"${DE_EXEC##*[![:space:]]}"}"
    DE_NAME="${DE_NAME#"${DE_NAME%%[![:space:]]*}"}"
    DE_NAME="${DE_NAME%"${DE_NAME##*[![:space:]]}"}"
}

app_dirs() {
    printf '%s\n' \
        "$HOME/.local/share/applications" \
        "/usr/local/share/applications" \
        "/usr/share/applications" \
        "/var/lib/flatpak/exports/share/applications" \
        "$HOME/.local/share/flatpak/exports/share/applications"
}

desktop_is_application() {
    [[ ${DE_TYPE:-} == "Application" ]] || return 1
    [[ ${DE_NODISPLAY,,} == "true" ]] && return 1
    [[ ${DE_HIDDEN,,} == "true" ]] && return 1
    [[ -n ${DE_EXEC:-} ]] || return 1
    return 0
}

find_desktop_entry() { # desktop id -> path
    local id="$1" d p f
    while IFS= read -r d; do
        p="$d/$id.desktop"
        if [[ -f $p ]]; then
            desktop_parse "$p"
            desktop_is_application || continue
            printf '%s' "$p"
            return 0
        fi
    done < <(app_dirs)

    while IFS= read -r d; do
        [[ -d $d ]] || continue
        while IFS= read -r -d '' f; do
            desktop_parse "$f"
            desktop_is_application || continue
            if [[ ${DE_NAME,,} == "${id,,}" ]]; then
                printf '%s' "$f"
                return 0
            fi
        done < <(find "$d" -maxdepth 1 -name '*.desktop' -print0 2>/dev/null | sort -z)
    done < <(app_dirs)
    return 1
}
