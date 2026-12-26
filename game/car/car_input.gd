class_name CarInput
extends RefCounted
## What a driver (human or AI) wants this tick. The car never reads the keyboard itself.
var throttle := 0.0     ## 0..1
var brake := 0.0        ## 0..1, reverses once stopped
var steer := 0.0        ## -1 left .. 1 right, already smoothed for humans by DriverInput
var handbrake := false  ## with steering: starts a drift. Without: just stops the rear wheels
var nitro := false
var gadget := false     ## edge-triggered by the car
