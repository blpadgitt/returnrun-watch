import Foundation

enum SegmentKind: String, Codable, CaseIterable, Identifiable {
    case breath
    case mobility
    case walk
    case run
    case jog
    case cooldown
    case recovery

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .breath: return "Breath"
        case .mobility: return "Mobility"
        case .walk: return "Walk"
        case .run: return "Run"
        case .jog: return "Easy Jog"
        case .cooldown: return "Cooldown"
        case .recovery: return "Recover"
        }
    }
}

struct WorkoutSegment: Identifiable, Codable, Equatable {
    let id: UUID
    let title: String
    let instruction: String
    let kind: SegmentKind
    let duration: TimeInterval

    init(
        id: UUID = UUID(),
        title: String,
        instruction: String,
        kind: SegmentKind,
        duration: TimeInterval
    ) {
        self.id = id
        self.title = title
        self.instruction = instruction
        self.kind = kind
        self.duration = duration
    }
}

struct WorkoutPlan: Identifiable, Codable, Equatable {
    let id: String
    let name: String
    let subtitle: String
    let week: Int
    let workoutNumber: Int
    let goal: String
    let segments: [WorkoutSegment]

    var totalDuration: TimeInterval {
        segments.reduce(0) { $0 + $1.duration }
    }

    var planLabel: String {
        "Week \(week) Run \(workoutNumber)"
    }

