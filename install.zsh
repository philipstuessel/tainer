source ~/.zshrc
name="tainer"
folder="${JAP_FOLDER}plugins/packages/${name}/"
CONTAINER="${JAP_FOLDER}plugins/packages/tainer/container/"
fetch2 $folder "https://raw.githubusercontent.com/philipstuessel/$name/main/$name.zsh"
mkdir -p "$CONTAINER"
echo "-- Tainer is installed --"
if ! command -v tmux >/dev/null 2>&1; then
      echo -e "${RED}tmux is not installed. Please install it:${NC}"
      echo "- For Debian/Ubuntu (apt): "
      echo "        sudo apt update && sudo apt install tmux"
      echo "- For macOS (Homebrew):"
      echo "        brew install tmux"
      return 1
fi