@tool
class_name LegacyZones
extends RefCounted
## The four locked sections of the cargo ship, in play order. Every zone is a stack of grid layers
## (one character = one S x S cell) sharing one ship-wide grid: x columns 0..15 span the beam
## (-16..16 m), rows count aft from the bow end of the hold (z = -100 + row * 2).
##
##   '#' solid          'C' corridor        'X' open hall / stairwell (no doors to corridors)
##   'K' tall machinery / cargo space       '.' grating walkway (railing towards 'O')
##   'O' open to the layer below            'v' crawl duct (parasite only)
##   '@' duct mouth (grille onto its one walkable neighbour)
##   lowercase: a room, type in `rooms`; joined to its neighbours by one door (auto or `doors`)
## A layer's walls rise to the floor of the next layer; cells under 'O' are open to the top.
## Cells of a neighbouring zone are detected automatically, both sides then build half walls.

## Zones the game builds and plays. 2 and 3 (accommodation, bridge) are kept here for later;
## raise to 4 to bring them back.
const PLAYABLE := 2
## The training deck played before the hold. It sits on its own level far below the hull (no other
## zone has floors at y -30), so it never meets the ship's grid; leaving it fades into zone 0.
const TUTORIAL := 4

const S := 2.0
const X0 := -16.0
const Z0 := -100.0
const T := 0.24