    static let fiveKTrainingPlan: [WorkoutPlan] = [
        WorkoutPlan(
            id: "w1-r1",
            name: "Fresh Start",
            subtitle: "10 x 1:00 jog / 1:00 walk",
            week: 1,
            workoutNumber: 1,
            goal: "Rebuild rhythm and tissue tolerance.",
            segments: Self.intervalSegments(run: 60, recovery: 60, rounds: 10)
        ),
        WorkoutPlan(
            id: "w1-r2",
            name: "Repeat Easy",
            subtitle: "10 x 1:00 jog / 1:00 walk",
            week: 1,
            workoutNumber: 2,
            goal: "Finish feeling like you could do more.",
            segments: Self.intervalSegments(run: 60, recovery: 60, rounds: 10)
        ),
        WorkoutPlan(
            id: "w1-r3",
            name: "Calm Close",
            subtitle: "12 x 1:00 jog / 1:00 walk",
            week: 1,
            workoutNumber: 3,
            goal: "Add a little time only if joints feel good.",
            segments: Self.intervalSegments(run: 60, recovery: 60, rounds: 12)
        ),
        WorkoutPlan(
            id: "w2-r1",
            name: "Longer Repeats",
            subtitle: "8 x 1:30 jog / 1:30 walk",
            week: 2,
            workoutNumber: 1,
            goal: "Stay conversational as the jogs lengthen.",
            segments: Self.intervalSegments(run: 90, recovery: 90, rounds: 8)
        ),
        WorkoutPlan(
            id: "w2-r2",
            name: "Steady Builder",
            subtitle: "9 x 1:30 jog / 1:30 walk",
            week: 2,
            workoutNumber: 2,
            goal: "Keep cadence light and relaxed.",
            segments: Self.intervalSegments(run: 90, recovery: 90, rounds: 9)
        ),
        WorkoutPlan(
            id: "w2-r3",
            name: "Controlled Finish",
            subtitle: "10 x 1:30 jog / 1:30 walk",
            week: 2,
            workoutNumber: 3,
            goal: "Build confidence without chasing pace.",
            segments: Self.intervalSegments(run: 90, recovery: 90, rounds: 10)
        ),
        WorkoutPlan(
            id: "w3-r1",
            name: "Connect Efforts",
            subtitle: "6 x 2:00 run / 1:00 walk",
            week: 3,
            workoutNumber: 1,
            goal: "Make the run portions smooth, not hard.",
            segments: Self.intervalSegments(run: 120, recovery: 60, rounds: 6)
        ),
        WorkoutPlan(
            id: "w3-r2",
            name: "More Running",
            subtitle: "7 x 2:00 run / 1:00 walk",
            week: 3,
            workoutNumber: 2,
            goal: "Let breathing settle before each next rep.",
            segments: Self.intervalSegments(run: 120, recovery: 60, rounds: 7)
        ),
        WorkoutPlan(
            id: "w3-r3",
            name: "Durable Easy",
            subtitle: "8 x 2:00 run / 1:00 walk",
            week: 3,
            workoutNumber: 3,
            goal: "Accumulate easy time on feet.",
            segments: Self.intervalSegments(run: 120, recovery: 60, rounds: 8)
        ),
        WorkoutPlan(
            id: "w4-r1",
            name: "Four Minute Blocks",
            subtitle: "4 x 4:00 run / 1:00 walk",
            week: 4,
            workoutNumber: 1,
            goal: "Practice settling into a longer easy gear.",
            segments: Self.intervalSegments(run: 240, recovery: 60, rounds: 4)
        ),
        WorkoutPlan(
            id: "w4-r2",
            name: "First Continuous",
            subtitle: "20:00 easy continuous jog",
            week: 4,
            workoutNumber: 2,
            goal: "Run continuously only as easy as needed.",
            segments: Self.continuousSegments(run: 1_200)
        ),
        WorkoutPlan(
            id: "w4-r3",
            name: "Continuous Plus",
            subtitle: "22:00 easy continuous jog",
            week: 4,
            workoutNumber: 3,
            goal: "Finish with relaxed form and no strain.",
            segments: Self.continuousSegments(run: 1_320)
        ),
        WorkoutPlan(
            id: "w5-r1",
            name: "Twenty Five",
            subtitle: "25:00 easy continuous jog",
            week: 5,
            workoutNumber: 1,
            goal: "Build aerobic time at talk-test effort.",
            segments: Self.continuousSegments(run: 1_500)
        ),
        WorkoutPlan(
            id: "w5-r2",
            name: "Gentle Pickups",
            subtitle: "20:00 easy + 4 relaxed pickups",
            week: 5,
            workoutNumber: 2,
            goal: "Add light turnover without sprinting.",
            segments: Self.pickupSegments(baseRun: 1_200, pickups: 4)
        ),
        WorkoutPlan(
            id: "w5-r3",
            name: "Twenty Eight",
            subtitle: "28:00 easy continuous jog",
            week: 5,
            workoutNumber: 3,
            goal: "Extend time only while form stays quiet.",
            segments: Self.continuousSegments(run: 1_680)
        ),
        WorkoutPlan(
            id: "w6-r1",
            name: "Thirty Easy",
            subtitle: "30:00 easy continuous jog",
            week: 6,
            workoutNumber: 1,
            goal: "Make 30 minutes feel normal.",
            segments: Self.continuousSegments(run: 1_800)
        ),
        WorkoutPlan(
            id: "w6-r2",
            name: "Steady Middle",
            subtitle: "10 easy + 10 steady + 5 easy",
            week: 6,
            workoutNumber: 2,
            goal: "Touch steady effort without racing.",
            segments: Self.steadyMiddleSegments(easyStart: 600, steady: 600, easyFinish: 300)
        ),
        WorkoutPlan(
            id: "w6-r3",
            name: "Five K Time",
            subtitle: "32:00 easy continuous jog",
            week: 6,
            workoutNumber: 3,
            goal: "Cover near-5K time for many runners.",
            segments: Self.continuousSegments(run: 1_920)
        ),
        WorkoutPlan(
            id: "w7-r1",
            name: "Strong Easy",
            subtitle: "35:00 easy continuous jog",
            week: 7,
            workoutNumber: 1,
            goal: "Build confidence in the full-duration effort.",
            segments: Self.continuousSegments(run: 2_100)
        ),
        WorkoutPlan(
            id: "w7-r2",
            name: "Race Rhythm",
            subtitle: "6 x 2:00 steady / 1:00 easy",
            week: 7,
            workoutNumber: 2,
            goal: "Practice controlled rhythm changes.",
            segments: Self.rhythmSegments(rounds: 6)
        ),
        WorkoutPlan(
            id: "w7-r3",
            name: "Five K Rehearsal",
            subtitle: "40:00 easy or 5K relaxed",
            week: 7,
            workoutNumber: 3,
            goal: "Rehearse race-day patience and pacing.",
            segments: Self.continuousSegments(run: 2_400)
        ),
        WorkoutPlan(
            id: "w8-r1",
            name: "Taper Easy",
            subtitle: "25:00 easy continuous jog",
            week: 8,
            workoutNumber: 1,
            goal: "Stay loose and fresh.",
            segments: Self.continuousSegments(run: 1_500)
        ),
        WorkoutPlan(
            id: "w8-r2",
            name: "Sharpen Light",
            subtitle: "15 easy + 4 relaxed pickups",
            week: 8,
            workoutNumber: 2,
            goal: "Wake up the legs without fatigue.",
            segments: Self.pickupSegments(baseRun: 900, pickups: 4)
        ),
        WorkoutPlan(
            id: "w8-r3",
            name: "Race Day 5K",
            subtitle: "5K effort, easy first mile",
            week: 8,
            workoutNumber: 3,
            goal: "Start controlled, finish proud.",
            segments: Self.raceDaySegments()
        )
    ]

    static let returnRunOne = fiveKTrainingPlan[0]

