echo "Replace Evince with Papers as the document viewer"

collie-pkg-add papers

# Sushi used Evince's libraries before it moved to Papers. Leave Evince in place
# while anything installed still needs it.
if collie-pkg-present evince && pacman -Rns --print evince &>/dev/null; then
  collie-pkg-drop evince
fi