const ZONES := [
	# ------------------------------------------------------------------ 0: cargo hold
	{
		name = "hold", row0 = 0,
		layers = [
			{y = -9.0, map = [
				"################",
				"#KKKKKKKKKKKKKK#",
				"#KKKKKKKKKKKKKKv",
				"vKKKKKKKKKKKKKKv",
				"@KKKKKKKKKKKKKKv",
				"vKKKKKKKKKKKKKKv",
				"vKKKKKKKKKKKKKK@",
				"vKKKKKKKKKKKKKKv",
				"vKKKKKKKKKKKKKKv",
				"vKKKKKKKKKKKKKKv",
				"vKKKKKKKKKKKKKKv",
				"vKKKKKKKKKKKKKKv",
				"@KKKKKKKKKKKKKKv",
				"vKKKKKKKKKKKKKKv",
				"vKKKKKKKKKKKKKKv",
				"vKKKKKKKKKKKKKKv",
				"vKKKKKKKKKKKKKK@",
				"vKKKKKKKKKKKKKKv",
				"vKKKKKKKKKKKKKKv",
				"vKKKKKKKKKKKKKKv",
				"@KKKKKKKKKKKKKKv",
				"#KKKKKKKKKKKKKK@",
				"#ppppp@vvvvvvvvv",
				"#ppppp##########",
				"################",
			]},
			{y = -4.5, h = 4.0, map = [
				"################",
				"#..............#",
				"#.OOOOOOOOOOOO.#",
				"#.OOOOOOOOOOOO.#",
				"#.OOOOOOOOOOOO.#",
				"#.OOOOOOOOOOOO.#",
				"#.OOOOOOOOOOOO.#",
				"#.OOOOOOOOOOOO.#",
				"#.OOOOOOOOOOOO.#",
				"#.OOOOOOOOOOOO.#",
				"#.OOOOOOOOOOOO.#",
				"#.OOOOOOOOOOOO.#",
				"#.OOOOOOOOOOOO.#",
				"#.OOOOOOOOOOOO.#",
				"#.OOOOOOOOOOOO.#",
				"#.OOOOOOOOOOOO.#",
				"#.OOOOOOOOOOOO.#",
				"#.OOOOOOOOOOOO.#",
				"#.OOOOOOOOOOOO.#",
				"#.OOOOOOOOOOOO.#",
				"#..............#",
				"#.wwww.sss.aaa.#",
				"#.wwww.sss.aaa.#",
				"#CCCCCCCCCCCCCC#",
				"#######C########",
			]},
		],
		rooms = {"p": "pumproom", "w": "workshop", "s": "paintstore", "a": "control"},
		mouths = {"0,6,22": Vector2i(-1, 0)},
		doors = {"w": [[1, Vector2i(3, 22), Vector2i(0, 1)]], "s": [[1, Vector2i(8, 21), Vector2i(0, -1)]],
			"a": [[1, Vector2i(12, 22), Vector2i(0, 1)]]},
		# layer, bottom cell, direction of climb, cells long
		stairs = [[0, Vector2i(13, 17), Vector2i(0, 1), 3]],
		console = [1, Vector2i(12, 21), Vector2i(0, -1)],
		spawn = [0, Vector2i(4, 2), 180.0, Vector2(1.0, 0.6)],
		crew = [
			{l = 0, c = Vector2i(8, 9), off = Vector2(-2.0, 0.0), yaw = 90.0, anim = "Interact", model = "deckhand"},
			{l = 0, c = Vector2i(12, 14), off = Vector2(-0.7, 0.0), yaw = 90.0, anim = "Fixing_Kneeling", model = "bosun"},
			{l = 1, c = Vector2i(1, 2), yaw = 0.0, anim = "Idle_Rail_Loop", model = "sailor_f",
				patrol = [Vector2i(1, 2), Vector2i(1, 19), Vector2i(7, 20), Vector2i(14, 20), Vector2i(14, 1), Vector2i(7, 1)]},
			{l = 1, c = Vector2i(3, 21), off = Vector2(0.0, -0.3), yaw = 0.0, anim = "Interact", model = "engineer"},
			{l = 1, c = Vector2i(12, 21), off = Vector2(-0.4, 0.4), yaw = 0.0, anim = "Idle_TalkingPhone_Loop", model = "officer"},
			# a knot of three on the open floor at the aft end of the hold
			{l = 0, c = Vector2i(6, 21), yaw = 0.0, anim = "Idle_TalkingPhone_Loop", model = "deckhand"},
			{l = 0, c = Vector2i(5, 21), off = Vector2(0.2, -0.9), yaw = -95.0, anim = "Idle_FoldArms_Loop", model = "engineer"},
			{l = 0, c = Vector2i(7, 20), off = Vector2(-0.4, 0.6), yaw = 110.0, anim = "Idle_Loop", model = "sailor_f"},
			# two in the cross aisle mid-hold
			{l = 0, c = Vector2i(10, 11), off = Vector2(0.0, 0.4), yaw = 153.0, anim = "Interact", model = "bosun"},
			{l = 0, c = Vector2i(9, 12), off = Vector2(0.6, -0.3), yaw = -63.0, anim = "Idle_FoldArms_Loop", model = "cook"},
			# the console is guarded: one more inside the control room, two flanking its door
			{l = 1, c = Vector2i(13, 21), off = Vector2(-0.3, 0.2), yaw = 150.0, anim = "Idle_FoldArms_Loop", model = "bosun"},
			{l = 1, c = Vector2i(11, 23), yaw = -90.0, anim = "Idle_Loop", model = "sailor_f"},
			{l = 1, c = Vector2i(13, 23), yaw = 90.0, anim = "Idle_TalkingPhone_Loop", model = "deckhand"},
			# a pair talking in the corridor by the workshop
			{l = 1, c = Vector2i(4, 23), off = Vector2(0.2, 0.0), yaw = -90.0, anim = "Idle_TalkingPhone_Loop", model = "officer"},
			{l = 1, c = Vector2i(5, 23), off = Vector2(0.6, 0.0), yaw = 90.0, anim = "Idle_Loop", model = "deckhand"},
		],
	},
	# ------------------------------------------------------------------ 1: engine room
	{
		name = "engine", row0 = 25,
		layers = [
			{y = -9.0, map = [
				"################",
				"#qqqq@KKKKKKKKK#",
				"#qqqqvKKKKKKKKK#",
				"#qqqq@KKKKKKKKK#",
				"#KKKKKKKKKKKKKK#",
				"@KKKKKKKKKKKKKK#",
				"vKKKKKKKKKKKKKK#",
				"vKKKKKKKKKKKKKK#",
				"vKKKKKKKKKKKKKK#",
				"vKKKKKKKKKKKKKK#",
				"vKKKKKKKKKKKKKK#",
				"vKKKKKKKKKKKKKK#",
				"@KKKKKKKKKKKKKK#",
				"#KKKKKKKKKKKKKK#",
				"#KKKKKKK###hhhh#",
				"#KKKKKKK@v@hhhh#",
				"#KKKKKKK###hhhh#",
				"################",
			]},
			{y = -4.5, h = 4.0, map = [
				"#######C########",
				"#cccc@CCC@wwwww#",
				"#ccccvCCCvwwwww#",
				"#cccc@CCC@wwwww#",
				"#CCCCCCCCCCCCCC#",
				"#.OOOOOOOOOOOO.#",
				"#.OOOOOOOOOOOO.#",
				"#.OOOOOOOOOOOO.#",
				"#..............#",
				"#.OOOOOOOOOOOO.#",
				"#.OOOOOOOOOOOO.#",
				"#.OOOOOOOOOOOO.#",
				"#.OOOOOOOOOOOO.#",
				"#..............#",
				"#ssss#eeeee##XX#",
				"#ssss@eeeee##XX#",
				"#ssss@eeeee#####",
				"################",
			]},
			{y = 0.0, h = 2.8, map = [
				"################",
				"################",
				"################",
				"################",
				"################",
				"################",
				"################",
				"################",
				"################",
				"################",
				"################",
				"################",
				"################",
				"#############OO#",
				"#############OO#",
				"#############OO#",
				"##############C#",
				"################",
			]},
		],
		rooms = {"q": "purifier", "h": "steering", "c": "changing", "w": "workshop", "s": "store", "e": "ecr"},
		mouths = {"0,5,1": Vector2i(-1, 0), "0,5,3": Vector2i(1, 0), "0,8,15": Vector2i(-1, 0), "0,10,15": Vector2i(1, 0), "1,5,1": Vector2i(-1, 0), "1,5,3": Vector2i(1, 0), "1,9,1": Vector2i(1, 0), "1,9,3": Vector2i(-1, 0), "1,5,15": Vector2i(-1, 0), "1,5,16": Vector2i(1, 0)},
		doors = {"e": [[1, Vector2i(8, 14), Vector2i(0, -1)]], "s": [[1, Vector2i(2, 14), Vector2i(0, -1)]],
			"w": [[1, Vector2i(12, 3), Vector2i(0, 1)]], "c": [[1, Vector2i(2, 3), Vector2i(0, 1)]],
			"q": [[0, Vector2i(2, 3), Vector2i(0, 1)]], "h": [[0, Vector2i(12, 14), Vector2i(0, -1)]]},
		stairs = [[0, Vector2i(2, 7), Vector2i(0, -1), 3], [0, Vector2i(13, 10), Vector2i(0, 1), 3], [1, Vector2i(14, 13), Vector2i(0, 1), 3]],
		windows = [[1, Vector2i(6, 14), Vector2i(0, -1)], [1, Vector2i(7, 14), Vector2i(0, -1)], [1, Vector2i(9, 14), Vector2i(0, -1)], [1, Vector2i(10, 14), Vector2i(0, -1)]],
		console = [1, Vector2i(8, 16), Vector2i(0, 1)],
		entry = [1, Vector2i(7, 0), Vector2i(0, -1)],
		spawn = [1, Vector2i(7, 1), 180.0],
		crew = [
			{l = 1, c = Vector2i(8, 15), yaw = 0.0, anim = "Idle_FoldArms_Loop", model = "officer"},
			{l = 0, c = Vector2i(4, 9), yaw = -90.0, anim = "Fixing_Kneeling", model = "engineer"},
			{l = 0, c = Vector2i(2, 2), yaw = 0.0, anim = "Interact", model = "engineer"},
			{l = 1, c = Vector2i(13, 2), yaw = -90.0, anim = "Interact", model = "deckhand"},
			{l = 1, c = Vector2i(1, 6), yaw = 180.0, anim = "Idle_Loop", model = "bosun",
				patrol = [Vector2i(1, 5), Vector2i(1, 13), Vector2i(13, 13), Vector2i(14, 8), Vector2i(1, 8)]},
			{l = 0, c = Vector2i(10, 4), yaw = 180.0, anim = "Idle_Loop", model = "sailor_f",
				patrol = [Vector2i(10, 4), Vector2i(13, 7), Vector2i(12, 13), Vector2i(3, 13), Vector2i(4, 4)]},
			{l = 0, c = Vector2i(12, 15), yaw = 90.0, anim = "Interact", model = "cook"},
			# three on the engine flat forward of the engine
			{l = 0, c = Vector2i(6, 6), yaw = -112.0, anim = "Idle_TalkingPhone_Loop", model = "deckhand"},
			{l = 0, c = Vector2i(7, 6), off = Vector2(0.2, 0.3), yaw = 95.0, anim = "Idle_FoldArms_Loop", model = "bosun"},
			{l = 0, c = Vector2i(6, 6), off = Vector2(1.0, 1.4), yaw = 0.0, anim = "Idle_Loop", model = "engineer"},
			# two aft of the engine
			{l = 0, c = Vector2i(8, 12), off = Vector2(0.0, -0.4), yaw = -98.0, anim = "Interact", model = "officer"},
			{l = 0, c = Vector2i(9, 12), off = Vector2(0.4, 0.2), yaw = 68.0, anim = "Idle_FoldArms_Loop", model = "sailor_f"},
			# the control room crowd round the officer
			{l = 1, c = Vector2i(6, 15), off = Vector2(0.4, 0.3), yaw = -70.0, anim = "Idle_FoldArms_Loop", model = "engineer"},
			{l = 1, c = Vector2i(10, 15), off = Vector2(-0.5, -0.2), yaw = 75.0, anim = "Idle_TalkingPhone_Loop", model = "cook"},
			# alone in the store
			{l = 1, c = Vector2i(2, 15), yaw = 90.0, anim = "Interact", model = "deckhand"},
		],
	},
	# ------------------------------------------------------------------ 2: accommodation
	{
		name = "accommodation", row0 = 25,
		layers = [
			{y = 0.0, h = 2.8, map = [
				"mmmmmmm@gggg@fff",
				"mmmmmmmvggggvfff",
				"mmmmmmm@gggg@fff",
				"#CCCCCCCCCCCCCC#",
				"aaa@bbbCyyyy@lll",
				"aaa@bbbCyyyy@lll",
				"#CCCCCCCCCCCCCC#",
				"ccc@dddCeeee@rrr",
				"ccc@dddCeeee@rrr",
				"#CCCCCCCCCCCCCC#",
				"#C@xxxxCiii@jjjj",
				"#CvxxxxCiiivjjjj",
				"#C@xxxxCiii@jjjj",
				"#CCCCCCCCCCC####",
				"###Coooo#kkkC###",
				"###Coooo#kkkC###",
				"###CCCCCCCCCCC##",
				"################",
			]},
		],
		rooms = {"m": "mess", "g": "galley", "f": "coldstore", "a": "cabin", "b": "cabin", "y": "gym", "l": "laundry",
			"c": "cabin_trashed", "d": "cabin", "e": "sickbay", "r": "washroom", "x": "lounge", "i": "cabin", "j": "cabin_officer",
			"o": "office", "k": "provisions"},
		mouths = {"0,7,0": Vector2i(-1, 0), "0,7,2": Vector2i(1, 0), "0,12,0": Vector2i(1, 0), "0,12,2": Vector2i(-1, 0), "0,3,4": Vector2i(-1, 0), "0,3,5": Vector2i(1, 0), "0,12,4": Vector2i(-1, 0), "0,12,5": Vector2i(1, 0), "0,3,7": Vector2i(-1, 0), "0,3,8": Vector2i(1, 0), "0,12,7": Vector2i(-1, 0), "0,12,8": Vector2i(1, 0), "0,2,10": Vector2i(-1, 0), "0,2,12": Vector2i(1, 0), "0,11,10": Vector2i(-1, 0), "0,11,12": Vector2i(1, 0)},
		doors = {"m": [[0, Vector2i(3, 2), Vector2i(0, 1)]], "g": [[0, Vector2i(9, 2), Vector2i(0, 1)]], "f": [[0, Vector2i(14, 2), Vector2i(0, 1)]],
			"x": [[0, Vector2i(6, 11), Vector2i(1, 0)]], "o": [[0, Vector2i(5, 14), Vector2i(0, -1)]], "k": [[0, Vector2i(10, 15), Vector2i(0, 1)]],
			"i": [[0, Vector2i(8, 11), Vector2i(-1, 0)]], "j": [[0, Vector2i(13, 10), Vector2i(0, -1)]]},
		windows = [[0, Vector2i(1, 0), Vector2i(0, -1)], [0, Vector2i(3, 0), Vector2i(0, -1)], [0, Vector2i(5, 0), Vector2i(0, -1)]],
		console = [0, Vector2i(4, 15), Vector2i(-1, 0)],
		entry = [0, Vector2i(13, 16), Vector2i(1, 0)],
		spawn = [0, Vector2i(12, 16), -90.0],
		crew = [
			{l = 0, c = Vector2i(9, 1), yaw = 90.0, anim = "Interact", model = "cook"},
			{l = 0, c = Vector2i(2, 1), off = Vector2(0.0, -0.6), yaw = 180.0, anim = "Sitting_Talking_Loop", model = "deckhand", seat = true},
			{l = 0, c = Vector2i(4, 1), off = Vector2(0.0, 0.6), yaw = 0.0, anim = "Sitting_Idle_Loop", model = "bosun", seat = true},
			{l = 0, c = Vector2i(9, 4), yaw = 0.0, anim = "Idle_FoldArms_Loop", model = "sailor_f"},
			{l = 0, c = Vector2i(13, 5), yaw = 90.0, anim = "Interact", model = "engineer"},
			{l = 0, c = Vector2i(9, 8), yaw = 180.0, anim = "Interact", model = "officer"},
			{l = 0, c = Vector2i(4, 11), yaw = 180.0, anim = "Sitting_Idle_Loop", model = "deckhand", seat = true},
			{l = 0, c = Vector2i(13, 11), yaw = 0.0, anim = "Idle_TalkingPhone_Loop", model = "bosun"},
			{l = 0, c = Vector2i(7, 9), yaw = 0.0, anim = "Idle_Loop", model = "sailor_f",
				patrol = [Vector2i(7, 9), Vector2i(1, 9), Vector2i(1, 13), Vector2i(11, 13), Vector2i(14, 9), Vector2i(14, 3), Vector2i(1, 3), Vector2i(7, 6)]},
		],
	},
	# ------------------------------------------------------------------ 3: officers' deck and bridge
	{
		name = "bridge", row0 = 25,
		layers = [
			{y = 0.0, map = [
				"################",
				"################",
				"################",
				"################",
				"################",
				"################",
				"################",
				"################",
				"################",
				"################",
				"################",
				"################",
				"################",
				"################",
				"#XX#############",
				"#XX#############",
				"################",
				"################",
			]},
			{y = 3.4, map = [
				"aaaa@bbbbbb@cccc",
				"aaaavbbbbbbvcccc",
				"aaaa@bbbbbb@cccc",
				"#CCCCCCCCCCCCCC#",
				"ddd@eeeeCffff#gg",
				"ddd@eeeeCffff#gg",
				"#CCCCCCCCCCCCCC#",
				"hhh#CCX#iiii@jjj",
				"hhh#CCX#iiii@jjj",
				"#CCCCCCCCCCCCCC#",
				"kkk@llllCnnnn#uu",
				"kkkvllllCnnnn#uu",
				"#CC@llllCnnnn#uu",
				"#CCCCCCCCCCCCC##",
				"#OO#############",
				"#OO#############",
				"################",
				"################",
			]},
			{y = 6.8, h = 2.9, map = [
				"XXXXXXXXXXXXXXXX",
				"XXXXXXXXXXXXXXXX",
				"XXXXXXXXXXXXXXXX",
				"XXXXXXXXXXXXXXXX",
				"#tttt@CCCC@uuuu#",
				"#tttt@CCCC@uuuu#",
				"######C#########",
				"######O#########",
				"######O#########",
				"################",
				"################",
				"################",
				"################",
				"################",
				"################",
				"################",
				"################",
				"################",
			]},
		],
		rooms = {"a": "cabin_officer", "b": "conference", "c": "captain", "d": "cabin", "e": "office", "f": "radio_store",
			"g": "washroom", "h": "cabin", "i": "lounge", "j": "cabin_trashed", "k": "cabin", "l": "gym", "n": "laundry",
			"u": "store", "t": "chartroom"},
		mouths = {"1,4,0": Vector2i(-1, 0), "1,4,2": Vector2i(1, 0), "1,11,0": Vector2i(1, 0), "1,11,2": Vector2i(-1, 0), "1,3,4": Vector2i(-1, 0), "1,3,5": Vector2i(1, 0), "1,12,7": Vector2i(-1, 0), "1,12,8": Vector2i(1, 0), "1,3,10": Vector2i(-1, 0), "1,3,12": Vector2i(1, 0), "2,5,4": Vector2i(-1, 0), "2,5,5": Vector2i(1, 0), "2,10,4": Vector2i(1, 0), "2,10,5": Vector2i(-1, 0)},
		layer_rooms = {2: {"u": "radio"}},
		doors = {"b": [[1, Vector2i(8, 2), Vector2i(0, 1)]], "e": [[1, Vector2i(6, 4), Vector2i(0, -1)]], "f": [[1, Vector2i(10, 4), Vector2i(0, -1)]],
			"i": [[1, Vector2i(9, 7), Vector2i(0, -1)]], "l": [[1, Vector2i(5, 10), Vector2i(0, -1)]], "n": [[1, Vector2i(10, 10), Vector2i(0, -1)]]},
		windows = [[2, Vector2i(1, 0), Vector2i(0, -1)], [2, Vector2i(3, 0), Vector2i(0, -1)], [2, Vector2i(5, 0), Vector2i(0, -1)],
			[2, Vector2i(7, 0), Vector2i(0, -1)], [2, Vector2i(8, 0), Vector2i(0, -1)], [2, Vector2i(10, 0), Vector2i(0, -1)],
			[2, Vector2i(12, 0), Vector2i(0, -1)], [2, Vector2i(14, 0), Vector2i(0, -1)]],
		stairs = [[0, Vector2i(1, 15), Vector2i(0, -1), 2], [1, Vector2i(6, 8), Vector2i(0, -1), 2]],
		entry = [0, Vector2i(2, 14), Vector2i(1, 0)],
		spawn = [0, Vector2i(2, 15), 0.0],
		crew = [
			{l = 2, c = Vector2i(7, 1), yaw = 0.0, anim = "Idle_FoldArms_Loop", model = "officer"},
			{l = 2, c = Vector2i(3, 2), yaw = 0.0, anim = "Interact", model = "officer"},
			{l = 2, c = Vector2i(12, 1), yaw = 0.0, anim = "Idle_Rail_Loop", model = "sailor_f"},
			{l = 2, c = Vector2i(13, 4), yaw = 180.0, anim = "Idle_TalkingPhone_Loop", model = "engineer"},
			{l = 2, c = Vector2i(2, 4), yaw = 90.0, anim = "Interact", model = "bosun"},
			{l = 1, c = Vector2i(14, 1), yaw = 0.0, anim = "Sitting_Idle_Loop", model = "officer", seat = true},
			{l = 1, c = Vector2i(7, 1), off = Vector2(0.0, -0.6), yaw = 180.0, anim = "Sitting_Talking_Loop", model = "engineer", seat = true},
			{l = 1, c = Vector2i(9, 1), off = Vector2(0.0, 0.6), yaw = 0.0, anim = "Sitting_Talking_Loop", model = "deckhand", seat = true},
			{l = 1, c = Vector2i(10, 7), yaw = 0.0, anim = "Idle_Loop", model = "cook"},
			{l = 1, c = Vector2i(5, 11), yaw = 90.0, anim = "Interact", model = "sailor_f"},
			{l = 1, c = Vector2i(8, 3), yaw = 0.0, anim = "Idle_Loop", model = "bosun",
				patrol = [Vector2i(8, 3), Vector2i(14, 3), Vector2i(14, 9), Vector2i(8, 9), Vector2i(1, 9), Vector2i(1, 13), Vector2i(1, 3)]},
			{l = 1, c = Vector2i(3, 6), yaw = 0.0, anim = "Idle_Loop", model = "deckhand",
				patrol = [Vector2i(3, 6), Vector2i(14, 6), Vector2i(13, 13), Vector2i(4, 13), Vector2i(4, 9)]},
		],
	},
	# ------------------------------------------------------------------ 4: training deck (tutorial)
	# Three rooms in a row: (a) learn to move, (b) slip behind a patrolling sailor and take him,
	# (c) a host walks unseen past two more, cuts them down and works the console. Hatches: a|b open,
	# b|c needs hands, c|exit opens from the console. Ducts: a dead-end stub at the start, b <-> c under the stairs.
	{
		name = "training", row0 = 0, style = "lower",
		layers = [
			{y = -30.0, map = [
				"#####vv@########",
				"####aaaaaaa#####",
				"####aaaaaaa#####",
				"####aaaaaaa#####",
				"####aaaaaaa#####",
				"####aaaaaaa#####",
				"#######C########",
				"####bbbbbbb@####",
				"####bbbbbbbv####",
				"####bbbbbbbv####",
				"####bbbbbbbv####",
				"####bbbbbbbv####",
				"####bbbbbbbv####",
				"#######C###v####",
				"####cccccccv####",
				"####cccccccv####",
				"####cccccccv####",
				"####cccccccv####",
				"####cccccccv####",
				"####ccccccc@####",
				"####ccccccc#####",
				"####ccccccc#####",
				"####ccccccc#####",
				"#######C########",
				"#######CCC######",
			]},
			{y = -26.0, h = 2.8, map = [
				"################",
				"################",
				"################",
				"################",
				"################",
				"################",
				"################",
				"################",
				"################",
				"################",
				"################",
				"################",
				"################",
				"################",
				"####OOOOOOO#####",
				"####.OOOOOO#####",
				"####.OOOOOO#####",
				"####.OOOOOO#####",
				"####.OOOOOO#####",
				"####.OOOOOO#####",
				"####.OOOOOO#####",
				"####.OOOOOO#####",
				"####OOOOOOO#####",
				"################",
				"################",
			]},
		],
		rooms = {"a": "training", "b": "training", "c": "training"},
		# [layer, room cell, towards the other side, kind]: hatch_open / hatch (hands) / frame / exit
		doors = {"a": [[0, Vector2i(7, 5), Vector2i(0, 1), "hatch_open"]],
			"b": [[0, Vector2i(7, 7), Vector2i(0, -1), "frame"], [0, Vector2i(7, 12), Vector2i(0, 1), "hatch"]],
			"c": [[0, Vector2i(7, 14), Vector2i(0, -1), "frame"], [0, Vector2i(7, 22), Vector2i(0, 1), "exit"]]},
		stairs = [[0, Vector2i(7, 18), Vector2i(-1, 0), 3]],
		spawn = [0, Vector2i(7, 1), 180.0, Vector2(0.0, 0.2)],
		exit = [0, Vector2i(8, 24)],
		console = [0, Vector2i(5, 22), Vector2i(0, 1)],
		# room letter -> lines shown one after another (5 s each) the first time the player walks in
		tips = {
			"a": ["WASD 移动　　Shift 奔跑"],
			"b": ["躲避人类视线", "绕道背后进行寄生", "管道可以救你一命", "只有寄生状态才能打开舱门"],
			"c": ["寄生状态下只要不攻击，人类就不会发现你", "挑选合适时机：左键横扫，右键扑向敌人", "扑击消耗大量体力，每次攻击都会消耗宿主的血量", "按住 E 操作控制台，打开舱门", "被攻击时无法开门，也无法操作控制台"],
		},
		# the same guide with the on-screen controls named instead of keys
		tips_touch = {
			"a": ["拖动左半屏移动　　按住左侧小键疾跑"],
			"c": ["寄生状态下只要不攻击，人类就不会发现你", "按住右下大键瞄准，松开横扫；上方小键扑击",
				"扑击消耗大量体力，每次攻击都会消耗宿主的血量", "站在控制台前按住大键，打开舱门",
				"被攻击时无法开门，也无法操作控制台"],
		},
		# shown once, when the player does (or tries) the thing
		event_tips = {
			"host": ["寄生成功", "走到高亮的舱门前按 E 打开"],
			"no_hands": ["只有寄生状态才能打开舱门"],
			"under_fire": ["被攻击时无法开门，先摆脱或解决敌人"],
		},
		event_tips_touch = {
			"host": ["寄生成功", "走到高亮的舱门前按住大键打开"],
		},
		crew = [
			{l = 0, c = Vector2i(7, 11), yaw = 90.0, anim = "Idle_Loop", model = "bosun",
				patrol = [Vector2i(4, 11), Vector2i(10, 11)]},
			{l = 0, c = Vector2i(7, 15), yaw = 0.0, anim = "Idle_Loop", model = "deckhand", role = "gate",
				patrol = [Vector2i(7, 14), Vector2i(7, 16)]},
			{l = 0, c = Vector2i(9, 18), off = Vector2(-0.6, 0.0), yaw = 90.0, anim = "Idle_Loop", model = "engineer", role = "gate",
				patrol = [Vector3i(9, 18, 0), Vector3i(4, 18, 1)]},
		],
	},
]


static func cell_center(zone: Dictionary, layer: int, c: Vector2i) -> Vector3:
	var y: float = (zone.layers[layer] as Dictionary).y
	return Vector3(X0 + (c.x + 0.5) * S, y, Z0 + (int(zone.row0) + c.y + 0.5) * S)


## The character at ship-wide grid cell (gx, gz) on the floor at height y in zone `zi`, '#' outside.
static func char_at(zi: int, y: float, gx: int, gz: int) -> String:
	var z: Dictionary = ZONES[zi]
	for ly: Dictionary in z.layers:
		if not is_equal_approx(float(ly.y), y):
			continue
		var j: int = gz - int(z.row0)
		var m: Array = ly.map
		if j < 0 or j >= m.size() or gx < 0 or gx >= 16:
			return "#"
		return (m[j] as String)[gx]
	return "#"


static func walkable(t: String) -> bool:
	return t != "#" and t != "v" and t != "@" and t != ""


## True when another zone has walkable space in this ship cell at floor height y.
static func foreign(zi: int, y: float, gx: int, gz: int) -> bool:
	for oz in PLAYABLE:
		if oz == zi:
			continue
		if walkable(char_at(oz, y, gx, gz)):
			return true
	return false
