class_name CarInput
extends RefCounted
## What a driver (human or AI) wants this tick.
var throttle := 0.0     ## 0..1
var brake := 0.0        ## 0..1, reverses once stopped
var steer := 0.0        ## -1 left .. 1 right
var handbrake := false
var nitro := false
var gadget := false     ## edge-triggered by the car
