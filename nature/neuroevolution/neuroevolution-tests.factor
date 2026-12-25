USING: accessors arrays kernel math nature.evolution
       nature.neuroevolution nature.vec sequences tools.test ;
IN: nature.neuroevolution.tests

<PRIVATE

: (zero-genes) ( n -- genes ) <iota> [ drop 0.0 ] map ;

: (gaps) ( -- gaps ) 16 42 gap-centers ;

: (best-series) ( history -- seq ) [ best>> ] map ;

: (non-decreasing?) ( seq -- ? )
    dup rest [ <= ] 2all? ;

PRIVATE>

! Brain shapes: 4-8-1 has 8*5 + 9 genes, 4-8-2 has 8*5 + 18.
{ 49 } [ 4 1 brain-gene-count ] unit-test
{ 58 } [ 4 2 brain-gene-count ] unit-test
{ 8 } [ 49 (zero-genes) 4 1 genes>brain hidden-rows>> length ]
unit-test
{ 5 } [ 49 (zero-genes) 4 1 genes>brain hidden-rows>> first
        length ] unit-test
{ 1 } [ 49 (zero-genes) 4 1 genes>brain output-rows>> length ]
unit-test
{ 2 } [ 58 (zero-genes) 4 2 genes>brain output-rows>> length ]
unit-test
{ 1 } [ 49 (zero-genes) 4 1 genes>brain
        { 0.5 0.0 0.0 0.5 } brain-forward length ] unit-test
{ 2 } [ 58 (zero-genes) 4 2 genes>brain
        { 0.5 0.0 0.0 0.5 } brain-forward length ] unit-test
! Zero weights give the sigmoid midpoint.
{ 0.5 } [ 49 (zero-genes) 4 1 genes>brain
          { 0.5 0.0 0.0 0.5 } brain-forward first ] unit-test

! Mutation is deterministic and clamped.
{ t } [ 0.0 42 mutate-weight nip 0.0 42 mutate-weight nip = ]
unit-test
{ t } [ 2.9 42 mutate-weight nip 3.0 <= ] unit-test

! Pipe geometry and collision.
{ 640.0 } [ 0 0 pipe-x ] unit-test
{ 0 } [ 0 next-pipe ] unit-test
{ 0 } [ 0 pipes-passed ] unit-test
{ t } [ 10.0 0 173 210.0 bird-collides? ] unit-test
{ f } [ 210.0 0 173 210.0 bird-collides? ] unit-test
{ t } [ 400.0 0 173 210.0 bird-collides? ] unit-test
{ t } [ 5.0 0 0 210.0 bird-collides? ] unit-test
{ 4 } [ 210.0 0.0 0 (gaps) bird-inputs length ] unit-test

! A zero brain always flaps (output 0.5 is not > 0.5, so it
! never flaps) and falls to the floor quickly.
{ t } [ 49 (zero-genes) (gaps) 720 simulate-bird
        survived>> 100 < ] unit-test
{ 181 } [ 49 (zero-genes) (gaps) 720 simulate-bird
          path>> length ] unit-test

! Evolution: population size preserved, best fitness
! non-decreasing (elitism, fixed environment), and the
! final average beats the first generation's.
{ 20 } [ 20 30 600 42 evolve-birds length ] unit-test
{ 30 } [ 20 30 600 42 evolve-birds first paths>> length ]
unit-test
{ t } [ 20 30 600 42 evolve-birds (best-series)
        (non-decreasing?) ] unit-test
{ t } [ 20 30 600 42 evolve-birds dup last average>>
        swap first average>> > ] unit-test
{ t } [ 5 20 600 42 evolve-birds (best-series)
        5 20 600 42 evolve-birds (best-series) = ] unit-test

! Steering: shapes, determinism, improvement.
{ 41 } [ 58 (zero-genes) 160 simulate-steering path>> length ]
unit-test
{ t } [ 10 30 160 42 evolve-steering (best-series)
         (non-decreasing?) ] unit-test
{ t } [ 10 30 160 42 evolve-steering dup last best>>
         swap first best>> > ] unit-test
{ t } [ 5 20 160 42 evolve-steering (best-series)
        5 20 160 42 evolve-steering (best-series) = ] unit-test
