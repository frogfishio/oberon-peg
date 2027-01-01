# @oberon/peg

Read a text in a format of your own. You describe the format as a grammar, and the library reads the text by it: into a tree, or by calling
one procedure for each rule. A wrong text is refused with its line, its column and what should stand there.

It is for formats that no library knows: settings, the output of a machine, a small language. For JSON, CSV and other known formats take
their own library.

## A first program

It reads lines such as `port = 8080` into a list of records. `src/Settings.ob` says what one of them is:

```oberon
@hint(derive; provider=Collections.List)
MODULE Settings;
TYPE Item* = RECORD name*, value*: STRING END;
END Settings.
```

And `src/Main.ob`:

```oberon
MODULE Main;
(* Reads lines such as `port = 8080` into a list of records. *)
IMPORT Console := IO.Console, Peg, Settings;

CONST
  Format = """
    File  <- Line*
    Line  <- Name ' = ' Value '\n'
    Name  <- [a-z]+
    Value <- [^\n]*
    """::raw;

PROCEDURE Load(text: STRING; VAR all: Settings.List; VAR problem: STRING): BOOLEAN;
VAR g: Peg.Grammar; t: Peg.Tree; x: Settings.Item; at, line: INTEGER;
BEGIN
  problem := "";
  IF Peg.Compile(Format, g, at) # Peg.Ok THEN problem := "the grammar, " + Peg.Explain(Format)
  ELSIF ~Peg.Parse(g, text, t) THEN problem := Peg.Problem(t)
  ELSE
    line := Peg.First(t, Peg.Root);
    WHILE line # Peg.None DO
      x.name := Peg.Text(t, Peg.Find(t, line, "Name"));
      x.value := Peg.Text(t, Peg.Find(t, line, "Value"));
      IF ~Settings.Append(all, x) THEN problem := "no memory" END;
      line := Peg.Next(t, line)
    END
  END
RETURN problem = "" END Load;

PROCEDURE Show(text: STRING);
VAR all: Settings.List; x: Settings.Item; problem: STRING; i, ignored: INTEGER;
BEGIN
  DEFER Settings.Close(all);
  IF Load(text, all, problem) THEN
    FOR i := 0 TO Settings.Count(all) - 1 DO
      Settings.Get(all, i, x); ignored := Console.PrintLine(x.name + " is " + x.value)
    END
  ELSE ignored := Console.PrintLine(problem) END
END Show;

PROCEDURE main(): INTEGER;
BEGIN
  Show("host = localhost\nport = 8080\n");
  Show("host = localhost\nport: 8080\n")
RETURN 0 END main;

END Main.
```

It prints:

```text
host is localhost
port is 8080
2:5: expected [a-z] or " = "
```

Write a grammar as a `"""` block with `::raw`, so that Oberon leaves its backslashes alone. Without `::raw` a `'\n'` becomes a real line
break, and the message is `this text has no closing quote`.

## Install

