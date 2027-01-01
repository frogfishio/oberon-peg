# Limits

What a program notices of them is in the README under "Limits". This page gives the reason for each number that stands in the code, and
for what the library leaves out.

# Work, memory and messages

### work
- Value: 1000, 1000000
- Why: a grammar can take exponential time when two choices begin with the same rule. To remember every result would prevent that, but it
  needs memory for each rule at each character, also for the many texts that are harmless. So each step is counted, and a parse stops after
  1,000 steps for each character and 1,000,000 more. The two numbers are chosen, not derived. All formats in the tests stay within them.
- At the limit: FALSE, and `TooMuchWork`. `ParseWithin` takes a number of yours. A text that does not match is read twice, the second time
  for the message, so it can take twice the steps. What it costs to write down the expected things for the message is not counted.

### memory
- Why: the nodes of a running parse lie in a list that can say that it did not grow. The finished tree is one BYTES, which can be copied
  and never has to be freed. But BYTES cannot say that there is no room: the program ends. The same holds for every STRING.
- At the limit: FALSE and `NoMemory` during the parse, and the program goes on. **Without room for the finished tree it ends** with
  `arena exhausted`. Both are tested with the arena only, not with the native heap. The arrays of fixed length that `Compile`, `Explain` and
  `Prepare` work in lie on the heap too. A heap of 1 MB is not enough for them, and the program ends there in the same way.

### white-space-in-messages
- Why: **a message leaves out a small rule that can match nothing and keeps nothing**, such as `space <- [ \t]*`. Otherwise nearly every
  message would say `expected [ \t]` too. The price: if you forgot that white space is allowed or missing there, the message does not say
  it. A rule that gives a node or keeps a part is never left out in this way.
- At the limit: nothing happens.

### length-of-a-quoted-part
- Value: 40
- Why: `GetInt` and `GetReal` repeat the part that is no number. It can come from a stranger and be a megabyte long.
- At the limit: the message says `this` in place of the text.

# Sizes

## open-rules
- Value: 4096, 65535
- Why: the matcher keeps its own stack on the heap, so a deep text cannot overflow the stack of the program. But your own walk through the
  tree usually calls itself for each level, and 4,096 protects that. A node has two bytes for its depth, hence 65,535 as the most that
  `ParseWithin` can allow.
- At the limit: FALSE, and `TooDeep`. An `open` above 65,535 counts as 65,535, and with 0 or less no text can be read.

## length-of-a-text
- Value: 1000000000
- Why: a node has four bytes for each place in the text, which would reach 4,294,967,295. This is a round number below it. No text of this
  length was tried.
- At the limit: FALSE, and `TooLong`.

## size-of-a-grammar
- Value: 32768, 8192, 1000, 2000, 100, 64, 256, 27578
- Why: the reader of grammars works in arrays of fixed length, so that the compiler can run it for a literal `::peg`, which does not exist. They hold 32,768
  characters, 8,192 parts, 1,000 rules, 2,000 kept parts, 64 names after arrows and 256 ranges in one set. 100 parentheses may be open
  inside each other, because the reader calls itself for each. The largest real grammar in the tests has 14 rules. The numbers are chosen, not
  derived. 27,578 is the most instructions that come of them.
- At the limit: `TooLarge`, and `Explain` says which one it was.

## arrows-of-a-rule
- Value: 2
- Why: the first arrow may go to a record and the second to a procedure that checks it. This is what such a literal would need, and the table
  of a grammar has two bytes for it.
- At the limit: `BadGrammar`.

## expected-things
- Value: 8
- Why: a message is one line for a person. At a place where many choices begin, all of them would fill the screen.
- At the limit: the line ends with `or something else`.

## fixed-by-the-formats
- Value: 2, 3, 4, 6, 7, 8, 9, 10, 11, 13, 16, 32, 127, 128, 255, 256, 55295, 55296, 57344, 1114111, 922337203685477580, 9223372036854775806,
  9223372036854775807
- Why: these are ASCII, Unicode, the size of a byte and of an INTEGER, and the layout of the table of a grammar. With any other number the
  result is wrong. 9,223,372,036,854,775,806 stands for the smallest INTEGER, which the source writes as `-9223372036854775807 - 1`.
- At the limit: `\u{...}` with more than 6 digits, or for no character, gives `BadGrammar`. A whole number beyond 64 bits is refused.

## blocks-for-copying
- Value: 255, 256, 4096
- Why: each time something is added to the finished tree, it first needs a piece of its own on the heap. So the nodes go in by blocks of 256,
  which are 4,096 bytes. Counted for a list of 25,600 nodes, the whole program made 203 allocations, and 25,711 with the nodes added one by one.
- At the limit: nothing happens. The block is handed over and the next one begins.
