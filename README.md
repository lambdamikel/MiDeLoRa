# MiDeLoRa
Michael's Description Logic Reasoner Framework 

#### Project Page: [www.michael-wessel.info/thesis.html](https://www.michael-wessel.info/thesis.html#midelora-michael-s-description-logic-reasoner-framework)

## About

Another piece of Common Lisp & CLIM (Common Lisp Interface Manager)
legacy software from my quarter century-old Lisp archive :-) It still
works flawlessly in 2021. Tested with LispWorks 6.1 & CLIM, on Ubuntu
Xenial, 32bit Motif port. Not sure about Windows. MiDeLoRa was
written between 2003 and 2005. 

Note that CLIM is not required, but if you have it, it will give you
some additional graphical tools, i.e., a taxonomy browser and ABox
visualizer. See `(require "clim")` in the `midelora-sysdcl.lisp`. 

MiDeLoRa is a framework and *DSL* (= *Domain Specific Language*, aka
*a set of Common Lisp macros* ;-)) for constructing Description Logic
Reasoners.  It also comes with a number of reasoners for standard DLs
(see `ls alc*` files in the
[`./src/midelora/prover/`](./src/midelora/prover/)
subdirectory). MiDeLoRa was part of my PhD thesis work.

Here is [a short paper detailing the main ideas behind
MiDeLoRa](http://citeseerx.ist.psu.edu/viewdoc/summary?doi=10.1.1.144.6295).
Full details can be found in my [PhD
thesis from 2005.](http://tubdok.tub.tuhh.de/handle/11420/834) 

How does the DSL, uhmm Common Lisp maro language look like?  Here is
an example of a prototypical ALCH DL prover, written in MiDeLoRa's 
DSL:

```
(define-prover ((abox-sat alch abox))
  (:init 

   (cond ((zerop (1- (no-of-nodes abox)))

          (loop-over-abox-nodes (node abox)
            (register-label-is-stable abox node))

          (with-strategy (+strategy+)
            (start-main)))

         (t 

          (perform (initial-abox-saturation)
            (:body
             (with-strategy (+abox-saturation-strategy+)
               (loop-over-abox-nodes (node abox)
                 (register-label-is-stable abox node))
               (perform (model-merging)
                 (:body
                  (start-main)))))))))

  (:main 
   (perform (deterministic-expansion)
     (:body 
      (if clashes 
          (handle-clashes)
        (perform (or-expansion)
          (:positive 
           (if clashes 
               (handle-clashes)           
             (restart-main)))
          (:negative 
           (perform (make-models-for-nodes)
             (:body 
              (perform (some-expansion)
                (:positive
                 (if clashes
                     (handle-clashes)
                   (perform (model-merging :node new-node)
                     (:body 
                      (next-round)))))
                (:negative 
                 (perform (make-models-for-old-nodes)
                   (:body 
                    (success)))))))))))))

  (:success    
   (completion-found)))
``` 

I would consider MiDeLoRa a *partial success* only. One of the ideas
behind it was to make it *fully object-oriented*, i.e., *everything*
was a CLOS instance: Tableaux nodes and edges, node and edge labels -
everything. The memory (heap) footprint was rather large. Given that
these (large) CLOS objects were destructively modified during the
Tableaux expansion / reasoning process, which sometimes required
backtracking, a *rollback history* of each Tableaux operations needed
to be kept. In case backtracking was required, this history was then 
used to revert and undo the operations and restore the object to
its previous state. A very expensive way of implementing backtracking
search. 

Nevertheless, it was an idea worth pursuing, and although
MiDeLoRa-defined DL reasoners were not nearly as fast as other
contenders of that time (Racer, Fact, ...) that used purely functional
and hence more light-weight data structures not requiring rollback
during backtracking, it was nevertheless fast enough to be used in
practical Description Logic ontology applications. For example, it was
used in [DLMAPS](https://github.com/lambdamikel/DLMAPS). It was also
possible to run the LUBM Benchmark with MiDeLoRa. See `(test 1)` here.
Moreover, in comparison to other reasoners of that time period,
MiDeLoRa did not have quite as many optimization techniques
implemented, and the ones implemented were the most basic ones
(semantic branching, dependency-directed backjumping, basic model
caching and merging, memoization & caching, ...). 

Back in these days, I was a big believer in CLOS and object-oriented +
functional programming in Common Lisp. Inspired by [the infamous
"Design Patterns" book from Gamma, Helm, Johnson,
Vlissides](https://www.amazon.com/Design-Patterns-Elements-Reusable-Object-Oriented/dp/0201633612#reader_0201633612),
and specifically by Chapter 2: "A Case Study: Designing a Document
Editor", where they take the object-oriented approach to the extreme
and represent even a single character as a class instance in the
"Lexi" document editor, I wanted to try the same approach for
realizing a DL reasoner. Specifically, the "Undo" history used for
"Lexi" was something needed for the backtracking. I had implemented
something similar previously, for [my object-oriented graphical editor
GenEd](https://github.com/lambdamikel/GenEd).

## Papers 

My [PhD thesis](http://tubdok.tub.tuhh.de/handle/11420/834) and [the book 
published by Logos](https://www.logos-verlag.de/cgi-bin/engbuchmid?isbn=2162&lng=deu&id=)
describe MiDeLoRa in detail. 

## Usage / Loading

Adjust the logical pathname translations in `midelora-sysdcl.lisp` to
match your environment. Then, simply do a load. To get started, try

```
(in-package :prover)
(sat? (and c d (some r e) (all r (not e))))
(test 1)
```

Enjoy! 

## MiDeLoRa on a Symbolics Lisp Machine (2026)

![MiDeLoRa on Genera 8.3: the example from above, number restrictions (ALCHN), and the two queries that the bug fixes below put right](pics/midelora-genera-1.png)

Twenty years later, MiDeLoRa's provers run on a Symbolics Lisp machine: Genera
8.3 on a Symbolics XL1200, here the
[Symbolics XL1200 core](https://github.com/MiSTer-devel/Symbolics-XL1200_MiSTer)
for the MiSTer FPGA. The provers ALCH, ALCHF, ALCHN and ALCHF-RPLUS work, for
concepts and ABoxes, with the KRSS interface. The query provers, nRQL and the
CLIM tools are not loaded yet, so `(test 1)` doesn't run yet.

![ALCHF-RPLUS with a transitive role and a feature, and an ABox with a role hierarchy and an at-most restriction (ALCHN)](pics/midelora-genera-2.png)

What Genera needed, in short:

- A loader (`src/midelora/midelora-genera-sysdcl.lisp`) that reads the system
  definitions of `midelora-sysdcl.lisp` and compiles each file in a process
  with a big stack.
- Smaller stack frames: the Ivory processor allows 96 words per frame, and a
  prover generated by `define-prover` is one deeply nested function. Its init
  and main code now go into functions of their own that return their values
  directly.
- A work-around for a Genera compiler bug with recursive local functions.
- Allegro's behaviour in three places where Genera follows the standard more
  strictly or chose differently: keyword arguments to methods with `&rest` but no
  `&key`, structure slots without an initform (`NIL`, not unbound), and
  `vector-pop`.

All changes are behind `#+genera` or in the Genera loader, except four fixes
for portability bugs that Genera exposed. [GENERA.md](GENERA.md) has the
details.

To run it:

1. Give Genera a network address and log in at its console with
   `Login Lisp-Machine`, then `Start GC :Ephemeral Yes :Dynamic No`.
2. Put MiDeLoRa on the machine. Either restore its distribution from
   [Symbolics-XL1200-Programs](https://github.com/lambdamikel/Symbolics-XL1200-Programs),
   which puts the sources and the compiled files in `SYS:CONTRIBUTED;MIDELORA;`,
   or copy the sources from the PC with `src/midelora/genera-upload.sh <address>`,
   which puts them in `>lispm>midelora>`.
3. In a Lisp Listener:
   ```
   Load File SYS:CONTRIBUTED;MIDELORA;MIDELORA-GENERA-SYSDCL.LISP
   (fcl-user::load-midelora :to "prover;abox-queries3")
   (in-package :prover)
   (sat? (and c d (some r e) (all r (not e))))
   ```
   (or `Load File XL1200:>lispm>midelora>midelora-genera-sysdcl.lisp` after
   `genera-upload.sh`). After `genera-upload.sh`, the first load compiles the
   files (each prover takes about twenty minutes) and needs more memory than
   Genera frees without its dynamic garbage collector: when the machine runs
   out, reboot and load again, and the loader goes on where it stopped.

The loader takes MiDeLoRa's directory from its own, so MiDeLoRa can be anywhere.

The port was done with Claude Code (Claude Opus 5.5), which drove the machine
over the network: typing at the Listener, reading screenshots, and fixing what
came up.

## Bug Fixes (2026)

Testing the provers on the Lisp machine, and DLMAPS, which contains them,
turned up four bugs in the reasoner itself. They are in the original code, so
Allegro and LispWorks behave the same:

- **ALCHN lost the clashes of its at-least rule.** The rule creates the
  successor of an `(at-least n r)` and puts the qualifications of the node's
  `all`s on it. A clash found there was registered, but ALCHN then went on to
  the next round, which starts without clashes; the other provers with number
  restrictions check `clashes` at this point. So
  `(sat? (and (at-least 2 r) (all r a) (all r (not a))))` was `T`. With
  `(at-least 1 r)` the answer was right, because that becomes `(some r top)`,
  and the some-rule checks. Both ALCHN provers in `prover/alchn-prover.lisp` now
  check.
- **The language didn't grow with the queries.** The concept store computes its
  language, which selects the prover, when it is prepared. `sat?` and
  `subsumes?` parse the query concept without invalidating the store, to keep
  the caches, so a query that brought in a new constructor kept the old
  language. After `(sat? (and c d (some r e) (all r (not e))))` the language
  was ALCH, and `(sat? (and (some r a) (some r (not a)) (at-most 1 r)))` ran
  ALCH's prover, which ignores the `at-most`, and said `T`; after a
  `full-reset` it said `NIL`. `get-language` (`prover/syntax9.lisp`) now
  recomputes the language when a concept has constructors that the store
  hasn't seen, and keeps the caches.
- **Qualified number restrictions got in.** MiDeLoRa implements N, but not Q,
  and the language computation means to stop with "To be implemented" for
  qualified number restrictions such as `(at-most 1 r c)`. They were tagged
  `at-least` and `at-most`, though, where it looks for `qualified-at-least` and
  `qualified-at-most`, so a prover without Q ran:
  `(sat? (and (some r (and c d)) (some r (and c (not d))) (at-most 1 r c)))`
  was `T`, because ALCH ignores the `at-most`. The tags are fixed, and the
  parser now refuses qualified number restrictions with
  "QUALIFIED-NUMBER-RESTRICTIONS: To be implemented!", so that they don't get
  into the concept store, whichever prover would run. `(at-least 1 r c)` and
  `(at-most 0 r c)` are still fine: they are `(some r c)` and
  `(all r (not c))`.
- **A changed ABox stayed "ready for retrieval".** Retrieval prepares the ABox
  once (`prepare-abox-for-querying-and-sat-p`, `prover/abox-queries3.lisp`) and
  then skips that while `ready-for-retrieval` is set. A new assertion resets
  the ABox's `prepared-p` and its satisfiability (`reset-sat-status`,
  `prover/abox9.lisp`), but not that flag, so the next retrieval ran on an
  unprepared ABox and stopped with "ABox ... is not prepared!". In DLMAPS this
  happened when Close Roles, which adds number restrictions to every map
  object, came after a query. `reset-sat-status` now clears the flag too.
