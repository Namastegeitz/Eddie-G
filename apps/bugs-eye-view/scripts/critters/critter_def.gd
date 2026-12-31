class_name CritterDef
extends Resource
## Run 4 phase 4: one original animal and the room it lives in. Written by
## tools/builders/critter_builder.gd; never edit the .tres files by hand.

@export var id: StringName
@export var display_name := ""
## One line for the name card (phase 5).
@export var blurb := ""
@export var level: StringName
@export var scene_path := ""
## Where it roams (a strip of wall, a floor gap, the air round a lamp, a tank).
@export var area := AABB()
## Out of the surface it lives on: +Z off the kitchen's back wall, +Y off a floor.
@export var normal := Vector3.UP
@export var home := Vector3.ZERO
## Favourite stops: it lingers there (rim points, warm spots, perches).
@export var spots := PackedVector3Array()
## Bolt holes as pairs: the way in, then the hidden spot inside.
@export var hides := PackedVector3Array()
## Places inside the area it never walks into (a pan handle, a vent grille).
@export var avoid: Array[AABB] = []
## Body length in world units (1 unit is about 2.5 cm).
@export var size := 4.0
@export var speed := 3.0
@export var bolt_speed := 12.0
## It comes for a look when you are this close...
@export var curious_radius := 20.0
## ...and backs off when you come closer than this.
@export var shy_radius := 5.0
## A person or pet this close sends it running.
@export var flee_radius := 22.0
## Level nodes it takes the place of on Medium and up (the tank's sphere fish).
@export var replaces := PackedStringArray()
