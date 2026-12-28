<p align="center">
  <img src="App/Assets.xcassets/AppIcon.appiconset/icon.png" width="120" alt="Time Bomb app icon: a round black bomb with a lit fuse">
</p>

<h1 align="center">Time Bomb</h1>

<p align="center"><strong>What do you want, and by when?</strong></p>

<p align="center">
  An iPhone app and widgets that turn your goal into a lit fuse.<br>
  The only way to stop the clock is to finish.
</p>

<p align="center">
  <img src="docs/screenshots/countdown.png" width="270" alt="A bomb showing 12 days, 8 hours, 5 minutes and 46 seconds left to run a half marathon">
  &nbsp;&nbsp;
  <img src="docs/screenshots/defused.png" width="270" alt="A defused bomb with a check mark: Run a half marathon is done with 12 days 8 hours to spare">
</p>

You already know what you want to do. You have probably known for a while.

"Someday" never runs out, so it never asks anything of you. A deadline does. Give your goal a date, light the fuse, and watch the seconds go. It's a little uncomfortable, and that's the point.

## Light your first fuse

<table>
  <tr>
    <td width="33%"><img src="docs/screenshots/new-goal.png" alt="The new goal form, filled in for releasing a first EP"></td>
    <td width="33%"><img src="docs/screenshots/goals.png" alt="Three live goals, each a different colour depending on the time left"></td>
    <td width="33%"><img src="docs/screenshots/countdown.png" alt="One goal's countdown, with its next step underneath"></td>
  </tr>
  <tr>
    <td valign="top"><strong>1. Arm it.</strong> Name the goal, pick the date and write down why it matters. Then hold the button for two seconds. The clock starts right away.</td>
    <td valign="top"><strong>2. Feel it.</strong> The colour gets hotter as time runs out. Keep it to three goals or fewer, so each one still counts.</td>
    <td valign="top"><strong>3. Cut the wires.</strong> Every wire is a step. The next one is always in front of you. Cut the last wire and the bomb is defused.</td>
  </tr>
</table>

If the clock reaches zero, the app asks one question: did you finish? If not, set a new deadline or let the goal go. Moving a deadline is allowed too, but you have to say why, and it leaves a mark.

## Keep it where you can't ignore it

<p align="center">
  <img src="docs/screenshots/home-screen.png" width="270" alt="A Home Screen widget showing 12 days left and the next step">
  &nbsp;&nbsp;
  <img src="docs/screenshots/lock-screen.png" width="270" alt="Two Lock Screen widgets showing 12 days left">
</p>

You look at your phone all day. Let it remind you what you said you'd do.

**Home Screen:** touch and hold an empty spot, tap **Edit**, then **Add Widget**, and search for Time Bomb.

**Lock Screen:** unlock the phone but stay on the Lock Screen. Touch and hold it, tap **Customize**, then **Add Widgets**, and pick Time Bomb.

The widget follows your most urgent goal. To choose another one, touch and hold the widget and tap **Edit Widget**. In the last 8 hours, a live countdown can also appear on the Lock Screen and in the Dynamic Island.

## How the pressure builds

| Stage | When it starts |
| --- | --- |
| **Lit** | The moment you arm it |
| **Ticking** | Half the time is gone |
| **Hot** | A fifth of the time is left |
| **Critical** | A twentieth of the time is left, or the last 24 hours |

You choose how hard each goal pushes:

- **Calm:** colour and numbers only.
- **Tense:** the bomb pulses once it's Hot.
- **Brutal:** it pulses from the halfway point and shakes when Critical.

Alerts come more often as the deadline gets closer, and quiet hours keep them out of your night. A ticking sound is there if you want it, in Settings.

Your goals stay on your phone. There is no account and no tracking.

## Install it on your iPhone

Time Bomb isn't on the App Store, so you build it yourself. You need a Mac with Xcode 26 or later, an iPhone with iOS 17 or later, a cable and an Apple Account. A free account works for this, with the limit below.

1. Get the code:

   ```bash
   git clone https://github.com/khushi-gupta/TimeBomb.git
   ```

2. Open `Config/Base.xcconfig` and change `APP_ID` to something only you would use, such as `com.yourname.timebomb`. Apple doesn't let two people use the same ID.
3. Open `TimeBomb.xcodeproj` in Xcode. Under **Xcode > Settings > Accounts**, sign in with your Apple Account.
4. Click the blue **TimeBomb** project, then **Signing & Capabilities**. Choose your own team for both the **TimeBomb** and **TimeBombWidget** targets.
5. Connect and unlock your iPhone, choose it at the top of the window and press **Run**.
6. The first time, your iPhone may ask you to turn on Developer Mode in **Settings > Privacy & Security**, and to trust your account in **Settings > General > VPN & Device Management**.

> [!IMPORTANT]
> With a free Apple Account, the app [stops opening after 7 days](https://developer.apple.com/support/compare-memberships/). Connect the iPhone and press **Run** again to renew it. Don't delete the app first, because that erases your goals. A paid Apple Developer Program membership avoids the weekly renewal.

Just want to look around? Choose an iPhone simulator instead of a real phone and press **Run**. You can skip the signing steps.

## For developers

SwiftUI and WidgetKit, with no other dependencies.

- `App/`: screens, saved goals (`Store.swift`), alerts, sound and vibration
- `Widget/`: Home Screen and Lock Screen widgets, and the live countdown
- `Shared/`: the goal model, pressure stages, colours, and when the widget redraws
- `Tests/`: run with **Product > Test**

To see every stage without waiting, add a launch argument under **Product > Scheme > Edit Scheme > Run > Arguments**. These work in debug builds only and **replace the saved goals**:

- `-samples demo` loads three sample goals
- `-samples 90,5400` makes goals with that many seconds left
- `-samples empty` clears everything

## License

Time Bomb is open source under the [MIT License](LICENSE). Use it, change it and share it.

---

<p align="center"><strong>The clock is running either way. Go and finish something.</strong></p>
