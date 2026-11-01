import AgenticCore
import SwiftUI

/// Own pixel figures in the blocky style of terminal mascots (no brand artwork).
/// Each figure is a 12 × 10 template whose eyes, legs and extras change per stage.
struct PixelFigure {
    static let width = 12
    static let height = 10

    let template: [String]
    /// Columns of the left and right eye; eyes span rows `eyeRow` and `eyeRow + 1`.
    let eyeColumns: (left: Int, right: Int)
    let eyeRow: Int
    let eyePixel: Character
    let legColumns: [Int]
    /// Pixels drawn above the head when angry (steam or sparks).
    let angerPixels: [(x: Int, y: Int)]
    let palette: [Character: Color]
    let angryPalette: [Character: Color]

    /// Claude-like: a terracotta block creature with side arms and four legs.
    static let claude = PixelFigure(
        template: [
            "............",
            "..oooooooo..",
            "..oooooooo..",
            "..oooooooo..",
            "..oooooooo..",
            "oooooooooooo",
            "..oooooooo..",
            "..oooooooo..",
            "..o.o..o.o..",
            "..o.o..o.o..",
        ],
        eyeColumns: (4, 7), eyeRow: 3, eyePixel: "e",
        legColumns: [2, 4, 7, 9],
        angerPixels: [(3, 0), (8, 0)],
        palette: [
            "o": Color(red: 0.89, green: 0.52, blue: 0.38),
            "e": Color(red: 0.10, green: 0.07, blue: 0.06),
            "r": .white.opacity(0.75),
        ],
        angryPalette: [
            "o": Color(red: 0.93, green: 0.36, blue: 0.27),
            "e": Color(red: 0.10, green: 0.04, blue: 0.03),
            "r": .white.opacity(0.75),
        ]
    )

    /// Codex-like: a small screen bot with an antenna and glowing eyes.
    static let codex = PixelFigure(
        template: [
            "......d.....",
            "......d.....",
            ".oooooooooo.",
            ".osssssssso.",
            ".osssssssso.",
            ".osssssssso.",
            ".oooooooooo.",
            "..oooooooo..",
            "...o....o...",
            "...o....o...",
        ],
        eyeColumns: (4, 7), eyeRow: 3, eyePixel: "g",
        legColumns: [3, 8],
        angerPixels: [(5, 0), (7, 0)],
        palette: [
            "o": Color(red: 0.82, green: 0.84, blue: 0.88),
            "s": Color(red: 0.13, green: 0.18, blue: 0.29),
            "g": Color(red: 0.36, green: 0.87, blue: 0.53),
            "d": Color(red: 0.60, green: 0.64, blue: 0.70),
            "r": Color(red: 1.00, green: 0.80, blue: 0.20),
        ],
        angryPalette: [
            "o": Color(red: 0.82, green: 0.84, blue: 0.88),
            "s": Color(red: 0.29, green: 0.10, blue: 0.10),
            "g": Color(red: 1.00, green: 0.27, blue: 0.23),
            "d": Color(red: 0.60, green: 0.64, blue: 0.70),
            "r": Color(red: 1.00, green: 0.80, blue: 0.20),
        ]
    )

    static func forAgent(_ agent: String) -> PixelFigure? {
        switch agent {
        case "claude": .claude
        case "codex": .codex
        default: nil
        }
    }

    /// The pixel rows for one animation step of `stage`.
    func frame(stage: EscalationStage, step: Int) -> [[Character]] {
        var pixels = template.map(Array.init)
        let (left, right) = eyeColumns
        let eye = eyePixel
        func set(_ x: Int, _ y: Int, _ value: Character) {
            guard pixels.indices.contains(y), pixels[y].indices.contains(x) else { return }
            pixels[y][x] = value
        }
        func liftLegs(_ columns: [Int]) {
            columns.forEach { set($0, Self.height - 1, ".") }
        }

        switch stage {
        case .happy:
            // Tall eyes; legs tucked in while crouching before a jump.
            [left, right].forEach { set($0, eyeRow, eye); set($0, eyeRow + 1, eye) }
            if step % 4 == 1 { liftLegs(legColumns) }
        case .impatient:
            // Flat, half-closed eyes; one foot taps.
            [left - 1, left, right, right + 1].forEach { set($0, eyeRow + 1, eye) }
            if step % 2 == 1, let foot = legColumns.last { liftLegs([foot]) }
        case .angry:
            // Eyes slanted towards the middle, steam, stomping on alternate feet.
            set(left - 1, eyeRow, eye); set(left, eyeRow + 1, eye)
            set(right + 1, eyeRow, eye); set(right, eyeRow + 1, eye)
            if step % 2 == 0 { angerPixels.forEach { set($0.x, $0.y, "r") } }
            let half = legColumns.count / 2
            liftLegs(step % 2 == 0 ? Array(legColumns.prefix(half)) : Array(legColumns.suffix(half)))
        case .leaving:
            // Looks to the side and walks.
            [left + 1, right + 1].forEach { set($0, eyeRow, eye); set($0, eyeRow + 1, eye) }
            liftLegs(legColumns.enumerated().filter { $0.offset % 2 == step % 2 }.map(\.element))
        }
        return pixels
    }

    func colors(for stage: EscalationStage) -> [Character: Color] {
        stage >= .angry ? angryPalette : palette
    }
}
