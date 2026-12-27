extends Resource

# Generated from the source footprints by tools/hubu/site_layout.py.
# For each planting: X, Y, Z, yaw, scale, variant. Edge strips store X1,Z1,X2,Z2.
@export var trees: PackedFloat32Array
@export var seats: PackedFloat32Array
@export var lamps: PackedFloat32Array
@export var streets: PackedFloat32Array
@export var borders: PackedFloat32Array
@export var entrances: PackedFloat32Array
@export var entrance_names: PackedStringArray

