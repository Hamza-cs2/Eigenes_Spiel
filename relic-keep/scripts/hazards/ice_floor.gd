class_name IceFloor
extends IcePatch
## R4: permanent slippery floor strip (Frozen Ramparts region hazard). Same mechanism as the boss's
## IcePatch (Player.ice_contacts -> accel/friction x ICE_MULT), but lifetime 0 = never melts.
## Origin = floor surface centre. `width_tiles` tells HazardPlacer how many floor tiles it needs.

@export var width_tiles := 3
