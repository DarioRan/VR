class_name WarpRoom
extends Room
## A room whose stride gain depends on where you stand on the real floor.
## Owner: B (Narmeen). Prototype, see warp_test.tscn.
##
## Room (and StrideScaler) use one gain per room: virtual = gain * physical.
## Here the gain along z changes along the floor, so the room can stretch one
## part of the real floor (long strides) and squeeze another (short strides):
##   virtual z = integral of gain(z) dz, from the door line (z = 0) to z.
## Every room maps z = 0 to z = 0, so a door on that line sits at the same real
## spot in every room. x uses one gain (gain_x), like a normal room.
##
## The mapping only depends on where you stand, so nothing drifts and nothing
## jumps: walking back to a spot puts you back at the same place in the room.
## Rotation is never changed.

## Gain along x (one value for the whole room).
@export var gain_x: float = 1.0
## Gain along z, as points (real z in metres, gain). +z is south.
## Between points the gain changes linearly; past the ends it stays constant.
## Example: [(0, 2), (1.25, 1)] = gain 2 at the door line, slowing to 1 at
## the south edge.
@export var z_gains: PackedVector2Array = PackedVector2Array([Vector2(0.0, 1.0)])


## Real head position (play-area space) -> position in this room (play-area
## space, before the origin is placed). y is unchanged.
func warp(p: Vector3) -> Vector3:
	return Vector3(gain_x * p.x, p.y, warp_z(p.z))


## Gain right now at this real position (shown on the debug HUD).
func local_gain(p: Vector3) -> Vector2:
	return Vector2(gain_x, gain_at(p.z))


func gain_at(z: float) -> float:
	var k := z_gains
	if k.is_empty():
		return 1.0
	if z <= k[0].x:
		return k[0].y
	for i in range(1, k.size()):
		if z <= k[i].x:
			var t := (z - k[i - 1].x) / maxf(k[i].x - k[i - 1].x, 0.0001)
			return lerpf(k[i - 1].y, k[i].y, t)
	return k[k.size() - 1].y


## Integral of gain from 0 to z. The gain is piecewise linear, so the
## trapezoid rule between the break points is exact.
func warp_z(z: float) -> float:
	if is_zero_approx(z):
		return 0.0
	var a := minf(0.0, z)
	var b := maxf(0.0, z)
	var cuts: Array[float] = [a]
	for knot in z_gains:
		if knot.x > a and knot.x < b:
			cuts.append(knot.x)
	cuts.append(b)
	var sum := 0.0
	for i in range(1, cuts.size()):
		sum += (cuts[i] - cuts[i - 1]) * 0.5 * (gain_at(cuts[i - 1]) + gain_at(cuts[i]))
	return sum if z > 0.0 else -sum
