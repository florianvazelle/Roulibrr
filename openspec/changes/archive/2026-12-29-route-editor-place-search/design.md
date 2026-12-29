# Design

## Context

The France pack lists 38,519 places (65 cities, 1,126 towns, 37,328 villages; 1,817 names are used more than once). `RouteDrawMap.open()` already reads them all and sorts them with a GDScript comparator, about 290 ms on the dev machine. A GDScript loop over every place at each letter would be slow on a phone.

## Goals / Non-Goals

**Goals:** results at every letter without a visible wait; opening the editor no slower than before; keyboard, controller, touch and mouse.

**Non-Goals:** roads, addresses, passes and summits (not in the pack); an online service; several typos in one word.

## Decisions

- **Names joined into one text.** `PlaceSearch.index()` joins the names, one per line, largest place first, then folds case, accents and punctuation with native string calls. `find()` scans it with `String.find`, stopping once 8 places are found. As the lines are in size order, the first hits of a rank are already the right ones, with nothing to sort.
- **Ranks:** exact name, name start, word start, anywhere in the name, then typo. The typo pass runs only when the list isn't full and the query has at least 4 letters.
- **Typos with one generated regular expression.** Each word of 4 letters or more may have one letter wrong, missing, added or swapped with the next. `String.similarity()` was rejected: it scores a swap badly ("pairs" and "Paris" share one letter pair of four), compares whole names only, and needs a loop over every place.
- **Sort by packed integer keys** (kind, population, position) with the native sort, to make room for the index when opening.
- **List on the screen, not in the layout.** The list is a child of the screen drawn above the map, from under the field to above the footer, scrolling when it is short of room. Small windows lose no map height, and Save and Ride stay in view.
- **First tap on the map closes an open list** and adds no point.
- **Same names** are told apart by the nearest city and its distance, "Nîmes 23 km", like a road sign: no grammar to translate.

## Risks / Trade-offs

- [The regular expression is slower where PCRE2 has no JIT] → it runs only when the plain passes leave room in the list.
- [Places with the same name near the same city look alike but for the distance] → accepted.
