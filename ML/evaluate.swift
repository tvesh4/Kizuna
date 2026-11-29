import Foundation
import NaturalLanguage

let args = CommandLine.arguments
let modelURL = URL(fileURLWithPath: args[1])
let csvPath = args[2]

let model = try NLModel(contentsOf: modelURL)

func parse(_ text: String) -> [(String, String)] {
    var rows: [[String]] = []
    var row: [String] = []
    var field = ""
    var quoted = false
    var chars = Array(text)
    var i = 0
    while i < chars.count {
        let c = chars[i]
        if quoted {
            if c == "\"" {
                if i + 1 < chars.count, chars[i + 1] == "\"" { field.append("\""); i += 1 }
                else { quoted = false }
            } else { field.append(c) }
        } else if c == "\"" { quoted = true }
        else if c == "," { row.append(field); field = "" }
        else if c == "\n" { row.append(field); rows.append(row); row = []; field = "" }
        else { field.append(c) }
        i += 1
    }
    if !field.isEmpty || !row.isEmpty { row.append(field); rows.append(row) }
    return rows.dropFirst().filter { $0.count >= 2 }.map { ($0[0], $0[1]) }
}

let rows = parse(try String(contentsOfFile: csvPath, encoding: .utf8))
let labels = ["Excited", "Love", "Calm", "Sad", "Angry", "Anxious"]
var matrix: [String: [String: Int]] = [:]
var top1 = 0, top2 = 0

if args.count > 3 {
    var out = "truth,Excited,Love,Calm,Sad,Angry,Anxious\n"
    for (text, truth) in rows {
        let h = model.predictedLabelHypotheses(for: text, maximumCount: 6)
        out += truth + "," + labels.map { String(h[$0] ?? 0) }.joined(separator: ",") + "\n"
    }
    try out.write(toFile: args[3], atomically: true, encoding: .utf8)
    exit(0)
}

for (text, truth) in rows {
    let hyp = model.predictedLabelHypotheses(for: text, maximumCount: 2)
    let ranked = hyp.sorted { $0.value > $1.value }.map { $0.key }
    guard let first = ranked.first else { continue }
    matrix[truth, default: [:]][first, default: 0] += 1
    if first == truth { top1 += 1 }
    if ranked.contains(truth) { top2 += 1 }
}

print("rows \(rows.count)  top1 \(Double(top1) / Double(rows.count))  top2 \(Double(top2) / Double(rows.count))")
print("truth \\ predicted".padding(toLength: 20, withPad: " ", startingAt: 0) + labels.map { $0.padding(toLength: 9, withPad: " ", startingAt: 0) }.joined())
for t in labels {
    print(t.padding(toLength: 20, withPad: " ", startingAt: 0) + labels.map { String(matrix[t]?[$0] ?? 0).padding(toLength: 9, withPad: " ", startingAt: 0) }.joined())
}
