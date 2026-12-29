class_name PlaceSearch
## Finds places by name as the rider types: case, accents, hyphens and apostrophes don't matter, "st" is "saint", and
## each word may hold one typo. Every pass is one native scan of all the names joined into a single text, not a loop
## over tens of thousands of them, so it stays instant on a phone.

const LIMIT := 8
const TYPO_LENGTH := 4  # letters: a shorter word with a typo could be anything
const FOLD := {"àáâãäå": "a", "ç": "c", "èéêë": "e", "ìíîï": "i", "ñ": "n", "òóôõö": "o", "ùúûü": "u", "ýÿ": "y",
	"œ": "oe", "æ": "ae", "ß": "ss"}


## Cities, then towns, then villages, the most populated first. Sorting packed keys natively is about 10 times
## faster than a comparator.
static func by_size(places: Array) -> Array:
	var keys := PackedInt64Array()
	for i in places.size():
		keys.append(places[i].place << 56 | (0xffffffff - places[i].population) << 24 | i)
	keys.sort()
	return Array(keys).map(func(k): return places[k & 0xffffff])


## The text find() scans: one plain name per line, in the order of places, which find()
## keeps within a rank: pass them by_size().
static func index(places: Array) -> String:
	return plain("\n" + "\n".join(places.map(func(p): return p.name)) + "\n")


## Up to LIMIT positions in the indexed places: exact names, then names starting with the query, then words starting
## with it, then names holding it, then names or words that match but for a typo.
static func find(names: String, query: String) -> Array[int]:
	var found: Array[int] = []
	var q := plain("\n" + query + "\n").strip_edges()
	if q == "":
		return found
	for pattern in ["\n%s\n" % q, "\n" + q, " " + q, q]:
		_collect(found, names, func(from): return names.find(pattern, from))
	if found.size() < LIMIT and q.length() >= TYPO_LENGTH:
		var typos := RegEx.create_from_string("[\n ]" + " ".join(Array(q.split(" ")).map(_typo)))
		_collect(found, names, func(from):
			var m := typos.search(names, from)
			return m.get_start() if m else -1)
	return found


## Adds the line of each match, at most one per line, until found is full. next(from) is the next match or -1.
static func _collect(found: Array[int], names: String, next: Callable) -> void:
	var line := 0
	var from := 0
	while found.size() < LIMIT:
		var at: int = next.call(from)
		if at < 0:
			return
		if names[at] == "\n":
			at += 1  # past the line break before the name
		line += names.count("\n", from, at) if at > from else 0
		if not line - 1 in found:
			found.append(line - 1)
		from = names.find("\n", at)


## Lower case, no accents, words parted by single spaces.
static func plain(text: String) -> String:
	text = text.to_lower()
	for letters in FOLD:
		for letter in letters:
			text = text.replace(letter, FOLD[letters])
	text = RegEx.create_from_string("[^\\p{L}\\p{N}\\n]+").sub(text, " ", true)
	for start in ["\n", " "]:
		text = text.replace(start + "st ", start + "saint ").replace(start + "ste ", start + "sainte ")
	return text


## A pattern for the word with at most one letter wrong, missing, added or swapped with the next one.
static func _typo(word: String) -> String:
	if word.length() < TYPO_LENGTH:
		return word
	var pattern := ""
	for i in range(word.length() - 1, -1, -1):  # nested from the end, so a scan gives up at the first wrong letters
		var rest := word.substr(i + 1)
		var swapped := "|" + rest[0] + word[i] + rest.substr(1) if rest else ""
		pattern = "(?:%s%s|.?%s|.%s%s)" % [word[i], pattern, rest, word.substr(i), swapped]
	return pattern
