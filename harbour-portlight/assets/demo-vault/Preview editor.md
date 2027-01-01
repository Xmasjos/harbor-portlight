# Preview editor

## Text and headings

Tap this paragraph to edit it. Select a word and use the Markdown toolbar to apply formatting. Switch to the source editor and back to see the same changes.

This paragraph contains **bold**, *italic*, ~~strikethrough~~, and `inline code`.
This line starts on the next line of the same paragraph.

### Heading level 3

#### Heading level 4

##### Heading level 5

###### Heading level 6

> The harbor lights come on at dusk.
> This is the second line of the same quote.

```text
Harbor log
  18:30  Lights on
  19:00  High tide
```

---

## Lists and tasks

Edit a list item and press Return to continue the list. Press Return on the empty item to end it. Tap a checkbox to toggle it, or tap its label to edit the text.

- Harbor walk
  - Check the tide
  - Bring a light
- Sketch the harbor

1. Start at the quay.
   1. Follow the marked path.
   2. Stop by the lighthouse.
2. Return before dusk.

- [ ] Pack the map
  - [x] Mark the route
  - [ ] Check the ferry times
- [x] Charge the phone

## Images

Markdown image. Tap to open it or press and hold to edit the Markdown.

![Harbor through a porthole](Attachments/Example.png)

Reference-style image.

![The same porthole by reference][porthole]

[porthole]: Attachments/Example.png

Obsidian embed using a filename from the Attachments folder.

![[Example.png]]

Markdown image with an explicit width.

![Porthole at 160 pixels wide|160](Attachments/Example.png)

Obsidian embed with explicit width and height.

![[Attachments/Example.png|160x120]]

This transparent image inverts its colors in a dark ambience.

![[Attachments/Example.png#invert]]

The beacon moves from left to right and loops.

![[Animation.gif]]

Tap this linked image to open the Landmark heading in Linked note.md.

[![Go to Landmark|160](Attachments/Example.png)](Linked%20note.md#landmark)

This image is deliberately missing. Tap the fallback to edit its source.

![Missing harbor map](Attachments/Missing.png)
