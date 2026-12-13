import Foundation

/// "Any term must match" vs "all terms must match".
enum LogMatchMode: String, Codable, Hashable, CaseIterable {
    case any   // OR — line matches if it contains at least one term
    case all   // AND — line matches only if it contains every term
}

/// One matched line in the filter output.
struct LogMatch: Identifiable, Hashable {
    /// 1-indexed line number in the original log.
    let id: Int
    let line: String
    /// Ranges (within `line`) where any of the filter terms occurred.
    let matches: [Range<String.Index>]
}

struct LogFilterResult {
    let lines: [LogMatch]
    let totalLines: Int

    var matchCount: Int { lines.count }
}

enum LogFilter {

    /// Split filter input into terms. Splits on whitespace, drops empties.
    static func tokens(from input: String) -> [String] {
        input
            .split(whereSeparator: \.isWhitespace)
            .map(String.init)
            .filter { !$0.isEmpty }
    }

    /// Filter `log` keeping only lines that match the given terms.
    /// Empty filter → empty result (we don't dump the whole log back).
    static func filter(
        log: String,
        filterInput: String,
        mode: LogMatchMode,
        caseSensitive: Bool
    ) -> LogFilterResult {
        let allLines = log.components(separatedBy: "\n")
        let totalLines = allLines.count

        let terms = tokens(from: filterInput)
        guard !terms.isEmpty else {
            return LogFilterResult(lines: [], totalLines: totalLines)
        }

        let options: String.CompareOptions = caseSensitive ? [] : [.caseInsensitive]

        var result: [LogMatch] = []
        for (idx, line) in allLines.enumerated() {
            var perTerm: [[Range<String.Index>]] = []
            perTerm.reserveCapacity(terms.count)

            for term in terms {
                var hits: [Range<String.Index>] = []
                var searchStart = line.startIndex
                while searchStart < line.endIndex,
                      let r = line.range(of: term, options: options, range: searchStart..<line.endIndex) {
                    hits.append(r)
                    searchStart = r.upperBound
                }
                perTerm.append(hits)
            }

            let isMatch = mode == .all
                ? perTerm.allSatisfy { !$0.isEmpty }
                : perTerm.contains { !$0.isEmpty }
            guard isMatch else { continue }

            let allRanges = perTerm.flatMap { $0 }
                .sorted { $0.lowerBound < $1.lowerBound }

            result.append(LogMatch(id: idx + 1, line: line, matches: allRanges))
        }

        return LogFilterResult(lines: result, totalLines: totalLines)
    }
}
