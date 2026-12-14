<p align="center"><img src="images/logo.png" alt="AltCdTracker logo" width="200"></p>

# AltCdTracker

**Never miss a long cooldown again, on any of your characters.**
An addon for World of Warcraft: Forever.

AltCdTracker shows a glowing, flashing alert on screen when a tracked spell or craft is ready,
even if it belongs to a character you are not playing right now.

![On-screen alerts](images/alerts.png)

## Features

- **On-screen alerts** that only appear when something is ready.
- **Account-wide:** every alert tells you which character it belongs to.
  - **Gold** alerts belong to your current character: click to use them.
  - **Blue** alerts belong to another character: log in with it to use them.
- **You choose what to track** by spell or recipe ID. The list starts empty.
- **Tracking window** grouped by character, with the time left, a checkbox and a delete button.
- **Early notice (optional):** a glowing logo appears when something will be ready within the time you set (hours and minutes). Hover it to see what is coming and how long is left.
- **Move and resize** the alert list (50% to 200%).
- **Minimap button**, compatible with minimap button collectors.
- Hidden during combat.
- English and Spanish. English is the default for any other language.

![Tracking window](images/tracking-window.png)

*Screenshots show sample characters and cooldowns.*

## Getting started

1. Log in with the character that has the spell or craft.
2. Type `/acd` (or left click the minimap button).
3. Enter the ID and press **Add**. You can also Shift-click a spell or recipe link into the box.
4. Repeat on your other characters.

You can only add what the logged-in character actually has. When you add a craft, its profession
window opens so the addon can check the recipe and read its cooldown.

| Example | ID |
|---|---|
| Dedicated Study | `1225469` |
| Mooncloth | `18560` |

## Early notice

In the tracking window, tick **Notify me before it is ready** and set hours and minutes.
When any tracked spell or craft, on any of your characters, is due within that time, a small glowing
AltCdTracker logo appears. Hover over it to see what is about to be ready and the time left.
Drag it anywhere, right click it to open the tracking window. It is off by default.

![Early notice](images/early-notice.png)

## Using the alerts

- **Spells:** one click casts them.
- **Crafts:** if the profession window is closed, the first click opens it and the second one crafts.
  The game's own requirements still apply (reagents, a Moonwell for Mooncloth, and so on).
- **Drag** any alert to move the whole list. **Right click** an alert to open the tracking window.
- **Resize:** right click the minimap button for the preview, then drag the corner or use the mouse wheel.

## Commands

| Command | Action |
|---|---|
| `/acd` or `/altcdtracker` | Open the tracking window |
| `/acd move` | Show or hide the preview |
| `/acd add ID` | Track a spell or craft |
| `/acd forget Name` | Remove a character and its list |
| `/acd reset` | Restore the default position and size (alerts and early notice icon) |

## Installation

Copy the `AltCdTracker` folder into `World of Warcraft\_forever_\Interface\AddOns\` and restart the game.

## Limitations

- Item cooldowns (such as the Salt Shaker) are not supported, only spells and recipes.
- A character's data is updated when you play it.

## Author and license

Made by **Thefyl**. All rights reserved.
Bundled libraries are listed in [THIRD_PARTY.md](THIRD_PARTY.md).
