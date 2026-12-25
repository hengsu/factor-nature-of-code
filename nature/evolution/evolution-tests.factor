USING: accessors arrays kernel math nature.evolution nature.vec
       sequences strings tools.test ;
IN: nature.evolution.tests

<PRIVATE

: (toy-pop) ( -- pop )
    "aaaa" 0.1 <individual>
    "bbbb" 0.9 <individual>
    "cccc" 0.5 <individual> 3array ;

PRIVATE>

! Fitness ordering and averages.
{ "bbbb" } [ (toy-pop) best-individual genes>> ] unit-test
{ "cccc" }
[ (toy-pop) sorted-population second genes>> ] unit-test
{ 0.5 } [ (toy-pop) average-fitness ] unit-test

! Selection returns a member of the population, and the
! same seed selects the same individual.
{ t }
[ (toy-pop) 42 roulette-select nip genes>>
  { "aaaa" "bbbb" "cccc" } member? ] unit-test
{ t }
[ (toy-pop) 42 roulette-select nip genes>>
  (toy-pop) 42 roulette-select nip genes>> = ] unit-test
{ "bbbb" }
[ (toy-pop) 200 42 tournament-select nip genes>> ]
unit-test

! Crossover and mutation preserve length and are
! deterministic for a fixed seed.
{ 8 } [ "aaaaaaaa" "bbbbbbbb" 42 crossover nip length ]
unit-test
{ t }
[ "aaaaaaaa" "bbbbbbbb" 42 crossover nip
  "aaaaaaaa" "bbbbbbbb" 42 crossover nip = ] unit-test
{ 18 }
[ "to be or not to be" 0.5 42 [ nip random-char ]
  mutate-genes nip length ] unit-test
{ t }
[ "to be or not to be" 0.5 42 [ nip random-char ]
  mutate-genes nip
  "to be or not to be" 0.5 42 [ nip random-char ]
  mutate-genes nip = ] unit-test
{ "to be or not to be" }
[ "to be or not to be" 0.0 42 [ nip random-char ]
  mutate-genes nip >string ] unit-test

! String fitness: exact match scores 1, no match scores 0.
{ 1.0 }
[ "to be or not to be" "to be or not to be" string-fitness ]
unit-test
{ 0.0 }
[ "xxxxxxxxxxxxxxxxxx" "to be or not to be"
  string-fitness ] unit-test

! Evolving the string: elitism keeps the best fitness
! non-decreasing, and it improves over the run.
{ 30 } [ 30 60 42 evolve-string length ] unit-test
{ t }
[ 30 60 42 evolve-string [ fitness>> ] map
  dup rest [ <= ] 2map [ ] all? ] unit-test
{ t }
[ 30 60 42 evolve-string dup last fitness>>
  swap first fitness>> > ] unit-test
{ t }
[ 10 40 42 evolve-string last best>>
  10 40 42 evolve-string last best>> = ] unit-test

! Rocket DNA and flight: path sampling, force magnitude,
! and a straight-up DNA that reaches the target area.
{ 41 }
[ 1 160 42 [ random-force ]
  [ 160 rocket-fitness ] make-population nip
  first genes>> length 160 = [ 41 ] [ 0 ] if ] unit-test
{ t }
[ 42 random-force nip vmag rocket-max-force <= ] unit-test
{ 41 }
[ 160 [ 0.0 -0.3 <vec> ] replicate
  160 simulate-rocket path>> length ] unit-test
! Straight up crashes into the obstacle: it stops below it.
{ t }
[ 160 [ 0.0 -0.3 <vec> ] replicate
  160 simulate-rocket crashed?>> ] unit-test
{ t }
[ 160 [ 0.0 -0.3 <vec> ] replicate
  160 simulate-rocket min-dist>> 150.0 > ] unit-test

! Rocket generations: best fitness non-decreasing with
! elitism, paths for every rocket, deterministic.
{ 6 } [ 6 24 160 42 evolve-rockets length ] unit-test
{ 24 }
[ 6 24 160 42 evolve-rockets first paths>> length ]
unit-test
{ t }
[ 6 24 160 42 evolve-rockets [ best>> ] map
  dup rest [ <= ] 2map [ ] all? ] unit-test
{ t }
[ 4 16 160 42 evolve-rockets last best>>
  4 16 160 42 evolve-rockets last best>> = ] unit-test
