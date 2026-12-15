pragma Singleton
pragma ComponentBehavior: Bound

import qs.modules.common
import qs.modules.common.models

/**
 * Text symbols: math, Greek, currency, punctuation, arrows, etc.
 * Each line is the symbol, its LaTeX-like name, then keywords.
 */
FuzzyLineList {
    id: root
    path: `${Directories.assetsPath}/symbols.txt`

    // Case-sensitive whole-word or phrase matches go first, the earliest in the line leading.
    // "pi" gives π, "Pi" gives Π, and neither gives ε (epsilon)
    function query(search: string): var {
        const rank = entry => {
            const index = ` ${entry} `.indexOf(` ${search} `);
            return index === -1 ? Number.MAX_VALUE : index;
        };
        return root.fuzzyQuery(search)
            .map((entry, i) => ({ entry: entry, rank: rank(entry), order: i }))
            .sort((a, b) => a.rank - b.rank || a.order - b.order) // Array.sort isn't stable in QML
            .map(item => item.entry);
    }
}