    private static func warmupSegments() -> [WorkoutSegment] {
        [
            WorkoutSegment(
                title: "Settle Breath",
                instruction: "Inhale 4, exhale 6. Relax shoulders.",
                kind: .breath,
                duration: 60
            ),
            WorkoutSegment(
                title: "Mobility",
                instruction: "Ankles, leg swings, easy marching.",
                kind: .mobility,
                duration: 120
            ),
            WorkoutSegment(
                title: "Warm-Up Walk",
                instruction: "Easy walk. Effort 2 out of 10.",
                kind: .walk,
                duration: 300
            )
        ]
    }

    private static func cooldownSegments() -> [WorkoutSegment] {
        [
            WorkoutSegment(
                title: "Cooldown Walk",
                instruction: "Easy walk. Let heart rate come down.",
                kind: .cooldown,
                duration: 300
            ),
            WorkoutSegment(
                title: "Reset Breath",
                instruction: "Slow exhale. Check calves, knees, hips.",
                kind: .breath,
                duration: 60
            )
        ]
    }

    private static func intervalSegments(run: TimeInterval, recovery: TimeInterval, rounds: Int) -> [WorkoutSegment] {
        var result = warmupSegments()

        for round in 1...rounds {
            result.append(
                WorkoutSegment(
                    title: "Run \(round)",
                    instruction: "Easy run. Talk-test pace.",
                    kind: .run,
                    duration: run
                )
            )
            result.append(
                WorkoutSegment(
                    title: "Walk \(round)",
                    instruction: "Recover. Slow the exhale.",
                    kind: .recovery,
                    duration: recovery
                )
            )
        }

        result += cooldownSegments()
        return result
    }

    private static func continuousSegments(run: TimeInterval) -> [WorkoutSegment] {
        warmupSegments() + [
            WorkoutSegment(
                title: "Easy Run",
                instruction: "Conversational pace. Shorten stride if needed.",
                kind: .jog,
                duration: run
            )
        ] + cooldownSegments()
    }

    private static func pickupSegments(baseRun: TimeInterval, pickups: Int) -> [WorkoutSegment] {
        var result = warmupSegments() + [
            WorkoutSegment(
                title: "Easy Run",
                instruction: "Stay relaxed before the pickups.",
                kind: .jog,
                duration: baseRun
            )
        ]

        for pickup in 1...pickups {
            result.append(
                WorkoutSegment(
                    title: "Pickup \(pickup)",
                    instruction: "Relaxed quick cadence. Not a sprint.",
                    kind: .run,
                    duration: 20
                )
            )
            result.append(
                WorkoutSegment(
                    title: "Easy \(pickup)",
                    instruction: "Float back to easy.",
                    kind: .recovery,
                    duration: 70
                )
            )
        }

        result += cooldownSegments()
        return result
    }

    private static func steadyMiddleSegments(easyStart: TimeInterval, steady: TimeInterval, easyFinish: TimeInterval) -> [WorkoutSegment] {
        warmupSegments() + [
            WorkoutSegment(
                title: "Easy Start",
                instruction: "Comfortable talk-test pace.",
                kind: .jog,
                duration: easyStart
            ),
            WorkoutSegment(
                title: "Steady Middle",
                instruction: "A little quicker, still controlled.",
                kind: .run,
                duration: steady
            ),
            WorkoutSegment(
                title: "Easy Finish",
                instruction: "Back off and leave some in the tank.",
                kind: .jog,
                duration: easyFinish
            )
        ] + cooldownSegments()
    }

    private static func rhythmSegments(rounds: Int) -> [WorkoutSegment] {
        var result = warmupSegments()

        for round in 1...rounds {
            result.append(
                WorkoutSegment(
                    title: "Steady \(round)",
                    instruction: "Controlled 5K rhythm, no strain.",
                    kind: .run,
                    duration: 120
                )
            )
            result.append(
                WorkoutSegment(
                    title: "Easy \(round)",
                    instruction: "Ease down and reset.",
                    kind: .jog,
                    duration: 60
                )
            )
        }

        result += cooldownSegments()
        return result
    }

    private static func raceDaySegments() -> [WorkoutSegment] {
        [
            WorkoutSegment(
                title: "Warm-Up Walk",
                instruction: "Walk easy. Stay patient.",
                kind: .walk,
                duration: 300
            ),
            WorkoutSegment(
                title: "Mile 1",
                instruction: "Start easier than you want to.",
                kind: .jog,
                duration: 660
            ),
            WorkoutSegment(
                title: "Mile 2",
                instruction: "Settle into steady 5K rhythm.",
                kind: .run,
                duration: 660
            ),
            WorkoutSegment(
                title: "Mile 3",
                instruction: "Hold form. Build if you feel good.",
                kind: .run,
                duration: 660
            ),
            WorkoutSegment(
                title: "Final Push",
                instruction: "Controlled finish. Tall posture.",
                kind: .run,
                duration: 75
            )
        ] + cooldownSegments()
    }
}
