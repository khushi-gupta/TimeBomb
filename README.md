# Time Bomb

An iPhone app and widget that count down to your goals. SwiftUI and WidgetKit, iOS 17 or later, no other dependencies. Goals stay on the phone.

## Put it on your iPhone

1. Open `TimeBomb.xcodeproj` in Xcode and connect the iPhone with a cable.
2. In Xcode, Settings, Accounts, sign in with an Apple Account.
3. Click the blue TimeBomb project, then under Signing & Capabilities pick your team for both the **TimeBomb** and **TimeBombWidget** targets.
4. If Xcode says the bundle identifier is taken, change `APP_ID` in `Config/Base.xcconfig` to something unique.
5. Choose the iPhone at the top of the window and press Run. The phone may ask you to turn on Developer Mode and to trust the developer.

## Layout

- `App/`: screens, saved goals (`Store.swift`), alerts, sound and vibration, lock screen countdown
- `Widget/`: home screen widget and the lock screen / Dynamic Island countdown
- `Shared/`: the goal model, pressure stages, colours, and when the widget redraws
- `Tests/`: run with Product, Test

## Try each stage without waiting

Debug builds accept launch arguments (Product, Scheme, Edit Scheme, Run, Arguments). These **replace the saved goals**.

- `-samples demo` loads three sample goals
- `-samples 90,5400` makes goals with that many seconds left
- `-samples empty` clears everything
