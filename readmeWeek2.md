GhostTrain's
The Problem in short :- Flatland makes every train exactly one cell long. That keeps the model simple although that is useful it removes behaviour that matters on a real railway. So based on the Topic #3: Requests which we can kinda summarize it to
    1. Giving a Formal definition of trains that cover serveral cells
    2. ASP Encoding for trains of d/t lengths
    3. Validator
    4. (if possible Optimiazation with Priority..relating to topic #1) Study of how train length interacts with compressed edges.
With Lengthy train some of the flatland implmentation get suspended or changes for example
    * A switch is free as soon as a train's head moves off it but in real tarin standing at a platform still blocks the swtich behind it.
    * A following train can enter the cell directly behind the head. A real follower has to wait untill the leader's tail has been cleared./
    * A siding holds one train per cell, so now how many real trains fit on a siding depends on how long that train is/are.

There were multiple existing models..
 Such as
  Rigid multi-cell agents - It takes a large agent as a fixed block of cell, meaning the shape doesn't bend around a curve so from the class dicussion of what happens when a train that is lengthy would it hit/itself in a curve or how does it react. 
  CCBS - use a circle like in such a way that (train) -> and another going in parallel <- (train). If the circle big enough to cover a train also possibly covers a train on the opposite track, which 2 trains on parrallel tracks collide in the model but not in reality given that there enough space between the tracks which is the assumption in this projects.
  K-robust MAPF - It keeps cells behind a train blocked for a number of time steps. What it means for the tail is, its only implied by time. What this models lacked was as the head arrives its destination the protected cells free up one per step meaning that the length collapse when a train stops so not realistic but a good concpet there to take.
  Lenght-preserving train models - Uses resurces and confilict based system and were test at most 10 trains. tTher implmentaiton ddoesn't have flatland's transition map's hence requires building a new env't which is not ideal.

  The Idea: Head - a real head wagon, Tail - a real tail wagon, Ghost wagons- in between. A train with a lenght of L, is its Head + L-1 cells the head most recently passed through. 
  Head Path. h(T,j) and we have a move counter k(T,t) and Occupancy - At a certain time t, train T occupies the cell h(T,j) for K-L+1 <=J <=k. the cell J=k then its the head, J = K-L+1 is the tail and whatever is in between would be the ghost wagon and J<0 means the wagon is not on the map yet.

Proposed Solution
 - If the tail and ghost wagon followed the head by L-1 time steps, similar problem arises from K-robust model suffered where the train collabse so best solution is to count move rather than time steps meaning using the cell its self as a resources that the train occupies hence waiting changes nothing in the swtichs behind the train. 
 - The head is the only decision making wagons(Possibly in the future also tails can make decision if time is avaliable) the search becomes easier rather than having each wagons make decisions which increase the complexity of search space and also from the head to the tail the decision have to agree so having the head be the only decsion making wagons make it efficient 
 Implmentation
    ghost.lp - model
    ghost-flatland.lp z translator
    Tools/run-eviddence_trail_number(like a version thing) - report on the current results
    Validator - vaildates the model based on the given example.
For week 3
    * Task
        * Fixing Grounding bottlenecks- the grounding program grew with at least square of the horizon, for a rule to just show the ghost wagons so finding better optimization even questioning if the ghost'n is also necessary
        incremental solving where the horizon no longer has to be guessed and cutting of cells that the trains cannot use
For week 4
 *Task 
    * Reverssal at dead ends 
    * Possibly work on self-collsion effect in a curve