The commands below use a Unix shell. Gritpack shows you the [Oberon](https://oberonlang.org) compiler licence and asks you to accept it.

```sh
curl -fsSL https://get.gritpack.org/install/gritpack | sh
export PATH="$HOME/.frogfish/gritpack/bin:$PATH"
gritpack install oberon
oberon new demo
cd demo
gritpack add @oberon/peg 1.0.0
gritpack add @oberon/stdlib 1.2.0
```

Then put the two files above into `src`, in place of the `main.ob` that is there, and run `oberon run`.
The library was tested with Oberon 1.4.4 on macOS (arm64) and with 1.4.3 on Linux (x86-64).

## The notation

| Write | Meaning |
|---|---|
| `Name <- e` | A rule. The first one is the start, and the whole text must match it. |
| `'abc'` or `"abc"` | These characters. |
| `[a-z_]`, `[^"\\]` | One character of the set, or one outside it. |
| `.` | Any one character, also a line break. |
| `e f` | First `e`, then `f`. |
| `e / f` | `e`, and only if it fails `f`. The order decides, not the length. |
| `e*`, `e+`, `e?` | As many as possible, at least one, or optional. |
| `&e`, `!e` | Go on only if `e` follows, or does not follow. Takes no characters. |
| `( e )` | A group. |
| `name:e` | Keep what `e` matches under this name. For something optional write `(name:e)?`, for several `(name:Rule)*`. |
| `rule -> Name` | What the match goes to, at the end of the rule. At most two arrows. |
| `# text` | A comment to the end of the line. |

- A name has letters and digits. White space and line breaks between the parts of a grammar mean nothing.
- **White space in the text is never skipped for you.** Write a rule such as `space <- [ \t]*` and put it where space may stand.
- **A repetition never gives anything back.** `.* '\n'` always fails, because `.*` takes the line break too. Write `[^\n]* '\n'`.
- **The first choice that matches wins.** Put the longer one first: `'<=' / '<'`.
- Inside quotes and sets there are `\n \r \t \0 \\ \' \" \[ \] \- \^` and `\u{20AC}`.
- The end of a line is `'\r'? '\n'` if the file can come from Windows, and the text before it `[^\r\n]*`. If the last line may have no line break, write
  `end <- '\r'? '\n' / !.`.

## Reading into a tree

`Compile` once, then `Parse` any number of texts. A `Grammar` and a `Tree` are plain values: assign them and keep them. Nothing has to be
closed.

**Which parts give a node:** a rule whose name begins with a capital letter or that has an arrow, and a kept part, `name:e`. The first
rule always gives the root. A small rule such as `space` gives none, and **its kept parts go to the rule that uses it**. So one capital letter
moves a part:

```text
Line <- pair '\n'                 Line <- Pair '\n'
pair <- name:[a-z]+ '=' ...       Pair <- name:[a-z]+ '=' ...
`name` is in the node of Line     `name` is in the node of Pair, and that one is in Line
```

**The names of rules with a capital letter appear in messages,** such as `2:1: expected Line or the end`. Choose names that a reader of the
text understands. The first rule is never named for what is missing at the very beginning, because it stands for the whole text.

| Call | What it does |
|---|---|
| `Compile(source, grammar, at)` | Check a grammar. `Ok`, `BadGrammar` or `TooLarge`; `at` is the number of characters before the mistake. |
| `Explain(source)` | What is wrong with a grammar, in one line, or nothing. |
| `Parse(grammar, text, tree)` | TRUE if the whole text matches. |
| `ParseWithin(grammar, text, steps, open, tree)` | The same with [limits](#limits) of your own. |
| `Problem(tree)`, `Status(tree)`, `Position(tree)` | What was wrong: one line, a number, and the characters before the place. |
| `Root`, `First(tree, node)`, `Next(tree, node)` | The first node of all, the first one directly inside a node, and the next one beside it, or `None`. |
| `Find(tree, node, name)`, `NextSame(tree, node)` | The first node directly inside with this name, and the next one beside it with the same name, or `None`. |
| `Name(tree, node)`, `Is(tree, node, name)` | The name of a node, and whether it is this one. |
| `Text(tree, node)`, `Start(tree, node)`, `Length(tree, node)` | Its characters, how many stand before it, and how many it has. |
| `Int(tree, node, x)`, `Real(tree, node, x)` | The node as a number. FALSE, and `x` as it was, if it is none or too large. |
| `Line(tree, node)`, `Column(tree, node)` | Its place, for a message of yours. |
| `Size(tree)` | How many nodes there are. |

**`Is` and `Find` end the program for a name that no node of the grammar can have.** So a typing mistake cannot quietly be FALSE. `None` is no node: test the
result of `First`, `Next` and `Find` before you use it, or the program ends too.

[examples/calc](examples/calc) is a calculator that walks a tree.

## One procedure for each rule

Keep the parts that you need, and say after `->` what the rule goes to. This program reads the same lines as the first one, and refuses a
name that is there twice:

```oberon
MODULE Main;
(* The same lines, with a procedure for the rule. It refuses a name that is there twice. *)
IMPORT Console := IO.Console, Peg, Settings;

CONST
  Format = """
    File <- Line*
    Line <- name:[a-z]+ ' = ' value:[^\n]* '\n'   -> Add
    """::raw;

TYPE Import = RECORD (Peg.State) all: Settings.List END;

PROCEDURE Add(VAR s: Peg.State; VAR m: Peg.Match);
VAR x, old: Settings.Item; i: INTEGER;
BEGIN
  Peg.GetText(m, "name", x.name); Peg.GetText(m, "value", x.value);
  CASE s OF Import:
    FOR i := 0 TO Settings.Count(s.all) - 1 DO
      Settings.Get(s.all, i, old); IF old.name = x.name THEN Peg.Refuse(m, "name", x.name + " is here twice") END
    END;
    IF Peg.Good(m) & ~Settings.Append(s.all, x) THEN Peg.Refuse(m, "", "no memory") END
  END
END Add;

PROCEDURE Show(text: STRING);
VAR r: Peg.Reader; s: Import; x: Settings.Item; problem: STRING; i, ignored: INTEGER;
BEGIN
  Peg.Prepare(r, Format); Peg.On(r, "Add", Add);
  DEFER Settings.Close(s.all);
  IF Peg.Read(r, text, s, problem) THEN
    FOR i := 0 TO Settings.Count(s.all) - 1 DO
      Settings.Get(s.all, i, x); ignored := Console.PrintLine(x.name + " is " + x.value)
    END
  ELSE ignored := Console.PrintLine(problem) END
END Show;

PROCEDURE main(): INTEGER;
BEGIN
  Show("host = localhost\nport = 8080\n");
  Show("host = localhost\nport: 8080\n");
  Show("port = 8080\nport = 9090\n")
RETURN 0 END main;

END Main.
```

It prints:

```text
host is localhost
port is 8080
2:5: expected [a-z] or " = "
2:1: port is here twice
```

- **Actions run only after the whole text has matched.** A text that does not match runs none. Then inner rules run before outer ones,
  otherwise in the order of the text.
- **Your own data** is a record that extends `Peg.State`. Each action gets it, and reaches its fields with `CASE s OF Import: ... END`.
- **After a refusal the actions before it have run.** Throw the record away, and store nothing elsewhere before `Read` gives TRUE.
- **A name after `->` is only a name.** It can be written like a record type, `-> Readings.Item`, but this library cannot fill a record by
  itself: name a procedure for it with `Peg.On`, as for any other.
  Oberon has no literal `::peg`.

| Call | What it does |
|---|---|
| `Prepare(reader, source)` | Begin a reader with the text of a grammar. |
| `PrepareCompiled(reader, grammar)` | The same with a grammar from `Compile`. |
| `On(reader, name, action)` | Say which procedure a name after `->` means. |
| `GoesTo(grammar, name)` | Whether some rule goes to this name. |
| `Read(reader, text, state, problem)` | Read a whole text and run the actions. |
| `Outcome(state)` | What the last `Read` came to, see [Errors](#errors). |

In an action:

| Call | What it does |
|---|---|
| `GetText(m, name, x)`, `GetInt(m, name, x)`, `GetReal(m, name, x)` | A kept part, **the first one** if there are several of this name. If it is absent, `x` stays as it was. If it is no such number, the text is refused. |
| `Has(m, name)` | Whether the part is there. |
| `Matched(m)` | All characters of the rule, for example for a check sum. |
| `Refuse(m, name, why)` | Refuse the text with your words, at the place of that part. An empty name means the place of the rule. |
| `Good(m)` | FALSE after a refusal, also one by a `Get`. |

**Several parts of one name, and parts of an inner rule.** A `Get` reaches only the first `tag` of `(' #' tag:[a-z]+)*`, and only parts that
the rule itself keeps. For both, give the inner part a rule of its own with an arrow. It runs first and leaves its value in your record:

```oberon
CONST
  Format = """
    Book  <- Entry*
    Entry <- day:[0-9\-]+ ' ' name:[A-Za-z]+ Tag* '\n'   -> AddEntry
    Tag   <- ' #' word:[a-z]+                            -> AddTag
    """::raw;

TYPE Book = RECORD (Peg.State) tags, shown: STRING END;

PROCEDURE AddTag(VAR s: Peg.State; VAR m: Peg.Match);
VAR word: STRING;
BEGIN
  Peg.GetText(m, "word", word);
  CASE s OF Book: s.tags := s.tags + " " + word END
END AddTag;

PROCEDURE AddEntry(VAR s: Peg.State; VAR m: Peg.Match);
VAR day, name: STRING;
BEGIN
  Peg.GetText(m, "day", day); Peg.GetText(m, "name", name);
  CASE s OF Book:
    s.shown := s.shown + day + " " + name + ":" + s.tags + "\n";
    s.tags := ""   (* otherwise the next entry has them too *)
  END
END AddEntry;
```

For an entry with the tags `#home #fixed` and one without any it prints:

```text
2026-12-30 Rent: home fixed
2026-12-31 Coffee:
```

- **A value in your record stays until you change it.** So the outer action sets `tags` back. Without that line the second entry has the tags of
  the first one, and nothing says so. The same holds for any inner rule that can be absent.
- **A `Get` for a part that this rule can never keep ends the reading** and names the rule that keeps it, see [Errors](#errors). If one
  procedure serves several rules, ask `Has` first: it is FALSE for a part that only another rule keeps.

[examples/weather](examples/weather) shows the same with a longer format.

**Numbers.** `GetInt` and `Int` take digits with or without a sign, up to 64 bits. `GetReal` and `Real` take `-3.5`, `.5`, `5.`, `+2` and
`1.5e-7` with any number of digits, and give the nearest REAL. A number too small for a REAL becomes 0, one too large is refused.

`Open`, `Go`, `Here`, `Refusal` and the type `Parser` are there for code that a compiler could write. You do not need them.

## Errors

**A wrong text.** The message names the furthest place that the parser reached and what could have stood there. It stops at the first
mistake.

```text
2:5: expected [a-z] or " = "
3:13: there is no such time
3:37: speed: "99999999999999999999" is not a whole number in the range of 64 bits
```

The furthest place is usually the mistake, but not always: a missing closing quote is reported where the text ends.

**A wrong grammar.** Each message says what to do. Besides wrong notation these are refused: a rule that is missing, unused or there twice,
a rule that begins with itself, a repetition of something that can match nothing, and a choice that is never reached.

```text
2:9: there is no rule name
1:8: the rule Sum begins with itself, so it would never end. Write a repetition, such as Sum <- Term ('+' Term)*
1:12: this choice is never reached, because one before it already takes its beginning
```

Not every choice that is never reached can be found. `Year / FullDate` passes, although a year begins each full date. Try your grammar
with real texts.

**A mistake in the program.** `Read` names it without line and column, because it does not lie in the text:

```text
the grammar, 1:9: there is no rule nme
Peg.On names Tkae, but the grammar never goes to it
the grammar goes to Take, but Peg.On never named a procedure for it
Peg.GetText asks for nmae, but the grammar keeps nothing under that name
Peg.GetText asks for w in the rule L, but the rule V keeps it
```

`Has`, `Refuse`, `Is` and `Find` have no place for words. For such a name they end the program.

**To tell the two apart** ask `Outcome` after `Read`:

| `Outcome(state)` | What is wrong |
|---|---|
| `Ok` | Nothing. |
| `NoMatch`, `Refused` | The text: it does not match, or an action refused it. Show `problem` to the person who wrote it. |
| `BadProgram`, `BadGrammar`, `TooLarge`, `NoGrammar` | The program. No other text would help. |
| `TooMuchWork`, `TooDeep`, `TooLong`, `NoMemory` | A limit was reached. |

Ask `Status(tree)` if you walk the tree after `Parse`, and `Outcome(state)` if your procedures ran with `Read`. The numbers are the same, but
`Refused` and `BadProgram` come from `Outcome` only.

## Limits

| What | Limit | Then |
|---|---|---|
| Work | 1,000 steps for each character and 1,000,000 more, twice that if the text does not match | `TooMuchWork` |
| Rules open at the same time | `UsualOpen`, 4,096, and with `ParseWithin` up to `MostOpen`, 65,535. 0 or less allows none | `TooDeep` |
| Text | `MostText`, 1,000,000,000 characters | `TooLong` |
| Memory | what the heap gives | `NoMemory` while parsing. **Without memory for the finished tree, or for `Compile` and `Prepare`, the program ends** |
| Grammar | 32,768 characters, 1,000 rules, 100 parentheses inside each other | `TooLarge` |

**Some grammars are refused for texts that they describe.** In `A <- '(' A ')' 'x' / '(' A ')' 'y' / 'a'` each further parenthesis can
double the work, because the inside is read again for the second choice. Write the common beginning once: `A <- '(' A ')' ('x' / 'y') / 'a'`.

[LIMITS.md](LIMITS.md) has every limit with its reason.

## What it does not do

- It reads no file and no stream: the whole text must be one STRING.
- It does not write the format back.
- It does not go on after a mistake to find more of them.
- An action cannot influence how the text is matched.
- There is no left recursion, no count such as "three times", and no match without regard to upper and lower case.
- It needs a heap: it does not work with `--heap none`.
- Nobody has measured its speed or memory, so there is no promise about them.

## Tests

They are not in the package. Take the repository, run `gritpack sync` once, then `./test.sh`. It runs all tests and examples with both heaps,
plain and optimized. `test/Peg/Reader.ob` tests `src/Peg/Reader.ob`, and so on. `test/` is a project of its own that uses the package.

## Licence

MIT, see [LICENSE](LICENSE).
