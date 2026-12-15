pragma Singleton
pragma ComponentBehavior: Bound

import qs.modules.common
import qs.modules.common.models

/**
 * Emojis.
 */
FuzzyLineList {
    path: `${Directories.config}/hypr/hyprland/scripts/fuzzel-emoji.sh`
    lineBeforeData: "### DATA ###"
}
