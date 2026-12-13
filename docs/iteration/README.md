# Mutual · December 13, 2026

## Starting point

The product idea and an interactive Figma prototype for the plaza and profiles predate the sprint. The first local Git commit captures work already completed during the sprint, including the Flutter Web demo, Node.js and SQLite service, MCP tools and permission tests. The demo uses three sample pairs. It has no connection to personal memories.

## Carousel feedback

A tester noticed the card underneath showing through at the edge. The Figma side cards had 64% opacity. Flutter also reduced opacity continuously as each card moved away from the center, down to 50%. We kept the card surface solid throughout the drag and used rotation and a soft shadow for depth. The original Figma frames are unchanged.

| Before | After | Halfway through a drag |
| --- | --- | --- |
| ![Before](before.png) | ![After](after.png) | ![Drag](drag.png) |

The local Chrome test used a 390 × 844 viewport. It checked that reversing a drag restored the starting frame, a full swipe changed cards and two further steps returned to the first card. Run `node carousel-check.js` with the local server running. The test uses the local demo and does not count as event peer feedback.

## Tools and assets

Codex assisted with design iteration, implementation and testing. The editable design is in Figma. Flutter and Dart render the web app. Node.js, SQLite, the MCP TypeScript SDK and Zod support the local backend. Playwright Core drives Chrome for testing. [Noto Sans SC](../../client/OFL.txt) is bundled under the SIL Open Font License. Dependency versions are recorded in the lockfiles. No Shelled or Nebius integration is claimed for this build.
