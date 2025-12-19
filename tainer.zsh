#!/bin/zsh 
CONTAINER="${JAP_FOLDER}plugins/packages/tainer/container/"

# Ensure container directories exist
mkdir -p "${CONTAINER}" "${CONTAINER}logs"

tainer_help() {
    echo -e "${BOLD}Tainer - Manage your development containers with tmux${NC}"
    echo
    echo "Usage: tainer <command> [args]"
    echo
    echo "Commands:"
    echo -e "  ${CYAN}init${NC} -n <name> -d <directory>  Create a new container configuration (interactive)"
    echo -e "  ${CYAN}start <name>${NC}                   Start container session (creates tmux session)"
    echo -e "  ${CYAN}attach|t <name>${NC}                Attach to running container tmux session"
    echo -e "  ${CYAN}stop <name>${NC}                    Stop a running container (kill tmux session)"
    echo -e "  ${CYAN}logs <name>${NC}                    Show container logs"
    echo -e "  ${CYAN}list|ls${NC}                        List configured containers and status"
    echo -e "  ${CYAN}config <name>${NC}                  Edit container config file"
    echo -e "  ${CYAN}setup <name>${NC}                   Create/edit TAINER.sh in container directory"
    echo -e "  ${CYAN}-v|v${NC}                           Show version"
    echo -e "  ${CYAN}help|-h${NC}                        Show this help"
    echo
    echo "Examples:"
    echo "  tainer init"
    echo "  tainer start my-container"
    echo
    echo "Container config files are stored in: ${CONTAINER}"
}

tainer() {
    if ! command -v tmux >/dev/null 2>&1; then
          echo -e "${RED}tmux is not installed. Please install it:${NC}"
          echo "- For Debian/Ubuntu (apt): "
          echo "        sudo apt update && sudo apt install tmux"
          echo "- For macOS (Homebrew):"
          echo "        brew install tmux"
          return 1
    fi

    if ! command -v jq >/dev/null 2>&1; then
        echo -e "${RED}jq is required but not installed. Install it:${NC}"
        echo "- macOS (Homebrew): brew install jq"
        echo "- Debian/Ubuntu: sudo apt install jq"
        return 1
    fi

    if [[ "$1" == "v" || "$1" == "-v" ]]; then
        echo "Tainer version v0.1.0"
        echo -e "${YELLOW}JAP plugin${NC}"
        return 0
    fi

    if [[ "$1" == "help" || "$1" == "-h" ]]; then
        tainer_help
        return 0
    fi

    if [[ "$1" == "init" ]]; then
         if [[ $(var "n" "$@") != 0 || $(var "d" "$@") != 0 ]];then
                nameTainer=$(var "n" "$@")
                directory=$(var "d" "$@")
            else
                echo -e "${RED}Missing required parameters: -n (name) and -d (directory)${NC}"
                return 1
         fi

         if [[ "$directory" == "." ]]; then
            directory=$(pwd)
         fi

        if [[ -e $CONTAINER$nameTainer".json" ]];then
            echo -e "${RED}Container $nameTainer already exists.${NC}"
            return 1
        fi

        if [ ! -d "$directory" ]; then
            echo -e "${RED}Directory not found: $directory${NC}"
            return 1
        fi

        if [[ ! -e "${directory}/TAINER.sh" ]]; then
            t "${directory}/TAINER.sh"
            TAINER_SH="#!/bin/bash
# Tainer script
#
# directory: $directory
# start the container with:
#       tainer start $nameTainer
"
            echo "$TAINER_SH" > "${directory}/TAINER.sh"
        fi
        echo "create container:"
        echo -e "- ${CYAN}Name${NC}: $nameTainer"
        echo -e "- ${CYAN}directory${NC}: $directory"
CONTAINER_JSON='
{
  "name": "'$nameTainer'",
  "directory": "'$directory'"
}'
        echo "$CONTAINER_JSON" > "${CONTAINER}${nameTainer}.json"
        return 0
   fi

    if [[ "$1" == "start" ]]; then
        tainer_helper "$2"
        if [[ $? -ne 0 ]]; then
            return 1
        fi

    tmuxname="ta_$nameTainer"
    echo -e "Starting container: ${CYAN}$nameTainer${NC}..."
    if tmux has-session -t "$tmuxname" 2>/dev/null; then
        echo -e "${YELLOW}Tainer Session '$nameTainer' already exists.${NC}"
        read "answer?Rebuild it? This will kill the existing session. (Y/n): "
        echo ""
        if [[ "$answer" =~ ^[Yy]$ ]]; then
            echo -e "${LIGHT_RED}Killing old session...${NC}"
            tmux kill-session -t "$tmuxname"
            echo -e "${LIGHT_GREEN}Starting new session...${NC}"
            if [[ -e "$workdir/TAINER.sh" ]]; then
                run_tainer
            else
                tmux new-session -d -s "$tmuxname" -c "$workdir"
            fi
        else
            echo "Cancelled. Existing session kept."
            return 1
        fi
    else
        if [[ -e "$workdir/TAINER.sh" ]]; then
            run_tainer
        else
            tmux new-session -d -s "$tmuxname" -c "$workdir"
        fi
    fi

    return 0
   fi

   if [[ "$1" == "attach" || "$1" == "t" ]]; then
        tainer_helper "$2"
        if [[ $? -ne 0 ]]; then
            return 1
        fi

        tmuxname="ta_$nameTainer"
        if tmux has-session -t "$tmuxname" 2>/dev/null; then
            echo -e "Attaching to container: ${CYAN}$nameTainer${NC}..."
            tmux attach-session -t "$tmuxname" 
            return 0
        else
            echo -e "${RED}No active session found for container '$nameTainer'. Please start it first.${NC}"
            return 1
        fi
   fi

    if [[ "$1" == "stop" ]]; then
        tainer_helper "$2"
        if [[ $? -ne 0 ]]; then
            return 1
        fi

        tmuxname="ta_$nameTainer"
        if tmux has-session -t "$tmuxname" 2>/dev/null; then
            echo -e "Stopping container: ${CYAN}$nameTainer${NC}..."
            tmux kill-session -t "$tmuxname"
            return 0
        else
            echo -e "${RED}No active session found for container '$nameTainer'.${NC}"
            return 1
        fi
    fi

    if [[ "$1" == "logs" ]]; then
        tainer_helper "$2"
        if [[ $? -ne 0 ]]; then
            return 1
        fi

        if [[ -e "$CONTAINER/logs/${nameTainer}.log" ]]; then
            echo -e "Showing logs for container: ${CYAN}$nameTainer${NC}..."
            cat "$CONTAINER/logs/${nameTainer}.log"
            return 0
        else
            echo -e "${RED}No log file found for container '$nameTainer'.${NC}"
            return 1
        fi
    fi

    if [[ "$1" == "list" || "$1" == "ls" ]]; then
        container_list
        return 0
    fi

    if [[ "$1" == "config" ]]; then
        tainer_helper "$2"
        if [[ $? -ne 0 ]]; then
            return 1
        fi

        if [[ -e "${CONTAINER}${nameTainer}.json" ]]; then
            edit "${CONTAINER}${nameTainer}.json"
            return 0
        else
            echo -e "${RED}Container $nameTainer does not exist.${NC}"
            return 1
        fi
    fi

    if [[ "$1" == "setup" ]]; then
        tainer_helper "$2"
        if [[ $? -ne 0 ]]; then
            return 1
        fi

        if [[ -e "$workdir/TAINER.sh" ]]; then
            edit "$workdir/TAINER.sh"
            return 0
        else        
            if [[ "$createScript" =~ ^[Yy]$ ]]; then
                t "${workdir}/TAINER.sh"
TAINER_SH="#!/bin/bash
# Tainer script 
# 
# directory: $workdir
# start the container with:
#       tainer start $nameTainer"
            echo "$TAINER_SH" > "${workdir}/TAINER.sh"
            echo -e "${LIGHT_GREEN}Created ${workdir}/TAINER.sh${NC}"
            edit "$workdir/TAINER.sh"
            return 0
        fi
        fi
    fi

    # this is a fallback to end of function
    tainer_help
}

