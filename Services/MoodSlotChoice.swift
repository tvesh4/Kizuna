//
//  MoodSlotChoice.swift
//  Kizuna
//

import Foundation

/// Which of the two mood slots a tapped suggestion belongs to.
enum MoodSlot: Equatable {
    case primary
    case secondary
}

/// The two mood slots, plus whether each one was filled in automatically.
/// Automatic moods may be updated or cleared; a mood the person chose
/// themselves (from the menu or a tapped suggestion) is never touched.
struct MoodSlots: Equatable {
    var primary: Emotion?
    var secondary: Emotion?
    var primaryIsAutomatic = false
    var secondaryIsAutomatic = false
}

enum MoodSlotChoice {
    /// Where a tapped suggestion goes. `nil` means both slots are filled, so
    /// the caller asks which one to replace.
    static func freeSlot(primary: Emotion?, secondary: Emotion?) -> MoodSlot? {
        if primary == nil { return .primary }
        if secondary == nil { return .secondary }
        return nil
    }

    /// Auto Apply: the suggested moods fill the slots that are not holding a
    /// hand-picked mood, primary first.
    static func applying(_ suggestions: [Emotion], to current: MoodSlots) -> MoodSlots {
        let primaryLocked = current.primary != nil && !current.primaryIsAutomatic
        let secondaryLocked = current.secondary != nil && !current.secondaryIsAutomatic

        var pool = suggestions
        if primaryLocked, let primary = current.primary {
            pool.removeAll { $0 == primary }
        }
        if secondaryLocked, let secondary = current.secondary {
            pool.removeAll { $0 == secondary }
        }

        var next = current

        if !primaryLocked {
            next.primary = nil
            next.primaryIsAutomatic = false
            if !pool.isEmpty {
                next.primary = pool.removeFirst()
                next.primaryIsAutomatic = true
            }
        }

        if !secondaryLocked {
            next.secondary = nil
            next.secondaryIsAutomatic = false
            if !pool.isEmpty {
                next.secondary = pool.removeFirst()
                next.secondaryIsAutomatic = true
            }
        }

        // A secondary mood cannot exist without a primary one.
        if next.primary == nil {
            next.secondary = nil
            next.secondaryIsAutomatic = false
        }

        return next
    }
}
