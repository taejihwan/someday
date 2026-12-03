import Foundation
import Testing
@testable import Someday

@Suite("결제 남은 날짜")
struct PaymentTests {
    @Test("다음 결제까지 남은 날, 지난 결제일, 주기 길이")
    func basic() {
        let payment = Payment(name: "음악", dayOfMonth: 5, amount: 10_900)
        let status = payment.status(today: date(2026, 12, 2, 15), calendar: seoul)
        #expect(status.next == date(2026, 12, 5))
        #expect(status.previous == date(2026, 11, 5))
        #expect(status.daysLeft == 3)
        #expect(status.totalDays == 30)
        #expect(status.dDayText == "D-3")
        #expect(status.isSoon)
    }

    @Test("결제일 당일은 D-day, 다음 날은 다음 달로 넘어간다")
    func dueDayAndAfter() {
        let payment = Payment(name: "음악", dayOfMonth: 5, amount: 10_900)
        let onDay = payment.status(today: date(2026, 12, 5, 23), calendar: seoul)
        #expect(onDay.daysLeft == 0 && onDay.dDayText == "D-day")
        let after = payment.status(today: date(2026, 12, 6), calendar: seoul)
        #expect(after.next == date(2027, 1, 5) && after.daysLeft == 30)
    }

    @Test("31일 결제: 짧은 달은 말일 (2월 28일, 윤년 29일)")
    func clampedToMonthEnd() {
        let payment = Payment(name: "월세", dayOfMonth: 31, amount: 500_000)
        #expect(payment.status(today: date(2027, 2, 1), calendar: seoul).next == date(2027, 2, 28))
        #expect(payment.status(today: date(2028, 2, 1), calendar: seoul).next == date(2028, 2, 29))
        // 1월 31일이 지나면 2월 말일
        let afterJan = payment.status(today: date(2027, 2, 1), calendar: seoul)
        #expect(afterJan.previous == date(2027, 1, 31))
        #expect(afterJan.daysLeft == 27)
        // 4월(30일까지) 결제일
        #expect(payment.status(today: date(2027, 4, 2), calendar: seoul).next == date(2027, 4, 30))
    }

    @Test("매년 결제: 올해 지났으면 내년, 주기는 1년")
    func yearly() {
        let payment = Payment(name: "도메인", dayOfMonth: 5, amount: 18_000, cycle: .yearly(month: 3))
        let status = payment.status(today: date(2026, 12, 2), calendar: seoul)
        #expect(status.next == date(2027, 3, 5))
        #expect(status.previous == date(2026, 3, 5))
        #expect(status.totalDays == 365)
        #expect(payment.isDue(on: date(2027, 3, 5), calendar: seoul))
        #expect(!payment.isDue(on: date(2027, 4, 5), calendar: seoul))
        #expect(payment.monthlyAmount == 1_500)
        #expect(payment.yearlyAmount == 18_000)
    }

    @Test("매년 2월 29일 결제는 평년엔 2월 28일")
    func yearlyLeapDay() {
        let payment = Payment(name: "x", dayOfMonth: 29, amount: 1, cycle: .yearly(month: 2))
        #expect(payment.status(today: date(2026, 12, 2), calendar: seoul).next == date(2027, 2, 28))
        #expect(payment.status(today: date(2027, 3, 1), calendar: seoul).next == date(2028, 2, 29))
    }

    @Test("결제 완료로 표시하면 그 회차 알림이 빠지고, 다시 누르면 돌아온다")
    func paidToggle() {
        let store = emptyStore()
        let payment = Payment(name: "음악", dayOfMonth: 5, amount: 10_900)
        store.addPayment(payment)
        let today = date(2026, 12, 2)

        #expect(store.reminders(from: today, days: 10).contains { $0.title.contains("음악") })
        store.togglePaid(paymentID: payment.id, today: today)
        #expect(store.paymentEntries(today: today).first?.status.isPaid == true)
        #expect(store.paymentEntries(today: today).first?.status.leftText == "결제 완료")
        #expect(!store.reminders(from: today, days: 10).contains { $0.title.contains("음악") })
        // 다음 달 회차는 그대로 알림
        #expect(store.reminders(from: today, days: 40).contains { $0.fireDate == date(2027, 1, 4, 9) })

        store.togglePaid(paymentID: payment.id, today: today)
        #expect(store.paymentEntries(today: today).first?.status.isPaid == false)
    }

    @Test("그래프 색: 고른 색이 있으면 그 색, 임박 표시는 그대로")
    func graphColor() {
        var payment = Payment(name: "음악", dayOfMonth: 5, amount: 10_900)
        let today = date(2026, 12, 2)
        #expect(payment.status(today: today, calendar: seoul).colorHex == nil)
        payment.colorHex = 0xD43F8D
        let status = payment.status(today: today, calendar: seoul)
        #expect(status.colorHex == 0xD43F8D)
        #expect(status.isSoon, "3일 남음 → 임박 표시는 그대로")
    }

    @Test("달력에서도 결제마다 고른 색, 안 골랐으면 결제 기본 색")
    func calendarColor() {
        let store = emptyStore()
        store.addPayment(Payment(name: "기본", dayOfMonth: 5, amount: 1))
        store.addPayment(Payment(name: "분홍", dayOfMonth: 5, amount: 1, colorHex: 0xD43F8D))
        let items = store.items(on: date(2026, 12, 5))
        let plain = items.first { $0.title.hasPrefix("기본") }
        let pink = items.first { $0.title.hasPrefix("분홍") }
        #expect(plain?.category.colorHex == EventCategory.payment.colorHex)
        #expect(pink?.category.colorHex == 0xD43F8D)
        #expect(pink?.category.isPayment == true, "숨기기·개수는 결제 카테고리로")
    }

    @Test("결제 알림은 하루 전 오전 9시")
    func paymentReminderTime() {
        let store = emptyStore()
        store.addPayment(Payment(name: "휴대폰", dayOfMonth: 25, amount: 55_000))
        let reminder = store.reminders(from: date(2026, 12, 2), days: 30).first { $0.title.contains("휴대폰") }
        #expect(reminder?.fireDate == date(2026, 12, 24, 9))
    }

    @Test("결제일 화면은 가까운 순서")
    func sortedEntries() {
        let store = emptyStore()
        store.addPayment(Payment(name: "늦음", dayOfMonth: 25, amount: 1))
        store.addPayment(Payment(name: "빠름", dayOfMonth: 5, amount: 1))
        store.addPayment(Payment(name: "지남", dayOfMonth: 1, amount: 1))
        #expect(store.paymentEntries(today: date(2026, 12, 2)).map(\.payment.name) == ["빠름", "늦음", "지남"])
    }
}