run_tainer() {
    echo -e "running ${BOLD}TAINER.sh${NC}"
    tmux new-session -d -s "$tmuxname" -c "$workdir" "bash ./TAINER.sh > $CONTAINER/logs/${nameTainer}.log 2>&1"
}

tainer_helper() {
    nameTainer="$1"
    workdir=""
    if [[ -z "$nameTainer" ]]; then
        thisdir=$(pwd)
        for file in "${CONTAINER}"*.json; do
            dirInFile="$(jq -r '.directory' "$file")"
            if [[ "$dirInFile" == "$thisdir" ]]; then
                nameTainer="$(jq -r '.name' "$file")"
                workdir="$(jq -r '.directory' "$file")"
                break
            fi
        done
    else
        if [[ -e "${CONTAINER}${nameTainer}.json" ]]; then
            workdir="$(jq -r '.directory' "${CONTAINER}${nameTainer}.json")"
            else
                echo -e "${RED}Container $nameTainer does not exist.${NC}"
                return 1
        fi  
    fi

    if [[ ! -d "$workdir" ]]; then
        echo -e "${RED}Directory not found: $workdir${NC}"
        return 1
    fi
    return 0
}

container_list() {
    printf "%-25s | %-10s | %-40s\n" "Name" "Status" "Directory"
    printf "%-25s-+-%-10s-+-%-40s\n" \
        "$(printf '─%.0s' {1..25})" \
        "$(printf '─%.0s' {1..10})" \
        "$(printf '─%.0s' {1..40})"

    for file in "${CONTAINER}"*.json; do
        nameTainer="$(jq -r '.name' "$file")"
        directory="$(jq -r '.directory' "$file")"

        if tmux has-session -t "ta_$nameTainer" 2>/dev/null; then
            status_text="running"
            color=$GREEN
        else
            status_text="stopped"
            color=$RED
        fi

        printf "%-25s | %b%-10s%b | %-40s\n" \
            "$nameTainer" "$color" "$status_text" "$NC" "$directory"

        printf "%-25s-+-%-10s-+-%-40s\n" \
            "$(printf '─%.0s' {1..25})" \
            "$(printf '─%.0s' {1..10})" \
            "$(printf '─%.0s' {1..40})"
    done
}