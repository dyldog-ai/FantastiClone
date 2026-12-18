import Foundation
import Testing
@testable import FantastiClone

@MainActor
struct AlarmSchedulePlanTests {
    let first = UUID()
    let second = UUID()
    let orphan = UUID()

    @Test func keepsTrackedAlarmsThatAreStillWantedAndLive() {
        let plan = AlarmSchedulePlan(
            desired: ["a", "b"],
            tracked: ["a": first, "b": second],
            live: [first, second]
        )
        #expect(plan.kept == ["a": first, "b": second])
        #expect(plan.cancelled.isEmpty)
        #expect(plan.toSchedule.isEmpty)
    }

    @Test func cancelsUntrackedLiveAlarms() {
        let plan = AlarmSchedulePlan(desired: ["a"], tracked: ["a": first], live: [first, orphan])
        #expect(plan.kept == ["a": first])
        #expect(plan.cancelled == [orphan])
    }

    @Test func cancelsTrackedAlarmsNoLongerWanted() {
        let plan = AlarmSchedulePlan(desired: ["a"], tracked: ["a": first, "gone": second], live: [first, second])
        #expect(plan.kept == ["a": first])
        #expect(plan.cancelled == [second])
    }

    @Test func reschedulesTrackedAlarmsTheSystemNoLongerHolds() {
        let plan = AlarmSchedulePlan(desired: ["a", "b"], tracked: ["a": first, "b": second], live: [first])
        #expect(plan.kept == ["a": first])
        #expect(plan.cancelled == [second])
        #expect(plan.toSchedule == ["b"])
    }

    @Test func schedulesNewAlertsInGivenOrder() {
        let plan = AlarmSchedulePlan(desired: ["c", "a", "b"], tracked: ["a": first], live: [first])
        #expect(plan.toSchedule == ["c", "b"])
    }

    @Test func trustsTrackedAlarmsWhenLiveListIsUnavailable() {
        let plan = AlarmSchedulePlan(desired: ["a"], tracked: ["a": first, "gone": second], live: nil)
        #expect(plan.kept == ["a": first])
        #expect(plan.cancelled == [second])
        #expect(plan.toSchedule.isEmpty)
    }

    @Test func cancelsEverythingWhenNothingIsWanted() {
        let plan = AlarmSchedulePlan(desired: [], tracked: ["a": first], live: [first, orphan])
        #expect(plan.kept.isEmpty)
        #expect(plan.cancelled == [first, orphan])
    }
}
