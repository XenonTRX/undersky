class_name ShipInput
extends RefCounted
## What a pilot (human or AI) wants this tick. The ship reads it; it never reads the keyboard itself.
var throttle := 0.0            ## 0..1 of SHIP_SPEED, persistent
var steer := Vector2.ZERO      ## x: yaw right +, y: pitch up +, each -1..1
var roll := 0.0                ## -1..1, right +
var strafe := Vector2.ZERO     ## x right, y up, -1..1
var boost := false
var cruise := false            ## wants cruise engaged
var kill := false              ## engine kill: coast on momentum
var level := false             ## drift back to the shard's float altitude
var fire := false
var missile := false
var flare := false
var aim_point := Vector3.ZERO  ## world point guns converge on
var target_id := 0
